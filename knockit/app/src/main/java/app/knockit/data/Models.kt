package app.knockit.data

import java.time.Instant
import java.time.OffsetDateTime
import kotlin.math.roundToInt
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * Mirrors the exact 12 columns of `public.faculty_locations` on Supabase.
 */
@Serializable
data class FacultyLocation(
    @SerialName("faculty_id") val facultyId: String,
    @SerialName("faculty_name") val facultyName: String,
    @SerialName("department") val department: String = "",
    @SerialName("building") val building: String? = null,
    @SerialName("floor") val floor: String? = null,
    @SerialName("room") val room: String? = null,
    @SerialName("confidence") val confidence: Double = 0.0,
    @SerialName("is_live") val isLive: Boolean = false,
    @SerialName("updated_at") val updatedAt: String = "",
    @SerialName("source_device") val sourceDevice: String? = null,
    @SerialName("availability") val availability: String? = null,
    @SerialName("note") val note: String? = null,
) {
    val updatedAtEpochMs: Long
        get() = parseIsoEpochMs(updatedAt)

    val confidencePercent: Int
        get() = (confidence.coerceIn(0.0, 1.0) * 100.0).roundToInt()

    val hasLocation: Boolean
        get() = !room.isNullOrBlank()

    val displayRoom: String
        get() = room?.trim()?.takeIf { it.isNotEmpty() } ?: "Location hidden"

    val availabilityLabel: String?
        get() = availability?.trim()?.takeIf { it.isNotEmpty() }

    val noteText: String?
        get() = note?.trim()?.takeIf { it.isNotEmpty() }

    val floorLabel: String
        get() = floor?.let { CampusRoomCatalog.formatFloorLabel(it) } ?: "Unknown"

    val wayfindingLine: String
        get() {
            val cleanBuilding = building?.trim()?.takeIf { it.isNotEmpty() }
            val cleanFloor = floor?.trim()?.takeIf { it.isNotEmpty() }?.let { CampusRoomCatalog.formatFloorLabel(it) }
            return when {
                cleanBuilding != null && cleanFloor != null -> "$cleanBuilding · $cleanFloor"
                cleanBuilding != null -> cleanBuilding
                cleanFloor != null -> cleanFloor
                else -> "Location unavailable"
            }
        }

    val initials: String
        get() {
            val cleaned = facultyName
                .trim()
                .split(Regex("\\s+"))
                .filter { token ->
                    val lower = token.lowercase().trimEnd('.')
                    token.isNotBlank() && lower !in HONORIFICS
                }
            if (cleaned.isEmpty()) return "?"
            if (cleaned.size == 1) return cleaned.first().take(2).uppercase()
            return "${cleaned.first().first()}${cleaned.last().first()}".uppercase()
        }

    fun freshnessLabel(nowMs: Long = System.currentTimeMillis()): String {
        val ts = updatedAtEpochMs
        if (ts <= 0L) return if (isLive) "Live" else "Offline"
        val deltaSec = ((nowMs - ts).coerceAtLeast(0L)) / 1000L
        return when {
            deltaSec < 5L -> "Just now"
            deltaSec < 60L -> "${deltaSec}s ago"
            deltaSec < 3600L -> "${deltaSec / 60L}m ago"
            deltaSec < 86_400L -> "${deltaSec / 3600L}h ago"
            else -> "${deltaSec / 86_400L}d ago"
        }
    }

    companion object {
        private val HONORIFICS = setOf("dr", "prof", "professor", "mr", "mrs", "ms", "mx", "adv")

        fun parseIsoEpochMs(iso: String): Long {
            val trimmed = iso.trim()
            if (trimmed.isEmpty()) return 0L
            return runCatching { Instant.parse(trimmed).toEpochMilli() }
                .getOrElse {
                    runCatching { OffsetDateTime.parse(trimmed).toInstant().toEpochMilli() }
                        .getOrDefault(0L)
                }
        }
    }
}

enum class FloorFilter(
    val label: String,
    val shortLabel: String,
    val floorCode: String?,
) {
    ALL("All", "All", null),
    GROUND("Ground", "G", "0"),
    F1("Floor 1", "1", "1"),
    F2("Floor 2", "2", "2"),
    F3("Floor 3", "3", "3"),
    F4("Floor 4", "4", "4");

    fun matches(floor: String?): Boolean {
        val code = floorCode ?: return true
        val clean = floor?.trim()?.lowercase()?.takeIf { it.isNotEmpty() } ?: return false
        if (code == "0" && (clean == "0" || clean == "ground" || clean == "g")) return true
        return clean == code
    }
}

enum class ConnectionState(val label: String) {
    CONNECTING("Connecting"),
    LIVE("Live"),
    RECONNECTING("Reconnecting"),
    OFFLINE("Offline"),
    PREVIEW("Preview"),
}

enum class AppThemeMode(val storageKey: String, val label: String) {
    DARK("dark", "Dark"),
    LIGHT("light", "Light"),
    SYSTEM("system", "System");

    companion object {
        fun fromStorageKey(key: String?): AppThemeMode =
            entries.firstOrNull { it.storageKey.equals(key?.trim(), ignoreCase = true) } ?: DARK
    }
}

data class CampusFloor(
    val code: String,
    val label: String,
    val shortLabel: String,
    val rooms: List<String>,
)

/**
 * Exact 34 mapped Law-block rooms across floors 0-4 (matches `mobile/assets/room_model.json`).
 */
object CampusRoomCatalog {
    const val BUILDING_NAME = "Law-block"

    val floors: List<CampusFloor> = listOf(
        CampusFloor(
            code = "0",
            label = "Ground Floor",
            shortLabel = "G",
            rooms = listOf(
                "Administration & Examination Department (E-014)",
                "E-009",
                "E-010 (Boys Common Room)",
                "E-012",
                "E-013 (Library)",
                "E-015",
                "Moot Court (E-008)",
            ),
        ),
        CampusFloor(
            code = "1",
            label = "Floor 1",
            shortLabel = "1",
            rooms = listOf("E-101", "E-102", "E-103", "E-104", "E-105", "E-106", "E-107"),
        ),
        CampusFloor(
            code = "2",
            label = "Floor 2",
            shortLabel = "2",
            rooms = listOf(
                "Classroom 201",
                "Classroom 202",
                "Classroom 203",
                "Classroom 204",
                "Classroom 205",
                "Classroom 206",
                "Classroom 207",
            ),
        ),
        CampusFloor(
            code = "3",
            label = "Floor 3",
            shortLabel = "3",
            rooms = listOf(
                "Classroom 301",
                "Classroom 302",
                "Classroom 303",
                "Classroom 304",
                "Classroom 306",
                "Computer Lab",
                "Language Lab & Arbitration Centre",
            ),
        ),
        CampusFloor(
            code = "4",
            label = "Floor 4",
            shortLabel = "4",
            rooms = listOf(
                "Classroom 401",
                "Classroom 402",
                "Faculty room 2",
                "Seminar Hall",
                "Tutorial room 1",
                "Tutorial room 2",
            ),
        ),
    )

    val totalRooms: Int = floors.sumOf { it.rooms.size }

    fun roomsForFloor(floorCode: String): List<String> =
        floors.firstOrNull { it.code == floorCode.trim() }?.rooms ?: emptyList()

    fun formatFloorLabel(floor: String): String {
        val clean = floor.trim()
        return when (clean.lowercase()) {
            "0", "g", "ground" -> "Ground"
            "" -> "Unknown"
            else -> if (clean.startsWith("floor", ignoreCase = true)) clean else "Floor $clean"
        }
    }
}

/**
 * Pure filtering and sorting helpers shared by `AppViewModel` and unit tests.
 */
object FacultyFiltering {
    fun filterAndSort(
        items: List<FacultyLocation>,
        query: String,
        floorFilter: FloorFilter,
        pinnedIds: Set<String>,
    ): List<FacultyLocation> {
        val needle = query.trim().lowercase()
        return items
            .asSequence()
            .filter { floorFilter.matches(it.floor) }
            .filter { item ->
                if (needle.isEmpty()) {
                    true
                } else {
                    item.facultyName.lowercase().contains(needle) ||
                        item.department.lowercase().contains(needle) ||
                        item.room.orEmpty().lowercase().contains(needle) ||
                        item.building.orEmpty().lowercase().contains(needle) ||
                        item.floorLabel.lowercase().contains(needle) ||
                        item.availability.orEmpty().lowercase().contains(needle) ||
                        item.note.orEmpty().lowercase().contains(needle)
                }
            }
            .sortedWith(
                compareByDescending<FacultyLocation> { it.facultyId in pinnedIds }
                    .thenByDescending { it.isLive }
                    .thenByDescending { it.updatedAtEpochMs }
                    .thenBy { it.facultyName.lowercase() },
            )
            .toList()
    }
}
