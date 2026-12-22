package app.knockit.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.BrightnessAuto
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import app.knockit.data.AppThemeMode
import app.knockit.data.ConnectionState
import app.knockit.ui.components.BottomProgressiveScrim
import app.knockit.ui.components.GlassBackground
import app.knockit.ui.components.HeaderStatusKind
import app.knockit.ui.components.KnockitHeader
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.KnockitNavBar
import app.knockit.ui.components.KnockitSplashOverlay
import app.knockit.ui.components.KnockitTab
import app.knockit.ui.components.LocalKnockitHaze
import app.knockit.ui.screens.FacultyDetailSheet
import app.knockit.ui.screens.FloorsScreen
import app.knockit.ui.screens.LiveScreen
import app.knockit.ui.screens.SettingsScreen
import app.knockit.ui.theme.KnockitTheme
import app.knockit.update.UpdateAvailableDialog
import dev.chrisbanes.haze.hazeSource
import dev.chrisbanes.haze.rememberHazeState

/**
 * Root composable invoked by `MainActivity`.
 * Wraps the entire app in `KnockitTheme`, `GlassBackground`, live Haze backdrop sampling,
 * floating `KnockitHeader`, floating liquid-glass `KnockitNavBar`, animated tab transitions,
 * receding modal overlays (`FacultyDetailSheet`, `UpdateAvailableDialog`), and cold-start splash.
 */
@Composable
fun KnockitRoot(
    onDarkThemeChanged: (Boolean) -> Unit = {},
    vm: AppViewModel = viewModel(),
) {
    val state by vm.uiState.collectAsStateWithLifecycle()
    val systemDark = isSystemInDarkTheme()
    val isDark = when (state.themeMode) {
        AppThemeMode.DARK -> true
        AppThemeMode.LIGHT -> false
        AppThemeMode.SYSTEM -> systemDark
    }

    LaunchedEffect(isDark) {
        onDarkThemeChanged(isDark)
    }

    // Re-check install permission when returning from Android Settings.
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner, vm) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                vm.onResume()
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    KnockitTheme(mode = state.uiThemeMode) {
        val hazeState = rememberHazeState()
        var currentTab by rememberSaveable { mutableStateOf(KnockitTab.LIVE) }
        var splashDone by rememberSaveable { mutableStateOf(false) }

        val liveListState = rememberLazyListState()
        val floorsListState = rememberLazyListState()
        val settingsListState = rememberLazyListState()

        val activeListScrolled by remember {
            derivedStateOf {
                val active = when (currentTab) {
                    KnockitTab.LIVE -> liveListState
                    KnockitTab.FLOORS -> floorsListState
                    KnockitTab.SETTINGS -> settingsListState
                }
                active.firstVisibleItemIndex > 0 || active.firstVisibleItemScrollOffset > 14
            }
        }

        val modalOpen = state.selectedFaculty != null || (splashDone && state.showUpdateDialog)
        val depth by animateFloatAsState(
            targetValue = if (modalOpen) 1f else 0f,
            animationSpec = spring(dampingRatio = 0.88f, stiffness = 310f),
            label = "rootDepth",
        )
        val navShift by animateFloatAsState(
            targetValue = if (modalOpen) 1f else 0f,
            animationSpec = KnockitMotion.LiquidSpring(),
            label = "navShift",
        )

        val headerStatusKind = when (state.connectionState) {
            ConnectionState.LIVE -> HeaderStatusKind.LIVE
            ConnectionState.CONNECTING -> HeaderStatusKind.CONNECTING
            ConnectionState.RECONNECTING -> HeaderStatusKind.RECONNECTING
            ConnectionState.OFFLINE -> HeaderStatusKind.OFFLINE
            ConnectionState.PREVIEW -> HeaderStatusKind.PREVIEW
        }
        val headerStatusText = when (state.connectionState) {
            ConnectionState.LIVE -> null
            ConnectionState.CONNECTING -> "Connecting"
            ConnectionState.RECONNECTING -> "Reconnecting"
            ConnectionState.OFFLINE -> "Offline"
            ConnectionState.PREVIEW -> "Preview · ${state.totalLiveCount}"
        }
        val themeIcon = when (state.themeMode) {
            AppThemeMode.DARK -> Icons.Rounded.DarkMode
            AppThemeMode.LIGHT -> Icons.Rounded.LightMode
            AppThemeMode.SYSTEM -> Icons.Rounded.BrightnessAuto
        }

        BackHandler(enabled = state.selectedFaculty != null) {
            vm.onSelectFaculty(null)
        }
        BackHandler(enabled = splashDone && state.showUpdateDialog) {
            vm.onDismissUpdateDialog()
        }

        CompositionLocalProvider(LocalKnockitHaze provides hazeState) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(if (depth > 0.01f) Color.Black else Color.Transparent),
            ) {
                // Main app layer recedes subtly when an iOS sheet is open.
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .graphicsLayer {
                            if (depth > 0.001f) {
                                val s = 1f - 0.065f * depth
                                scaleX = s
                                scaleY = s
                                translationY = 10.dp.toPx() * depth
                                alpha = 1f - 0.14f * depth
                                shape = RoundedCornerShape(24.dp * depth)
                                clip = true
                            }
                        },
                ) {
                    // Ambient breathing backdrop + scrolling tab content sampled by Haze.
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .hazeSource(hazeState),
                    ) {
                        GlassBackground()

                        AnimatedContent(
                            targetState = currentTab,
                            transitionSpec = {
                                val forward = targetState.ordinal >= initialState.ordinal
                                val dir = if (forward) 1 else -1
                                val enter = slideInHorizontally(
                                    animationSpec = KnockitMotion.LiquidSpring(),
                                    initialOffsetX = { (it * 0.08f * dir).toInt() },
                                ) + fadeIn(KnockitMotion.FadeSpec(220)) + scaleIn(
                                    animationSpec = KnockitMotion.LiquidSpring(),
                                    initialScale = 0.975f,
                                )
                                val exit = slideOutHorizontally(
                                    animationSpec = KnockitMotion.SnappySpring(),
                                    targetOffsetX = { (-it * 0.05f * dir).toInt() },
                                ) + fadeOut(KnockitMotion.FadeSpec(140))
                                enter togetherWith exit
                            },
                            label = "knockitTabs",
                        ) { tab ->
                            when (tab) {
                                KnockitTab.LIVE -> LiveScreen(
                                    locations = state.filteredLocations,
                                    lastSeenLocations = if (state.isPreview) emptyMap() else state.lastSeenLocations,
                                    totalLiveCount = state.totalLiveCount,
                                    pinnedIds = state.pinnedIds,
                                    searchQuery = state.searchQuery,
                                    floorFilter = state.floorFilter,
                                    connectionState = state.connectionState,
                                    isPreview = state.isPreview,
                                    isRefreshing = state.isRefreshing,
                                    nowMs = state.nowMs,
                                    onSearchQueryChange = vm::onSearchQueryChange,
                                    onFloorFilterChange = vm::onFloorFilterChange,
                                    onFacultyClick = vm::onSelectFaculty,
                                    onTogglePin = vm::onTogglePin,
                                    onRefresh = vm::onRefresh,
                                    onReconnect = vm::onReconnect,
                                    onEnablePreview = { vm.onSetPreviewEnabled(true) },
                                    listState = liveListState,
                                )

                                KnockitTab.FLOORS -> FloorsScreen(
                                    locations = state.locations,
                                    pinnedIds = state.pinnedIds,
                                    isPreview = state.isPreview,
                                    nowMs = state.nowMs,
                                    onFacultyClick = vm::onSelectFaculty,
                                    listState = floorsListState,
                                )

                                KnockitTab.SETTINGS -> SettingsScreen(
                                    themeMode = state.themeMode,
                                    connectionState = state.connectionState,
                                    lastSyncEpochMs = state.lastSyncEpochMs,
                                    nowMs = state.nowMs,
                                    isPreview = state.isPreview,
                                    isCheckingUpdate = state.isCheckingUpdate,
                                    availableUpdate = state.availableUpdate,
                                    updateStatusMessage = state.updateStatusMessage,
                                    updateStatusIsError = state.updateStatusIsError,
                                    onSelectThemeMode = vm::onSetThemeMode,
                                    onReconnect = vm::onReconnect,
                                    onSetPreviewEnabled = vm::onSetPreviewEnabled,
                                    onCheckForUpdates = { vm.checkForUpdates(manual = true) },
                                    onOpenUpdateDialog = vm::onShowUpdateDialog,
                                    onOpenReleases = vm::onOpenReleasesPage,
                                    listState = settingsListState,
                                )
                            }
                        }
                    }

                    // Floating top wordmark header with scroll-aware frosted progressive scrim.
                    KnockitHeader(
                        title = "PinWhere",
                        statusText = headerStatusText,
                        statusKind = headerStatusKind,
                        scrolled = activeListScrolled,
                        onStatusClick = if (state.connectionState == ConnectionState.OFFLINE) {
                            vm::onReconnect
                        } else {
                            null
                        },
                        trailingIcon = themeIcon,
                        trailingContentDescription = "Cycle theme",
                        onTrailingClick = vm::onCycleThemeMode,
                        modifier = Modifier.align(Alignment.TopCenter),
                    )

                    // Floating bottom progressive blur scrim + liquid-glass capsule nav bar.
                    val navSlideModifier = Modifier.graphicsLayer {
                        translationY = navShift * (size.height + 56.dp.toPx())
                    }
                    BottomProgressiveScrim(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .then(navSlideModifier),
                    )
                    KnockitNavBar(
                        selectedTab = currentTab,
                        onSelectTab = { currentTab = it },
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .then(navSlideModifier),
                    )
                }

                // Draggable iOS-style professor detail sheet.
                FacultyDetailSheet(
                    faculty = state.selectedFaculty,
                    lastSeen = if (state.isPreview) {
                        null
                    } else {
                        state.selectedFaculty?.let { state.lastSeenLocations[it.facultyId] }
                    },
                    isPinned = state.selectedFaculty?.facultyId in state.pinnedIds,
                    nowMs = state.nowMs,
                    isPreview = state.isPreview,
                    onTogglePin = vm::onTogglePin,
                    onDismiss = { vm.onSelectFaculty(null) },
                )

                // Frosted glass GitHub Releases update modal (wait until cold-start splash finishes).
                state.availableUpdate?.let { update ->
                    UpdateAvailableDialog(
                        visible = splashDone && state.showUpdateDialog,
                        update = update,
                        progress = state.installProgress,
                        onUpdateNow = vm::onStartUpdateDownload,
                        onInstallNow = vm::onInstallUpdate,
                        onAllowInstalls = vm::onAllowInstalls,
                        onOpenOnGitHub = vm::onOpenReleasesPage,
                        onDismiss = vm::onDismissUpdateDialog,
                    )
                }

                // Cold-start splash overlay (plays once and dissolves cleanly).
                if (!splashDone) {
                    KnockitSplashOverlay(
                        onFinished = { splashDone = true },
                    )
                }
            }
        }
    }
}
