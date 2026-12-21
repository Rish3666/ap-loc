package app.knockit.data

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.updateAndGet
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * Coordinates cached cold-start snapshot, initial REST fetch, and live Supabase
 * Realtime WebSocket updates into immutable Compose-friendly StateFlows.
 */
class FacultyRepository(
    private val realtimeClient: SupabaseRealtimeClient = SupabaseRealtimeClient(),
    private val settingsStore: SettingsStore? = null,
    private val scope: CoroutineScope = CoroutineScope(SupervisorJob() + Dispatchers.IO),
) {
    private val _locations = MutableStateFlow<List<FacultyLocation>>(emptyList())
    val locations: StateFlow<List<FacultyLocation>> = _locations.asStateFlow()

    private val _connectionState = MutableStateFlow(ConnectionState.CONNECTING)
    val connectionState: StateFlow<ConnectionState> = _connectionState.asStateFlow()

    private val _lastSyncEpochMs = MutableStateFlow<Long?>(null)
    val lastSyncEpochMs: StateFlow<Long?> = _lastSyncEpochMs.asStateFlow()

    private val _lastSeenLocations = MutableStateFlow<Map<String, LastSeenLocation>>(emptyMap())
    val lastSeenLocations: StateFlow<Map<String, LastSeenLocation>> = _lastSeenLocations.asStateFlow()

    private var streamJob: Job? = null
    private var pollJob: Job? = null
    private var started = false

    fun start() {
        if (started) return
        started = true

        // Warm immediately from last local snapshot for instant cold-start rendering.
        settingsStore?.let { store ->
            val savedLastSeen = store.loadLastSeenLocations()
            if (savedLastSeen.isNotEmpty()) {
                _lastSeenLocations.value = savedLastSeen
            }
            val cached = store.loadCachedLocations()
            if (cached.isNotEmpty() && _locations.value.isEmpty()) {
                _locations.value = cached
                _lastSyncEpochMs.value = store.cachedLocationsEpochMs
                recordLastSeenBatch(cached)
            }
        }

        scope.launch { refresh() }
        connectStream()
        startPolling()
    }

    private fun startPolling() {
        pollJob?.cancel()
        pollJob = scope.launch {
            while (isActive) {
                delay(1_000L)
                refresh()
            }
        }
    }

    suspend fun refresh(): Result<List<FacultyLocation>> {
        val result = realtimeClient.fetchFacultyLocations()
        result.onSuccess { rows ->
            val now = System.currentTimeMillis()
            _locations.value = rows
            _lastSyncEpochMs.value = now
            recordLastSeenBatch(rows)
            settingsStore?.saveCachedLocations(rows, now)
            if (_connectionState.value == ConnectionState.OFFLINE) {
                _connectionState.value = ConnectionState.CONNECTING
            }
        }.onFailure {
            if (_connectionState.value != ConnectionState.LIVE) {
                _connectionState.value = ConnectionState.OFFLINE
            }
        }
        return result
    }

    fun reconnect() {
        _connectionState.value = ConnectionState.RECONNECTING
        scope.launch { refresh() }
        connectStream()
    }

    private fun connectStream() {
        streamJob?.cancel()
        streamJob = scope.launch {
            realtimeClient.observeChanges()
                .catch {
                    _connectionState.value = ConnectionState.OFFLINE
                }
                .collect { event ->
                    applyEvent(event)
                }
        }
    }

    fun applyEvent(event: RealtimeEvent, nowMs: Long = System.currentTimeMillis()) {
        when (event) {
            is RealtimeEvent.StatusChanged -> {
                _connectionState.value = event.state
            }
            is RealtimeEvent.Insert -> upsert(event.record, nowMs)
            is RealtimeEvent.Update -> upsert(event.record, nowMs)
            is RealtimeEvent.Delete -> {
                val next = _locations.updateAndGet { current ->
                    current.filterNot { it.facultyId == event.facultyId }
                }
                _lastSyncEpochMs.value = nowMs
                _connectionState.value = ConnectionState.LIVE
                settingsStore?.saveCachedLocations(next, nowMs)
            }
        }
    }

    private fun upsert(record: FacultyLocation, nowMs: Long) {
        recordLastSeenBatch(listOf(record))
        val next = _locations.updateAndGet { current ->
            (current.filterNot { it.facultyId == record.facultyId } + record)
                .sortedByDescending { it.updatedAtEpochMs }
        }
        _lastSyncEpochMs.value = nowMs
        _connectionState.value = ConnectionState.LIVE
        settingsStore?.saveCachedLocations(next, nowMs)
    }

    private fun recordLastSeenBatch(records: List<FacultyLocation>) {
        var changed = false
        val updated = _lastSeenLocations.updateAndGet { current ->
            var mutable: MutableMap<String, LastSeenLocation>? = null
            for (record in records) {
                val candidate = LastSeenLocation.from(record) ?: continue
                val existing = (mutable ?: current)[candidate.facultyId]
                val isNewerOrEqual = existing == null ||
                    candidate.updatedAtEpochMs >= existing.updatedAtEpochMs
                if (isNewerOrEqual && existing != candidate) {
                    val map = mutable ?: current.toMutableMap().also { mutable = it }
                    map[candidate.facultyId] = candidate
                    changed = true
                }
            }
            mutable ?: current
        }
        if (changed) {
            settingsStore?.saveLastSeenLocations(updated)
        }
    }

    fun stop() {
        started = false
        streamJob?.cancel()
        streamJob = null
        pollJob?.cancel()
        pollJob = null
    }

    fun dispose() {
        stop()
        scope.cancel()
    }
}
