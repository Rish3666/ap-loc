package app.knockit.ui

import android.app.Application
import android.content.Context
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import app.knockit.BuildConfig
import app.knockit.data.AppThemeMode
import app.knockit.data.ConnectionState
import app.knockit.data.FacultyFiltering
import app.knockit.data.FacultyLocation
import app.knockit.data.FacultyRepository
import app.knockit.data.FloorFilter
import app.knockit.data.LastSeenLocation
import app.knockit.data.PreviewData
import app.knockit.data.SettingsStore
import app.knockit.data.SupabaseRealtimeClient
import app.knockit.ui.theme.ThemeMode
import app.knockit.update.AppUpdate
import app.knockit.update.InstallProgress
import app.knockit.update.UpdateCheckResult
import app.knockit.update.UpdateChecker
import app.knockit.update.UpdateInstaller
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.io.File

/**
 * Pure immutable UI state for PinWhere.
 * All animations live exclusively in Composables — zero animation logic in the ViewModel.
 */
data class KnockitUiState(
    val locations: List<FacultyLocation> = emptyList(),
    val filteredLocations: List<FacultyLocation> = emptyList(),
    val lastSeenLocations: Map<String, LastSeenLocation> = emptyMap(),
    val totalLiveCount: Int = 0,
    val pinnedIds: Set<String> = emptySet(),
    val searchQuery: String = "",
    val floorFilter: FloorFilter = FloorFilter.ALL,
    val connectionState: ConnectionState = ConnectionState.CONNECTING,
    val lastSyncEpochMs: Long? = null,
    val nowMs: Long = System.currentTimeMillis(),
    val isPreview: Boolean = false,
    val isRefreshing: Boolean = false,
    val themeMode: AppThemeMode = AppThemeMode.DARK,
    val selectedFaculty: FacultyLocation? = null,
    val availableUpdate: AppUpdate? = null,
    val showUpdateDialog: Boolean = false,
    val isCheckingUpdate: Boolean = false,
    val updateStatusMessage: String? = null,
    val updateStatusIsError: Boolean = false,
    val installProgress: InstallProgress = InstallProgress.Idle,
) {
    val uiThemeMode: ThemeMode
        get() = when (themeMode) {
            AppThemeMode.DARK -> ThemeMode.DARK
            AppThemeMode.LIGHT -> ThemeMode.LIGHT
            AppThemeMode.SYSTEM -> ThemeMode.SYSTEM
        }
}

class AppViewModel(application: Application) : AndroidViewModel(application) {

    private val appContext: Context = application.applicationContext
    private val settingsStore = SettingsStore(appContext)
    private val realtimeClient = SupabaseRealtimeClient()
    private val repository = FacultyRepository(
        realtimeClient = realtimeClient,
        settingsStore = settingsStore,
        scope = viewModelScope,
    )

    private val _uiState = MutableStateFlow(
        KnockitUiState(
            pinnedIds = settingsStore.pinnedFacultyIds,
            isPreview = settingsStore.previewEnabled,
            themeMode = settingsStore.themeMode,
        ),
    )
    val uiState: StateFlow<KnockitUiState> = _uiState.asStateFlow()

    private var repoLocations: List<FacultyLocation> = emptyList()
    private var repoLastSeenLocations: Map<String, LastSeenLocation> = emptyMap()
    private var repoConnection: ConnectionState = ConnectionState.CONNECTING
    private var repoLastSyncMs: Long? = null
    private var downloadJob: Job? = null
    private var tickerJob: Job? = null
    private var checkUpdateJob: Job? = null
    private var refreshJob: Job? = null
    private var lastAutoCheckAttemptMs: Long = 0L

    init {
        observeRepository()
        repository.start()
        startFreshnessTicker()
        checkForUpdates(manual = false)
    }

    private fun observeRepository() {
        viewModelScope.launch {
            repository.locations.collect { rows ->
                repoLocations = rows
                recomputeLocationsState()
            }
        }
        viewModelScope.launch {
            repository.connectionState.collect { state ->
                repoConnection = state
                recomputeLocationsState()
            }
        }
        viewModelScope.launch {
            repository.lastSyncEpochMs.collect { ts ->
                repoLastSyncMs = ts
                recomputeLocationsState()
            }
        }
        viewModelScope.launch {
            repository.lastSeenLocations.collect { lastSeen ->
                repoLastSeenLocations = lastSeen
                recomputeLocationsState()
            }
        }
    }

    /**
     * Local 30-second clock ticker purely to refresh relative UI labels like "12s ago".
     * Zero network or database polling.
     */
    private fun startFreshnessTicker() {
        tickerJob?.cancel()
        tickerJob = viewModelScope.launch {
            while (isActive) {
                delay(TICK_INTERVAL_MS)
                val now = System.currentTimeMillis()
                _uiState.update { current ->
                    current.copy(nowMs = now)
                }
            }
        }
    }

    private fun recomputeLocationsState() {
        _uiState.update { current ->
            val now = System.currentTimeMillis()
            val effectiveLocations = if (current.isPreview) {
                PreviewData.sampleLocations(now)
            } else {
                repoLocations
            }
            val effectiveConnection = if (current.isPreview) {
                ConnectionState.PREVIEW
            } else {
                repoConnection
            }
            val filtered = FacultyFiltering.filterAndSort(
                items = effectiveLocations,
                query = current.searchQuery,
                floorFilter = current.floorFilter,
                pinnedIds = current.pinnedIds,
            )
            val refreshedSelection = current.selectedFaculty?.let { selected ->
                effectiveLocations.firstOrNull { it.facultyId == selected.facultyId }
            }
            current.copy(
                locations = effectiveLocations,
                filteredLocations = filtered,
                lastSeenLocations = if (current.isPreview) emptyMap() else repoLastSeenLocations,
                totalLiveCount = effectiveLocations.count { it.isLive },
                connectionState = effectiveConnection,
                lastSyncEpochMs = if (current.isPreview) current.lastSyncEpochMs ?: now else repoLastSyncMs,
                nowMs = now,
                selectedFaculty = refreshedSelection,
            )
        }
    }

    fun onSearchQueryChange(query: String) {
        _uiState.update { current ->
            val filtered = FacultyFiltering.filterAndSort(
                items = current.locations,
                query = query,
                floorFilter = current.floorFilter,
                pinnedIds = current.pinnedIds,
            )
            current.copy(searchQuery = query, filteredLocations = filtered)
        }
    }

    fun onFloorFilterChange(filter: FloorFilter) {
        _uiState.update { current ->
            val filtered = FacultyFiltering.filterAndSort(
                items = current.locations,
                query = current.searchQuery,
                floorFilter = filter,
                pinnedIds = current.pinnedIds,
            )
            current.copy(floorFilter = filter, filteredLocations = filtered)
        }
    }

    fun onTogglePin(facultyId: String) {
        val updatedPins = settingsStore.togglePin(facultyId)
        _uiState.update { current ->
            val filtered = FacultyFiltering.filterAndSort(
                items = current.locations,
                query = current.searchQuery,
                floorFilter = current.floorFilter,
                pinnedIds = updatedPins,
            )
            current.copy(pinnedIds = updatedPins, filteredLocations = filtered)
        }
    }

    fun onSetThemeMode(mode: AppThemeMode) {
        settingsStore.themeMode = mode
        _uiState.update { it.copy(themeMode = mode) }
    }

    fun onCycleThemeMode() {
        val next = when (_uiState.value.themeMode) {
            AppThemeMode.DARK -> AppThemeMode.LIGHT
            AppThemeMode.LIGHT -> AppThemeMode.SYSTEM
            AppThemeMode.SYSTEM -> AppThemeMode.DARK
        }
        onSetThemeMode(next)
    }

    fun onSetPreviewEnabled(enabled: Boolean) {
        settingsStore.previewEnabled = enabled
        _uiState.update { it.copy(isPreview = enabled) }
        recomputeLocationsState()
    }

    fun onSelectFaculty(faculty: FacultyLocation?) {
        _uiState.update { it.copy(selectedFaculty = faculty) }
    }

    fun onRefresh() {
        if (refreshJob?.isActive == true) return
        if (_uiState.value.isPreview) {
            _uiState.update { it.copy(isRefreshing = true) }
            refreshJob = viewModelScope.launch {
                delay(280L)
                recomputeLocationsState()
                _uiState.update { it.copy(isRefreshing = false) }
            }
            return
        }
        _uiState.update { it.copy(isRefreshing = true) }
        refreshJob = viewModelScope.launch {
            try {
                repository.refresh()
            } finally {
                _uiState.update { it.copy(isRefreshing = false) }
            }
        }
    }

    fun onReconnect() {
        if (_uiState.value.isPreview) {
            onSetPreviewEnabled(false)
        }
        repository.reconnect()
    }

    // ---------- In-app GitHub Releases updater ----------

    fun checkForUpdates(manual: Boolean = true) {
        if (checkUpdateJob?.isActive == true) return
        lastAutoCheckAttemptMs = System.currentTimeMillis()
        if (manual) {
            _uiState.update {
                it.copy(
                    isCheckingUpdate = true,
                    updateStatusMessage = null,
                    updateStatusIsError = false,
                )
            }
        }
        checkUpdateJob = viewModelScope.launch {
            var result = UpdateChecker.checkForUpdate(
                currentVersion = BuildConfig.VERSION_NAME,
                includePrereleases = true,
            )
            // Retry once on cold-start transient network/DNS failure so launch update check is reliable.
            if (!manual && result is UpdateCheckResult.Error) {
                delay(STARTUP_UPDATE_RETRY_DELAY_MS)
                result = UpdateChecker.checkForUpdate(
                    currentVersion = BuildConfig.VERSION_NAME,
                    includePrereleases = true,
                )
            }
            when (result) {
                is UpdateCheckResult.UpdateAvailable -> {
                    val update = result.update
                    _uiState.update { current ->
                        current.copy(
                            isCheckingUpdate = false,
                            availableUpdate = update,
                            // Always prompt on launch (and manual check) whenever a newer release exists.
                            showUpdateDialog = true,
                            updateStatusMessage = "Update available: ${update.tagName}",
                            updateStatusIsError = false,
                        )
                    }
                }
                is UpdateCheckResult.UpToDate -> {
                    _uiState.update { current ->
                        current.copy(
                            isCheckingUpdate = false,
                            availableUpdate = null,
                            updateStatusMessage = if (manual) "You're up to date (v${BuildConfig.VERSION_NAME})" else current.updateStatusMessage,
                            updateStatusIsError = false,
                        )
                    }
                }
                is UpdateCheckResult.Error -> {
                    _uiState.update { current ->
                        current.copy(
                            isCheckingUpdate = false,
                            updateStatusMessage = if (manual) result.message else current.updateStatusMessage,
                            updateStatusIsError = manual,
                        )
                    }
                }
            }
        }
    }

    fun onShowUpdateDialog() {
        if (_uiState.value.availableUpdate != null) {
            _uiState.update { it.copy(showUpdateDialog = true) }
        }
    }

    fun onDismissUpdateDialog() {
        // Hide only for the current session so the next launch prompts again until installed.
        _uiState.update { it.copy(showUpdateDialog = false) }
    }

    fun onStartUpdateDownload() {
        val update = _uiState.value.availableUpdate ?: return
        if (!update.hasDirectApk) {
            UpdateInstaller.openReleasePage(appContext, update.htmlUrl)
            return
        }
        if (downloadJob?.isActive == true) return
        downloadJob = viewModelScope.launch {
            UpdateInstaller.downloadAndPrepare(appContext, update).collect { progress ->
                _uiState.update { it.copy(installProgress = progress) }
            }
        }
    }

    fun onInstallUpdate(apkFile: File) {
        if (!UpdateInstaller.canRequestPackageInstalls(appContext)) {
            _uiState.update { it.copy(installProgress = InstallProgress.NeedsInstallPermission(apkFile)) }
            UpdateInstaller.openInstallPermission(appContext)
            return
        }
        UpdateInstaller.installApk(appContext, apkFile)
    }

    fun onAllowInstalls() {
        UpdateInstaller.openInstallPermission(appContext)
    }

    fun onOpenReleasesPage() {
        val url = _uiState.value.availableUpdate?.htmlUrl ?: UpdateChecker.RELEASES_PAGE_URL
        UpdateInstaller.openReleasePage(appContext, url)
    }

    /**
     * Called on Activity `ON_RESUME`:
     * 1. When returning from Android's "Install unknown apps" settings after granting permission,
     *    upgrades `NeedsInstallPermission` -> `ReadyToInstall` and immediately launches the installer.
     * 2. If the launch update check failed earlier (no `availableUpdate`), retries silently (30s throttle).
     */
    fun onResume() {
        val currentProgress = _uiState.value.installProgress
        if (currentProgress is InstallProgress.NeedsInstallPermission &&
            UpdateInstaller.canRequestPackageInstalls(appContext)
        ) {
            _uiState.update { it.copy(installProgress = InstallProgress.ReadyToInstall(currentProgress.file)) }
            UpdateInstaller.installApk(appContext, currentProgress.file)
        } else if (
            _uiState.value.availableUpdate == null &&
            !_uiState.value.isCheckingUpdate &&
            System.currentTimeMillis() - lastAutoCheckAttemptMs >= RESUME_UPDATE_THROTTLE_MS
        ) {
            checkForUpdates(manual = false)
        }
    }

    override fun onCleared() {
        tickerJob?.cancel()
        downloadJob?.cancel()
        checkUpdateJob?.cancel()
        refreshJob?.cancel()
        repository.dispose()
        super.onCleared()
    }

    private companion object {
        const val TICK_INTERVAL_MS = 30_000L
        const val STARTUP_UPDATE_RETRY_DELAY_MS = 2_000L
        const val RESUME_UPDATE_THROTTLE_MS = 30_000L
    }
}
