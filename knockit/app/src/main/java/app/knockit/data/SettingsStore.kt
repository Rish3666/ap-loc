package app.knockit.data

import android.content.Context
import android.content.SharedPreferences

/**
 * Lightweight SharedPreferences persistence for user preferences and cold-start snapshot cache.
 */
class SettingsStore(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    var themeMode: AppThemeMode
        get() = AppThemeMode.fromStorageKey(prefs.getString(KEY_THEME_MODE, AppThemeMode.DARK.storageKey))
        set(value) {
            prefs.edit().putString(KEY_THEME_MODE, value.storageKey).apply()
        }

    var pinnedFacultyIds: Set<String>
        get() = prefs.getStringSet(KEY_PINNED_IDS, emptySet())?.toSet() ?: emptySet()
        set(value) {
            prefs.edit().putStringSet(KEY_PINNED_IDS, value.toSet()).apply()
        }

    var previewEnabled: Boolean
        get() = prefs.getBoolean(KEY_PREVIEW_ENABLED, false)
        set(value) {
            prefs.edit().putBoolean(KEY_PREVIEW_ENABLED, value).apply()
        }

    var dismissedUpdateTag: String?
        get() = prefs.getString(KEY_DISMISSED_UPDATE_TAG, null)
        set(value) {
            prefs.edit().putString(KEY_DISMISSED_UPDATE_TAG, value).apply()
        }

    val cachedLocationsEpochMs: Long?
        get() {
            val raw = prefs.getLong(KEY_CACHED_TS, 0L)
            return if (raw > 0L) raw else null
        }

    fun togglePin(facultyId: String): Set<String> {
        val next = pinnedFacultyIds.toMutableSet()
        if (!next.add(facultyId)) {
            next.remove(facultyId)
        }
        pinnedFacultyIds = next
        return next
    }

    fun loadCachedLocations(): List<FacultyLocation> {
        val raw = prefs.getString(KEY_CACHED_LOCATIONS, null) ?: return emptyList()
        return SupabaseJsonParser.parseFacultyList(raw)
    }

    fun saveCachedLocations(items: List<FacultyLocation>, timestampMs: Long = System.currentTimeMillis()) {
        val encoded = SupabaseJsonParser.encodeFacultyList(items)
        prefs.edit()
            .putString(KEY_CACHED_LOCATIONS, encoded)
            .putLong(KEY_CACHED_TS, timestampMs)
            .apply()
    }

    fun loadLastSeenLocations(): Map<String, LastSeenLocation> {
        val raw = prefs.getString(KEY_LAST_SEEN_LOCATIONS, null) ?: return emptyMap()
        return SupabaseJsonParser.parseLastSeenMap(raw)
    }

    fun saveLastSeenLocations(items: Map<String, LastSeenLocation>) {
        val encoded = SupabaseJsonParser.encodeLastSeenMap(items)
        prefs.edit()
            .putString(KEY_LAST_SEEN_LOCATIONS, encoded)
            .apply()
    }

    companion object {
        private const val PREFS_NAME = "knockit_settings"
        private const val KEY_THEME_MODE = "theme_mode"
        private const val KEY_PINNED_IDS = "pinned_faculty_ids"
        private const val KEY_PREVIEW_ENABLED = "preview_enabled"
        private const val KEY_DISMISSED_UPDATE_TAG = "dismissed_update_tag"
        private const val KEY_CACHED_LOCATIONS = "cached_locations_json"
        private const val KEY_CACHED_TS = "cached_locations_ts"
        private const val KEY_LAST_SEEN_LOCATIONS = "last_seen_locations_json"
    }
}
