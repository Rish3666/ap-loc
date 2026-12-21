package app.knockit.data

import java.io.IOException
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.decodeFromJsonElement
import kotlinx.serialization.json.jsonObject
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener

sealed class RealtimeEvent {
    data class Insert(val record: FacultyLocation) : RealtimeEvent()
    data class Update(val record: FacultyLocation) : RealtimeEvent()
    data class Delete(val facultyId: String) : RealtimeEvent()
    data class StatusChanged(val state: ConnectionState) : RealtimeEvent()
}

/**
 * Pure JSON parsing helpers for Supabase REST and Phoenix Realtime messages.
 * Unit-testable offline with zero Android or network dependencies.
 */
object SupabaseJsonParser {
    val json: Json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
        isLenient = true
    }

    fun parseFacultyList(raw: String): List<FacultyLocation> {
        if (raw.isBlank()) return emptyList()
        return runCatching {
            val root = json.parseToJsonElement(raw)
            if (root !is JsonArray) return emptyList()
            root.mapNotNull { element ->
                runCatching { json.decodeFromJsonElement<FacultyLocation>(element) }.getOrNull()
                    ?.takeIf { it.facultyId.isNotBlank() }
            }
        }.getOrDefault(emptyList())
    }

    fun encodeFacultyList(items: List<FacultyLocation>): String =
        json.encodeToString(items)

    fun parseLastSeenMap(raw: String): Map<String, LastSeenLocation> {
        if (raw.isBlank()) return emptyMap()
        return runCatching {
            json.decodeFromString<Map<String, LastSeenLocation>>(raw)
                .filter { (k, v) -> k.isNotBlank() && v.room.isNotBlank() }
        }.getOrDefault(emptyMap())
    }

    fun encodeLastSeenMap(items: Map<String, LastSeenLocation>): String =
        json.encodeToString(items)

    /**
     * Parses a Supabase Phoenix Realtime WebSocket frame into a [RealtimeEvent].
     * Supports both `payload.data.{type,record,old_record}` (Realtime v2) and
     * `payload.{type,record,old_record}` (legacy v1) shapes.
     */
    fun parseRealtimeMessage(raw: String): RealtimeEvent? {
        if (raw.isBlank()) return null
        val root = runCatching { json.parseToJsonElement(raw).jsonObject }.getOrNull()
            ?: return null

        val event = root["event"]?.stringOrNull() ?: return null
        val payload = root["payload"]?.asObjectOrNull() ?: return null

        if (event == "phx_reply") {
            val status = payload["status"]?.stringOrNull()
            val topic = root["topic"]?.stringOrNull().orEmpty()
            if (status == "ok" && topic.startsWith("realtime:")) {
                return RealtimeEvent.StatusChanged(ConnectionState.LIVE)
            }
            return null
        }

        if (event != "postgres_changes" && event != "INSERT" && event != "UPDATE" && event != "DELETE") {
            return null
        }

        val data = payload["data"]?.asObjectOrNull() ?: payload
        val changeType = (data["type"]?.stringOrNull() ?: event).uppercase()

        return when (changeType) {
            "INSERT" -> {
                val record = decodeRecord(data["record"]) ?: return null
                RealtimeEvent.Insert(record)
            }
            "UPDATE" -> {
                val record = decodeRecord(data["record"]) ?: return null
                RealtimeEvent.Update(record)
            }
            "DELETE" -> {
                val oldRecord = data["old_record"]?.asObjectOrNull()
                val facultyId = oldRecord?.get("faculty_id")?.stringOrNull()
                    ?: data["record"]?.asObjectOrNull()?.get("faculty_id")?.stringOrNull()
                    ?: return null
                if (facultyId.isBlank()) return null
                RealtimeEvent.Delete(facultyId)
            }
            else -> null
        }
    }

    private fun decodeRecord(element: JsonElement?): FacultyLocation? {
        val obj = element?.asObjectOrNull() ?: return null
        return runCatching { json.decodeFromJsonElement<FacultyLocation>(obj) }
            .getOrNull()
            ?.takeIf { it.facultyId.isNotBlank() }
    }

    private fun JsonElement.asObjectOrNull(): JsonObject? =
        if (this is JsonObject) this else null

    private fun JsonElement.stringOrNull(): String? =
        if (this is JsonPrimitive && this !is JsonNull) contentOrNull else null
}

/**
 * OkHttp client for Supabase REST initial fetch and Phoenix Realtime WebSocket streaming.
 * Zero REST polling loops: live updates arrive exclusively over WebSocket `postgres_changes`.
 */
class SupabaseRealtimeClient(
    private val httpClient: OkHttpClient = defaultOkHttpClient(),
    private val restUrl: String = SupabaseConfig.restEndpoint,
    private val wsUrl: String = SupabaseConfig.realtimeWebSocketUrl,
    private val publishableKey: String = SupabaseConfig.PUBLISHABLE_KEY,
    private val table: String = SupabaseConfig.TABLE_FACULTY_LOCATIONS,
) {
    private val refCounter = AtomicInteger(1)

    suspend fun fetchFacultyLocations(): Result<List<FacultyLocation>> =
        withContext(Dispatchers.IO) {
            runCatching {
                val request = Request.Builder()
                    .url(restUrl)
                    .header("apikey", publishableKey)
                    .header("Authorization", "Bearer $publishableKey")
                    .header("Accept", "application/json")
                    .get()
                    .build()

                httpClient.newCall(request).execute().use { response ->
                    if (!response.isSuccessful) {
                        throw IOException("Supabase fetch failed: HTTP ${response.code}")
                    }
                    val body = response.body?.string().orEmpty()
                    SupabaseJsonParser.parseFacultyList(body)
                }
            }
        }

    fun observeChanges(): Flow<RealtimeEvent> = callbackFlow {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        var currentSocket: WebSocket? = null
        var heartbeatJob: Job? = null
        var reconnectJob: Job? = null
        var attempt = 0
        var closedByCollector = false

        fun nextRef(): String = refCounter.getAndIncrement().toString()

        fun sendJoin(socket: WebSocket) {
            val joinFrame = buildJsonObject {
                put("topic", JsonPrimitive("realtime:public:$table"))
                put("event", JsonPrimitive("phx_join"))
                put(
                    "payload",
                    buildJsonObject {
                        put(
                            "config",
                            buildJsonObject {
                                put("broadcast", buildJsonObject { put("self", JsonPrimitive(false)) })
                                put("presence", buildJsonObject { put("key", JsonPrimitive("")) })
                                put(
                                    "postgres_changes",
                                    buildJsonArray {
                                        add(
                                            buildJsonObject {
                                                put("event", JsonPrimitive("*"))
                                                put("schema", JsonPrimitive("public"))
                                                put("table", JsonPrimitive(table))
                                            },
                                        )
                                    },
                                )
                            },
                        )
                    },
                )
                put("ref", JsonPrimitive(nextRef()))
            }
            socket.send(joinFrame.toString())
        }

        fun sendHeartbeat(socket: WebSocket) {
            val hbFrame = buildJsonObject {
                put("topic", JsonPrimitive("phoenix"))
                put("event", JsonPrimitive("heartbeat"))
                put("payload", buildJsonObject {})
                put("ref", JsonPrimitive(nextRef()))
            }
            socket.send(hbFrame.toString())
        }

        val connector = object {
            fun scheduleReconnect() {
                if (closedByCollector || !scope.isActive) return
                reconnectJob?.cancel()
                val delayMs = (1_000L shl attempt.coerceAtMost(4)).coerceAtMost(MAX_RECONNECT_MS)
                attempt = (attempt + 1).coerceAtMost(5)
                trySend(RealtimeEvent.StatusChanged(ConnectionState.RECONNECTING))
                reconnectJob = scope.launch {
                    delay(delayMs)
                    if (!closedByCollector && isActive) {
                        connectSocket()
                    }
                }
            }

            fun connectSocket() {
                if (closedByCollector || !scope.isActive) return
                heartbeatJob?.cancel()
                currentSocket?.cancel()

                val request = Request.Builder().url(wsUrl).build()
                val listener = object : WebSocketListener() {
                    override fun onOpen(webSocket: WebSocket, response: Response) {
                        attempt = 0
                        sendJoin(webSocket)
                        heartbeatJob?.cancel()
                        heartbeatJob = scope.launch {
                            while (isActive && !closedByCollector) {
                                delay(HEARTBEAT_INTERVAL_MS)
                                if (currentSocket === webSocket) {
                                    sendHeartbeat(webSocket)
                                }
                            }
                        }
                    }

                    override fun onMessage(webSocket: WebSocket, text: String) {
                        val parsed = SupabaseJsonParser.parseRealtimeMessage(text) ?: return
                        trySend(parsed)
                    }

                    override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                        heartbeatJob?.cancel()
                        webSocket.close(1000, null)
                    }

                    override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                        heartbeatJob?.cancel()
                        if (!closedByCollector && currentSocket === webSocket) {
                            scheduleReconnect()
                        }
                    }

                    override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                        heartbeatJob?.cancel()
                        if (!closedByCollector && currentSocket === webSocket) {
                            scheduleReconnect()
                        }
                    }
                }

                currentSocket = httpClient.newWebSocket(request, listener)
            }
        }

        trySend(RealtimeEvent.StatusChanged(ConnectionState.CONNECTING))
        connector.connectSocket()

        awaitClose {
            closedByCollector = true
            heartbeatJob?.cancel()
            reconnectJob?.cancel()
            currentSocket?.close(1000, "closed")
            currentSocket = null
            scope.cancel()
        }
    }

    companion object {
        private const val HEARTBEAT_INTERVAL_MS = 25_000L
        private const val MAX_RECONNECT_MS = 20_000L

        fun defaultOkHttpClient(): OkHttpClient = OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .writeTimeout(10, TimeUnit.SECONDS)
            .pingInterval(25, TimeUnit.SECONDS)
            .build()
    }
}
