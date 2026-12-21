package app.knockit.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.BuildConfig
import app.knockit.data.AppThemeMode
import app.knockit.data.CampusRoomCatalog
import app.knockit.data.ConnectionState
import app.knockit.ui.components.GlassButton
import app.knockit.ui.components.GlassButtonStyle
import app.knockit.ui.components.GlassToggleRow
import app.knockit.ui.components.KnockitHeaderHeight
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.KnockitNavBarClearance
import app.knockit.ui.components.SectionLabel
import app.knockit.ui.components.SegmentedGlassStrip
import app.knockit.ui.components.StaggerHost
import app.knockit.ui.components.StatusDot
import app.knockit.ui.components.glassCard
import app.knockit.ui.components.staggeredReveal
import app.knockit.ui.theme.Knockit
import app.knockit.update.AppUpdate

/**
 * iOS-grouped frosted glass settings for PinWhere:
 * Appearance, Live Sync, Updates (matching CAMU-Plus GitHub Releases UX), and About.
 */
@Composable
fun SettingsScreen(
    themeMode: AppThemeMode,
    connectionState: ConnectionState,
    lastSyncEpochMs: Long?,
    nowMs: Long,
    isPreview: Boolean,
    isCheckingUpdate: Boolean,
    availableUpdate: AppUpdate?,
    updateStatusMessage: String?,
    updateStatusIsError: Boolean,
    onSelectThemeMode: (AppThemeMode) -> Unit,
    onReconnect: () -> Unit,
    onSetPreviewEnabled: (Boolean) -> Unit,
    onCheckForUpdates: () -> Unit,
    onOpenUpdateDialog: () -> Unit,
    onOpenReleases: () -> Unit,
    modifier: Modifier = Modifier,
    listState: LazyListState = rememberLazyListState(),
    contentPaddingBottom: Dp = KnockitNavBarClearance,
) {
    val p = Knockit.colors
    val statusBarTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

    val syncDotColor = when (connectionState) {
        ConnectionState.LIVE -> p.good
        ConnectionState.CONNECTING, ConnectionState.RECONNECTING -> p.warn
        ConnectionState.OFFLINE -> p.bad
        ConnectionState.PREVIEW -> p.inkSoft
    }
    val syncPulsing = connectionState == ConnectionState.LIVE ||
        connectionState == ConnectionState.CONNECTING ||
        connectionState == ConnectionState.RECONNECTING
    val syncTimestamp = lastSyncEpochMs?.let { ts ->
        val seconds = ((nowMs - ts).coerceAtLeast(0L) / 1000L)
        when {
            seconds < 5L -> "just now"
            seconds < 60L -> "${seconds}s ago"
            seconds < 3600L -> "${seconds / 60L}m ago"
            else -> "${seconds / 3600L}h ago"
        }
    } ?: "Waiting for first sync"

    StaggerHost("settings") {
        LazyColumn(
            state = listState,
            modifier = modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                start = 16.dp,
                end = 16.dp,
                top = statusBarTop + KnockitHeaderHeight + 18.dp,
                bottom = navBarBottom + contentPaddingBottom + 16.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            // ---------- Appearance ----------
            item(key = "appearance_group") {
                Column(Modifier.staggeredReveal(0)) {
                    SectionLabel("Appearance")
                    Spacer(Modifier.height(4.dp))
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .glassCard()
                            .padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Text(
                            text = "Theme",
                            style = Knockit.type.bodyStrong,
                            color = p.ink,
                        )
                        SegmentedGlassStrip(
                            options = AppThemeMode.entries,
                            selected = themeMode,
                            label = { mode ->
                                when (mode) {
                                    AppThemeMode.DARK -> "OLED Dark"
                                    AppThemeMode.LIGHT -> "Morning"
                                    AppThemeMode.SYSTEM -> "System"
                                }
                            },
                            onSelect = onSelectThemeMode,
                            height = 46.dp,
                        )
                        Text(
                            text = when (themeMode) {
                                AppThemeMode.DARK -> "True OLED black canvas with subtle aurora glass."
                                AppThemeMode.LIGHT -> "Morning Glass with soft sky, sand, and sage ambient light."
                                AppThemeMode.SYSTEM -> "Matches your Android system light or dark setting."
                            },
                            style = Knockit.type.caption,
                            color = p.inkSoft,
                        )
                    }
                }
            }

            // ---------- Live Sync ----------
            item(key = "sync_group") {
                Column(Modifier.staggeredReveal(1)) {
                    SectionLabel("Live Sync")
                    Spacer(Modifier.height(4.dp))
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .glassCard()
                            .padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            StatusDot(
                                color = syncDotColor,
                                pulsing = syncPulsing,
                                size = 8.dp,
                            )
                            Spacer(Modifier.width(10.dp))
                            Column(Modifier.weight(1f)) {
                                Text(
                                    text = connectionState.label,
                                    style = Knockit.type.bodyStrong,
                                    color = p.ink,
                                )
                                Text(
                                    text = if (isPreview) "Showing sample campus data" else "Realtime · $syncTimestamp",
                                    style = Knockit.type.mono.copy(fontSize = Knockit.type.caption.fontSize),
                                    color = p.inkSoft,
                                )
                            }
                        }

                        GlassButton(
                            text = "Reconnect",
                            onClick = onReconnect,
                            style = GlassButtonStyle.SECONDARY,
                            icon = Icons.Rounded.Refresh,
                            modifier = Modifier.fillMaxWidth(),
                        )

                        HorizontalDivider(color = p.inkFaint, thickness = 0.7.dp)

                        GlassToggleRow(
                            title = "Preview campus",
                            subtitle = "Show realistic sample faculty across all 5 floors",
                            checked = isPreview,
                            onCheckedChange = onSetPreviewEnabled,
                        )
                    }
                }
            }

            // ---------- Updates ----------
            item(key = "updates_group") {
                Column(Modifier.staggeredReveal(2)) {
                    SectionLabel("Updates")
                    Spacer(Modifier.height(4.dp))
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .glassCard()
                            .padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    text = "Current version",
                                    style = Knockit.type.bodyStrong,
                                    color = p.ink,
                                )
                                Text(
                                    text = "GitHub Releases · knockit-v*",
                                    style = Knockit.type.caption,
                                    color = p.inkSoft,
                                )
                            }
                            Text(
                                text = "v${BuildConfig.VERSION_NAME}",
                                style = Knockit.type.monoStrong.copy(fontSize = Knockit.type.body.fontSize),
                                color = p.ink,
                            )
                        }

                        AnimatedVisibility(
                            visible = updateStatusMessage != null,
                            enter = fadeIn(KnockitMotion.FadeSpec(200)),
                            exit = fadeOut(KnockitMotion.FadeSpec(160)),
                        ) {
                            Text(
                                text = updateStatusMessage.orEmpty(),
                                style = Knockit.type.caption,
                                color = when {
                                    updateStatusIsError -> p.bad
                                    availableUpdate != null -> p.good
                                    else -> p.inkSoft
                                },
                            )
                        }

                        if (availableUpdate != null) {
                            GlassButton(
                                text = "Update to ${availableUpdate.tagName}",
                                onClick = onOpenUpdateDialog,
                                style = GlassButtonStyle.PRIMARY,
                                icon = Icons.Rounded.SystemUpdate,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }

                        GlassButton(
                            text = if (isCheckingUpdate) "Checking…" else "Check for updates",
                            onClick = onCheckForUpdates,
                            style = if (availableUpdate != null) GlassButtonStyle.SECONDARY else GlassButtonStyle.PRIMARY,
                            icon = Icons.Rounded.SystemUpdate,
                            loading = isCheckingUpdate,
                            modifier = Modifier.fillMaxWidth(),
                        )

                        GlassButton(
                            text = "Open Releases",
                            onClick = onOpenReleases,
                            style = GlassButtonStyle.SECONDARY,
                            icon = Icons.AutoMirrored.Rounded.OpenInNew,
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            }

            // ---------- About ----------
            item(key = "about_group") {
                Column(Modifier.staggeredReveal(3)) {
                    SectionLabel("About")
                    Spacer(Modifier.height(4.dp))
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .glassCard()
                            .padding(20.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(
                            text = BuildConfig.APP_NAME,
                            style = Knockit.type.heading,
                            color = p.ink,
                        )
                        Text(
                            text = CampusRoomCatalog.buildings.joinToString(" · ") { building ->
                                "${building.name} · ${building.floors.size} Floors · ${building.totalRooms} Rooms"
                            },
                            style = Knockit.type.mono.copy(fontSize = Knockit.type.caption.fontSize),
                            color = p.inkSoft,
                        )
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = "Survey and Professor apps run separately and publish live locations to the shared Supabase backend.",
                            style = Knockit.type.caption,
                            color = p.inkSoft,
                        )
                        Spacer(Modifier.height(6.dp))
                        HorizontalDivider(color = p.inkFaint, thickness = 0.7.dp)
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = "© 2026 Farhan Ansari & Rishvarma · All Rights Reserved",
                            style = Knockit.type.micro,
                            color = p.inkSoft,
                        )
                    }
                }
            }
        }
    }
}
