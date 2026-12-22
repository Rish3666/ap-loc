package app.knockit.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.LocationOff
import androidx.compose.material.icons.rounded.SearchOff
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.data.ConnectionState
import app.knockit.data.FacultyLocation
import app.knockit.data.FloorFilter
import app.knockit.data.LastSeenLocation
import app.knockit.ui.components.BlurCounter
import app.knockit.ui.components.FloorFilterStrip
import app.knockit.ui.components.GlassButton
import app.knockit.ui.components.GlassButtonStyle
import app.knockit.ui.components.KnockitHeaderHeight
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.KnockitNavBarClearance
import app.knockit.ui.components.SearchBar
import app.knockit.ui.components.SectionLabel
import app.knockit.ui.components.StaggerHost
import app.knockit.ui.components.StatusPill
import app.knockit.ui.components.glassCard
import app.knockit.ui.components.staggeredReveal
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius

/**
 * Primary Live faculty locator feed:
 * - Compact frosted hero strip with rolling `BlurCounter` and connection pulse pill
 * - Instant `SearchBar` + sliding glass lens `FloorFilterStrip`
 * - Pinned-first grouping with spring `animateItem()` placement animations
 * - Pull-to-refresh styled with PinWhere glass palette
 * - Calm empty/preview states
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LiveScreen(
    locations: List<FacultyLocation>,
    totalLiveCount: Int,
    pinnedIds: Set<String>,
    searchQuery: String,
    floorFilter: FloorFilter,
    connectionState: ConnectionState,
    isPreview: Boolean,
    isRefreshing: Boolean,
    nowMs: Long,
    onSearchQueryChange: (String) -> Unit,
    onFloorFilterChange: (FloorFilter) -> Unit,
    onFacultyClick: (FacultyLocation) -> Unit,
    onTogglePin: (String) -> Unit,
    onRefresh: () -> Unit,
    onReconnect: () -> Unit,
    onEnablePreview: () -> Unit,
    modifier: Modifier = Modifier,
    lastSeenLocations: Map<String, LastSeenLocation> = emptyMap(),
    listState: LazyListState = rememberLazyListState(),
    contentPaddingBottom: Dp = KnockitNavBarClearance,
) {
    val p = Knockit.colors
    val statusTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val pullState = rememberPullToRefreshState()

    val pinnedLocations = remember(locations, pinnedIds) {
        locations.filter { it.facultyId in pinnedIds }
    }
    val otherLocations = remember(locations, pinnedIds) {
        locations.filter { it.facultyId !in pinnedIds }
    }
    val pinnedLiveCount = remember(pinnedLocations) {
        pinnedLocations.count { it.isLive }
    }
    val hasActiveFilter = searchQuery.isNotBlank() || floorFilter != FloorFilter.ALL
    val floorOptions = remember { FloorFilter.entries.map { it.shortLabel } }

    StaggerHost(key = "live") {
        PullToRefreshBox(
            isRefreshing = isRefreshing,
            onRefresh = onRefresh,
            state = pullState,
            modifier = modifier.fillMaxSize(),
            indicator = {
                PullToRefreshDefaults.Indicator(
                    state = pullState,
                    isRefreshing = isRefreshing,
                    containerColor = p.sheet,
                    color = p.good,
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .padding(top = statusTop + KnockitHeaderHeight + 4.dp),
                )
            },
        ) {
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(
                    start = 16.dp,
                    end = 16.dp,
                    top = statusTop + KnockitHeaderHeight + 16.dp,
                    bottom = navBottom + contentPaddingBottom + 16.dp,
                ),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                // Non-intrusive preview indicator pill when preview data is active.
                item(key = "preview_pill") {
                    AnimatedVisibility(
                        visible = isPreview,
                        enter = fadeIn(KnockitMotion.FadeSpec(220)) + scaleIn(KnockitMotion.PopSpring(), 0.92f),
                        exit = fadeOut(KnockitMotion.FadeSpec(180)) + scaleOut(KnockitMotion.SnappySpring(), 0.92f),
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(bottom = 2.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            StatusPill(
                                label = "Preview data",
                                color = p.inkSoft,
                                pulsing = false,
                            )
                        }
                    }
                }

                // Compact frosted Live Hero Strip.
                item(key = "hero_strip") {
                    LiveHeroStrip(
                        liveCount = totalLiveCount,
                        pinnedCount = pinnedLiveCount.takeIf { it > 0 } ?: pinnedIds.size,
                        connectionState = connectionState,
                        isPreview = isPreview,
                        onReconnect = onReconnect,
                        modifier = Modifier.staggeredReveal(0),
                    )
                }

                // Frosted SearchBar + sliding glass lens FloorFilterStrip.
                item(key = "search_bar") {
                    SearchBar(
                        query = searchQuery,
                        onQueryChange = onSearchQueryChange,
                        placeholder = "Search professor, room, or dept",
                        modifier = Modifier.staggeredReveal(1),
                    )
                }

                item(key = "floor_filter") {
                    FloorFilterStrip(
                        selectedIndex = floorFilter.ordinal,
                        onSelectIndex = { idx ->
                            FloorFilter.entries.getOrNull(idx)?.let(onFloorFilterChange)
                        },
                        options = floorOptions,
                        modifier = Modifier.staggeredReveal(2),
                    )
                }

                // Empty states vs grouped faculty list.
                if (locations.isEmpty()) {
                    item(key = "empty_state") {
                        if (hasActiveFilter) {
                            EmptyGlassState(
                                icon = Icons.Rounded.SearchOff,
                                title = "No matching faculty",
                                subtitle = "Try a different name, room, or floor filter.",
                                actionLabel = "Clear filters",
                                actionIcon = Icons.Rounded.Close,
                                onAction = {
                                    onSearchQueryChange("")
                                    onFloorFilterChange(FloorFilter.ALL)
                                },
                                modifier = Modifier
                                    .padding(top = 8.dp)
                                    .animateItem(
                                        fadeInSpec = KnockitMotion.FadeSpec(240),
                                        fadeOutSpec = KnockitMotion.FadeSpec(180),
                                        placementSpec = KnockitMotion.LiquidSpring(),
                                    )
                                    .staggeredReveal(3),
                            )
                        } else {
                            EmptyGlassState(
                                icon = Icons.Rounded.LocationOff,
                                title = "No professors live yet",
                                subtitle = "Locations appear here automatically as faculty come online in Law-block or New-block.",
                                actionLabel = if (!isPreview) "Show preview" else null,
                                actionIcon = if (!isPreview) Icons.Rounded.Visibility else null,
                                onAction = if (!isPreview) onEnablePreview else null,
                                modifier = Modifier
                                    .padding(top = 8.dp)
                                    .animateItem(
                                        fadeInSpec = KnockitMotion.FadeSpec(240),
                                        fadeOutSpec = KnockitMotion.FadeSpec(180),
                                        placementSpec = KnockitMotion.LiquidSpring(),
                                    )
                                    .staggeredReveal(3),
                            )
                        }
                    }
                } else {
                    if (pinnedLocations.isNotEmpty()) {
                        item(key = "section_pinned") {
                            SectionLabel(
                                text = "Pinned",
                                trailing = pinnedLocations.size.toString(),
                                modifier = Modifier
                                    .padding(top = 4.dp)
                                    .animateItem(placementSpec = KnockitMotion.LiquidSpring()),
                            )
                        }
                        itemsIndexed(
                            items = pinnedLocations,
                            key = { _, item -> item.facultyId },
                        ) { index, faculty ->
                            FacultyCard(
                                faculty = faculty,
                                lastSeen = lastSeenLocations[faculty.facultyId],
                                isPinned = true,
                                nowMs = nowMs,
                                onClick = { onFacultyClick(faculty) },
                                onTogglePin = { onTogglePin(faculty.facultyId) },
                                modifier = Modifier
                                    .animateItem(
                                        fadeInSpec = KnockitMotion.FadeSpec(240),
                                        fadeOutSpec = KnockitMotion.FadeSpec(180),
                                        placementSpec = KnockitMotion.LiquidSpring(),
                                    )
                                    .staggeredReveal(index + 3),
                            )
                        }
                    }

                    if (otherLocations.isNotEmpty()) {
                        item(key = "section_campus") {
                            SectionLabel(
                                text = if (pinnedLocations.isNotEmpty()) "On Campus" else "Faculty",
                                trailing = otherLocations.size.toString(),
                                modifier = Modifier
                                    .padding(top = if (pinnedLocations.isNotEmpty()) 6.dp else 4.dp)
                                    .animateItem(placementSpec = KnockitMotion.LiquidSpring()),
                            )
                        }
                        itemsIndexed(
                            items = otherLocations,
                            key = { _, item -> item.facultyId },
                        ) { index, faculty ->
                            FacultyCard(
                                faculty = faculty,
                                lastSeen = lastSeenLocations[faculty.facultyId],
                                isPinned = false,
                                nowMs = nowMs,
                                onClick = { onFacultyClick(faculty) },
                                onTogglePin = { onTogglePin(faculty.facultyId) },
                                modifier = Modifier
                                    .animateItem(
                                        fadeInSpec = KnockitMotion.FadeSpec(240),
                                        fadeOutSpec = KnockitMotion.FadeSpec(180),
                                        placementSpec = KnockitMotion.LiquidSpring(),
                                    )
                                    .staggeredReveal(index + pinnedLocations.size + 3),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun LiveHeroStrip(
    liveCount: Int,
    pinnedCount: Int,
    connectionState: ConnectionState,
    isPreview: Boolean,
    onReconnect: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val effectiveState = if (isPreview) ConnectionState.PREVIEW else connectionState
    val (dotColor, statusText, pulsing, tappable) = when (effectiveState) {
        ConnectionState.LIVE -> Quad(p.good, "Live", true, false)
        ConnectionState.CONNECTING -> Quad(p.warn, "Connecting", true, false)
        ConnectionState.RECONNECTING -> Quad(p.warn, "Reconnecting", true, true)
        ConnectionState.OFFLINE -> Quad(p.bad, "Reconnect", false, true)
        ConnectionState.PREVIEW -> Quad(p.inkSoft, "Preview", false, false)
    }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .glassCard(shape = KnockitRadius.CardShape)
            .padding(horizontal = 20.dp, vertical = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(
                verticalAlignment = Alignment.Bottom,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                BlurCounter(
                    count = liveCount,
                    style = Knockit.type.hero,
                    color = p.ink,
                )
                Text(
                    text = "on campus",
                    style = Knockit.type.titleMedium,
                    color = p.inkSoft,
                    modifier = Modifier.padding(bottom = 8.dp),
                )
            }
            Text(
                text = "$liveCount live · $pinnedCount pinned",
                style = Knockit.type.mono.copy(
                    fontSize = Knockit.type.caption.fontSize,
                ),
                color = p.inkSoft,
            )
        }

        if (effectiveState != ConnectionState.LIVE) {
            StatusPill(
                label = statusText,
                color = dotColor,
                pulsing = pulsing,
                onClick = if (tappable) onReconnect else null,
            )
        }
    }
}

@Composable
private fun EmptyGlassState(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String,
    actionLabel: String?,
    actionIcon: androidx.compose.ui.graphics.vector.ImageVector?,
    onAction: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    Column(
        modifier = modifier
            .fillMaxWidth()
            .glassCard(shape = KnockitRadius.CardShape)
            .padding(horizontal = 28.dp, vertical = 34.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = p.inkSoft,
            modifier = Modifier.size(32.dp),
        )
        Text(
            text = title,
            style = Knockit.type.titleMedium,
            color = p.ink,
            textAlign = TextAlign.Center,
        )
        Text(
            text = subtitle,
            style = Knockit.type.body,
            color = p.inkSoft,
            textAlign = TextAlign.Center,
        )
        if (actionLabel != null && onAction != null) {
            Spacer(Modifier.height(6.dp))
            GlassButton(
                text = actionLabel,
                onClick = onAction,
                style = GlassButtonStyle.SECONDARY,
                icon = actionIcon,
            )
        }
    }
}

private data class Quad<A, B, C, D>(
    val first: A,
    val second: B,
    val third: C,
    val fourth: D,
)
