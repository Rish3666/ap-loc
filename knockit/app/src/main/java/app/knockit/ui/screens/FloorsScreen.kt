package app.knockit.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.MeetingRoom
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import app.knockit.data.CampusFloor
import app.knockit.data.CampusRoomCatalog
import app.knockit.data.FacultyLocation
import app.knockit.ui.components.BlurCounter
import app.knockit.ui.components.KnockitHeaderHeight
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.KnockitNavBarClearance
import app.knockit.ui.components.SectionLabel
import app.knockit.ui.components.SegmentedGlassStrip
import app.knockit.ui.components.StaggerHost
import app.knockit.ui.components.StatusDot
import app.knockit.ui.components.StatusPill
import app.knockit.ui.components.glassCard
import app.knockit.ui.components.glassInner
import app.knockit.ui.components.pressScale
import app.knockit.ui.components.rememberKnockitHaptics
import app.knockit.ui.components.staggeredReveal
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius

/**
 * Campus Floor Explorer for Law-block (34 rooms) and New-block (39 rooms) across floors `0`-`4`.
 * A glass building selector switches blocks; floors expand into spring-animated frosted glass
 * accordions with live professor occupancy indicators.
 */
@Composable
fun FloorsScreen(
    locations: List<FacultyLocation>,
    pinnedIds: Set<String>,
    isPreview: Boolean,
    nowMs: Long,
    onFacultyClick: (FacultyLocation) -> Unit,
    modifier: Modifier = Modifier,
    listState: LazyListState = rememberLazyListState(),
    contentPaddingBottom: Dp = KnockitNavBarClearance,
) {
    val statusBarTop = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val navBarBottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

    var selectedBuildingName by rememberSaveable {
        mutableStateOf(CampusRoomCatalog.BUILDING_NAME)
    }
    val selectedBuilding = CampusRoomCatalog.building(selectedBuildingName)
        ?: CampusRoomCatalog.buildings.first()
    val floors = selectedBuilding.floors
    val canonicalBuilding = CampusRoomCatalog.normalizeBuilding(selectedBuilding.name)

    // Group live faculty in the selected block by normalized floor code.
    val liveByFloor = remember(locations, canonicalBuilding) {
        locations
            .filter {
                it.isLive &&
                    !it.floor.isNullOrBlank() &&
                    CampusRoomCatalog.normalizeBuilding(it.building) == canonicalBuilding
            }
            .groupBy { normalizeFloorCode(it.floor) }
            .mapValues { (_, list) ->
                list.sortedWith(
                    compareByDescending<FacultyLocation> { it.facultyId in pinnedIds }
                        .thenByDescending { it.confidence }
                        .thenBy { it.facultyName.lowercase() },
                )
            }
    }

    // Open the first floor with live faculty on initial load, or Ground ("0") if empty.
    // Re-evaluates when the selected building changes.
    var expandedCodes by rememberSaveable(selectedBuilding.name) {
        val defaultOpen = floors.firstOrNull { !liveByFloor[it.code].isNullOrEmpty() }?.code
            ?: floors.firstOrNull()?.code
            ?: "0"
        mutableStateOf(listOf(defaultOpen))
    }

    val totalLive = liveByFloor.values.sumOf { it.size }
    val buildings = CampusRoomCatalog.buildings
    val selectedBlockIdx = buildings.indexOf(selectedBuilding).coerceAtLeast(0)
    val currentBlockIdx by rememberUpdatedState(selectedBlockIdx)
    val haptics = rememberKnockitHaptics()
    val density = LocalDensity.current
    val swipeThresholdPx = with(density) { 44.dp.toPx() }
    val slideOffsetPx = with(density) { 24.dp.roundToPx() }

    // Edge-aware directional gesture:
    // - Swipe left on Law-block -> New-block (consumes drag).
    // - Swipe right on New-block -> Law-block (consumes drag).
    // - Swipe right on Law-block -> unconsumed (hands off cleanly to Live).
    // - Swipe left on New-block -> unconsumed (hands off cleanly to Settings).
    val blockSwipeModifier = Modifier.pointerInput(swipeThresholdPx) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false)
            val start = awaitHorizontalTouchSlopOrCancellation(down.id) { change, overX ->
                val idx = currentBlockIdx
                val lastIdx = buildings.lastIndex
                val movingLeft = overX < 0f
                val canStep = (movingLeft && idx < lastIdx) || (!movingLeft && idx > 0)
                if (canStep) {
                    change.consume()
                }
            } ?: return@awaitEachGesture

            val initialDx = start.position.x - down.position.x
            val idx = currentBlockIdx
            val lastIdx = buildings.lastIndex
            val movingLeft = initialDx < 0f
            val canStep = (movingLeft && idx < lastIdx) || (!movingLeft && idx > 0)
            if (!canStep) return@awaitEachGesture

            var totalDx = initialDx
            horizontalDrag(start.id) { change ->
                totalDx += change.position.x - change.previousPosition.x
                change.consume()
            }

            if (totalDx <= -swipeThresholdPx && idx < lastIdx) {
                haptics.tick()
                selectedBuildingName = buildings[idx + 1].name
            } else if (totalDx >= swipeThresholdPx && idx > 0) {
                haptics.tick()
                selectedBuildingName = buildings[idx - 1].name
            }
        }
    }

    StaggerHost("floors") {
        LazyColumn(
            state = listState,
            modifier = modifier
                .fillMaxSize()
                .then(blockSwipeModifier),
            contentPadding = PaddingValues(
                start = 16.dp,
                end = 16.dp,
                top = statusBarTop + KnockitHeaderHeight + 18.dp,
                bottom = navBarBottom + contentPaddingBottom + 16.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(key = "floors_hero") {
                FloorsHeroCard(
                    totalLive = totalLive,
                    totalFloors = floors.size,
                    totalRooms = selectedBuilding.totalRooms,
                    isPreview = isPreview,
                    modifier = Modifier.staggeredReveal(0),
                )
            }

            item(key = "building_selector") {
                SegmentedGlassStrip(
                    options = CampusRoomCatalog.buildings,
                    selected = selectedBuilding,
                    label = { building -> building.name },
                    onSelect = { building -> selectedBuildingName = building.name },
                    height = 46.dp,
                    modifier = Modifier.staggeredReveal(1),
                )
            }

            item(key = "floors_directory_list") {
                AnimatedContent(
                    targetState = selectedBuilding.name,
                    transitionSpec = {
                        val fromIdx = buildings.indexOfFirst { it.name == initialState }.coerceAtLeast(0)
                        val toIdx = buildings.indexOfFirst { it.name == targetState }.coerceAtLeast(0)
                        val dir = if (toIdx >= fromIdx) 1 else -1
                        val slideSpec = tween<IntOffset>(180, easing = FastOutSlowInEasing)
                        val fadeSpec = tween<Float>(180, easing = FastOutSlowInEasing)
                        (slideInHorizontally(slideSpec) { slideOffsetPx * dir } + fadeIn(fadeSpec)) togetherWith
                            (slideOutHorizontally(slideSpec) { -slideOffsetPx * dir } + fadeOut(fadeSpec))
                    },
                    label = "blockSwitchSlide",
                ) { buildingKey ->
                    val activeBuilding = CampusRoomCatalog.building(buildingKey)
                        ?: CampusRoomCatalog.buildings.first()
                    val activeCanonical = CampusRoomCatalog.normalizeBuilding(activeBuilding.name)
                    val activeLiveByFloor = remember(locations, activeCanonical) {
                        locations
                            .filter {
                                it.isLive &&
                                    !it.floor.isNullOrBlank() &&
                                    CampusRoomCatalog.normalizeBuilding(it.building) == activeCanonical
                            }
                            .groupBy { normalizeFloorCode(it.floor) }
                            .mapValues { (_, list) ->
                                list.sortedWith(
                                    compareByDescending<FacultyLocation> { it.facultyId in pinnedIds }
                                        .thenByDescending { it.confidence }
                                        .thenBy { it.facultyName.lowercase() },
                                )
                            }
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        SectionLabel(
                            text = "${activeBuilding.name} Directory",
                            trailing = "${activeBuilding.totalRooms} rooms",
                            modifier = Modifier.padding(top = 6.dp),
                        )
                        activeBuilding.floors.forEach { floor ->
                            val facultyOnFloor = activeLiveByFloor[floor.code].orEmpty()
                            val isExpanded = floor.code in expandedCodes
                            FloorAccordionCard(
                                floor = floor,
                                liveFaculty = facultyOnFloor,
                                pinnedIds = pinnedIds,
                                nowMs = nowMs,
                                expanded = isExpanded,
                                onToggleExpand = {
                                    expandedCodes = if (isExpanded) {
                                        expandedCodes - floor.code
                                    } else {
                                        expandedCodes + floor.code
                                    }
                                },
                                onFacultyClick = onFacultyClick,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FloorsHeroCard(
    totalLive: Int,
    totalFloors: Int,
    totalRooms: Int,
    isPreview: Boolean,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    Row(
        modifier = modifier
            .fillMaxWidth()
            .glassCard()
            .padding(horizontal = 20.dp, vertical = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(
                text = "Floor Explorer",
                style = Knockit.type.title,
                color = p.ink,
                maxLines = 1,
            )
            Spacer(Modifier.height(4.dp))
            Text(
                text = "$totalFloors floors · $totalRooms mapped rooms",
                style = Knockit.type.caption,
                color = p.inkSoft,
            )
        }
        Spacer(Modifier.width(12.dp))
        Column(horizontalAlignment = Alignment.End) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                StatusDot(
                    color = if (isPreview) p.inkSoft else if (totalLive > 0) p.good else p.inkSoft,
                    pulsing = totalLive > 0 && !isPreview,
                    size = 6.dp,
                )
                BlurCounter(
                    count = totalLive,
                    style = Knockit.type.number.copy(fontSize = Knockit.type.title.fontSize),
                    color = p.ink,
                )
            }
            Text(
                text = if (isPreview) "preview live" else "live now",
                style = Knockit.type.micro,
                color = p.inkSoft,
            )
        }
    }
}

@Composable
private fun FloorAccordionCard(
    floor: CampusFloor,
    liveFaculty: List<FacultyLocation>,
    pinnedIds: Set<String>,
    nowMs: Long,
    expanded: Boolean,
    onToggleExpand: () -> Unit,
    onFacultyClick: (FacultyLocation) -> Unit,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val headerSource = remember { MutableInteractionSource() }
    val chevronRotation by animateFloatAsState(
        targetValue = if (expanded) 180f else 0f,
        animationSpec = KnockitMotion.SnappySpring(),
        label = "floorChevron",
    )
    val hasLive = liveFaculty.isNotEmpty()
    val badgeShape = RoundedCornerShape(14.dp)

    Column(
        modifier = modifier
            .fillMaxWidth()
            .animateContentSize(spring(stiffness = 500f, dampingRatio = 1f))
            .glassCard(elevated = expanded),
    ) {
        // Accordion header
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .pressScale(headerSource, 0.985f, hapticOnPress = false)
                .clickable(
                    interactionSource = headerSource,
                    indication = null,
                    role = Role.Button,
                ) {
                    haptics.tick()
                    onToggleExpand()
                }
                .padding(horizontal = 18.dp, vertical = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(badgeShape)
                    .background(
                        if (hasLive) p.good.copy(alpha = if (p.dark) 0.18f else 0.14f)
                        else p.ink.copy(alpha = if (p.dark) 0.08f else 0.06f),
                    )
                    .border(
                        width = 0.8.dp,
                        color = if (hasLive) p.good.copy(alpha = 0.38f) else p.glassEdgeLo,
                        shape = badgeShape,
                    ),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = floor.shortLabel,
                    style = Knockit.type.monoStrong.copy(fontSize = Knockit.type.titleMedium.fontSize),
                    color = if (hasLive) p.good else p.ink,
                )
            }

            Spacer(Modifier.width(14.dp))

            Column(Modifier.weight(1f)) {
                Text(
                    text = floor.label,
                    style = Knockit.type.titleMedium,
                    color = p.ink,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.height(2.dp))
                Text(
                    text = "${floor.rooms.size} rooms",
                    style = Knockit.type.caption,
                    color = p.inkSoft,
                )
            }

            Spacer(Modifier.width(10.dp))

            // Compact live faculty count pill using BlurCounter
            Row(
                modifier = Modifier
                    .clip(KnockitRadius.CapsuleShape)
                    .background(
                        if (hasLive) p.good.copy(alpha = if (p.dark) 0.18f else 0.14f)
                        else p.ink.copy(alpha = if (p.dark) 0.08f else 0.06f),
                    )
                    .border(
                        width = 0.8.dp,
                        color = if (hasLive) p.good.copy(alpha = 0.38f) else p.glassEdgeLo,
                        shape = KnockitRadius.CapsuleShape,
                    )
                    .padding(horizontal = 10.dp, vertical = 5.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                if (hasLive) {
                    StatusDot(color = p.good, pulsing = true, size = 5.dp)
                }
                BlurCounter(
                    count = liveFaculty.size,
                    style = Knockit.type.monoStrong.copy(fontSize = Knockit.type.caption.fontSize),
                    color = if (hasLive) p.good else p.inkSoft,
                )
                Text(
                    text = "live",
                    style = Knockit.type.micro,
                    color = if (hasLive) p.good else p.inkSoft,
                )
            }

            Spacer(Modifier.width(6.dp))

            Icon(
                imageVector = Icons.Rounded.ExpandMore,
                contentDescription = if (expanded) "Collapse floor" else "Expand floor",
                tint = p.inkSoft,
                modifier = Modifier
                    .size(22.dp)
                    .graphicsLayer { rotationZ = chevronRotation },
            )
        }

        // Expandable accordion body
        AnimatedVisibility(
            visible = expanded,
            enter = expandVertically(
                animationSpec = KnockitMotion.LiquidSpring(),
                expandFrom = Alignment.Top,
            ) + fadeIn(KnockitMotion.FadeSpec(220)),
            exit = shrinkVertically(
                animationSpec = KnockitMotion.SnappySpring(),
                shrinkTowards = Alignment.Top,
            ) + fadeOut(KnockitMotion.FadeSpec(160)),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, bottom = 16.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                HorizontalDivider(color = p.inkFaint, thickness = 0.7.dp)

                if (hasLive) {
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = "LIVE ON THIS FLOOR",
                        style = Knockit.type.micro,
                        color = p.good,
                        modifier = Modifier.padding(horizontal = 4.dp),
                    )
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        liveFaculty.forEach { faculty ->
                            FloorFacultyRow(
                                faculty = faculty,
                                isPinned = faculty.facultyId in pinnedIds,
                                nowMs = nowMs,
                                onClick = { onFacultyClick(faculty) },
                            )
                        }
                    }
                    Spacer(Modifier.height(4.dp))
                }

                Text(
                    text = "ROOMS (${floor.rooms.size})",
                    style = Knockit.type.micro,
                    color = p.inkSoft,
                    modifier = Modifier.padding(horizontal = 4.dp, vertical = 2.dp),
                )

                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    floor.rooms.forEach { roomName ->
                        val occupants = remember(liveFaculty, roomName) {
                            liveFaculty.filter { !it.room.isNullOrBlank() && roomMatches(it.room, roomName) }
                        }
                        FloorRoomRow(
                            roomName = roomName,
                            occupants = occupants,
                            onClick = if (occupants.isNotEmpty()) {
                                { onFacultyClick(occupants.first()) }
                            } else {
                                null
                            },
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun FloorFacultyRow(
    faculty: FacultyLocation,
    isPinned: Boolean,
    nowMs: Long,
    onClick: () -> Unit,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val src = remember { MutableInteractionSource() }
    val confColor = confidenceColor(faculty.confidence, p)

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .pressScale(src, 0.98f, hapticOnPress = false)
            .glassInner(shape = KnockitRadius.InnerShape)
            .clickable(
                interactionSource = src,
                indication = null,
                role = Role.Button,
            ) {
                haptics.tick()
                onClick()
            }
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        FacultyInitialsAvatar(
            initials = faculty.initials,
            isLive = faculty.isLive,
            size = 38.dp,
        )
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                Text(
                    text = faculty.facultyName,
                    style = Knockit.type.bodyStrong,
                    color = p.ink,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false),
                )
                if (isPinned) {
                    Icon(
                        imageVector = Icons.Rounded.PushPin,
                        contentDescription = "Pinned",
                        tint = p.warn,
                        modifier = Modifier.size(13.dp),
                    )
                }
            }
            Spacer(Modifier.height(2.dp))
            val subtitle = buildString {
                append(faculty.displayRoom)
                faculty.availabilityLabel?.let { append(" · ").append(it) }
            }
            Text(
                text = subtitle,
                style = Knockit.type.caption,
                color = p.inkSoft,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Spacer(Modifier.width(8.dp))
        Column(horizontalAlignment = Alignment.End) {
            Text(
                text = "${faculty.confidencePercent}%",
                style = Knockit.type.monoStrong.copy(fontSize = Knockit.type.caption.fontSize),
                color = confColor,
            )
            Text(
                text = faculty.freshnessLabel(nowMs),
                style = Knockit.type.mono.copy(fontSize = Knockit.type.micro.fontSize),
                color = p.inkSoft,
            )
        }
        Spacer(Modifier.width(2.dp))
        Icon(
            imageVector = Icons.Rounded.ChevronRight,
            contentDescription = null,
            tint = p.inkSoft.copy(alpha = 0.7f),
            modifier = Modifier.size(18.dp),
        )
    }
}

@Composable
private fun FloorRoomRow(
    roomName: String,
    occupants: List<FacultyLocation>,
    onClick: (() -> Unit)?,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val occupied = occupants.isNotEmpty()
    val clickMod = if (onClick != null) {
        val src = remember { MutableInteractionSource() }
        Modifier
            .pressScale(src, 0.985f, hapticOnPress = false)
            .clickable(interactionSource = src, indication = null, role = Role.Button) {
                haptics.tick()
                onClick()
            }
    } else {
        Modifier
    }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .then(clickMod)
            .clip(RoundedCornerShape(14.dp))
            .background(
                if (occupied) p.good.copy(alpha = if (p.dark) 0.11f else 0.09f)
                else Color.Transparent,
            )
            .padding(horizontal = 10.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = Icons.Rounded.MeetingRoom,
            contentDescription = null,
            tint = if (occupied) p.good else p.inkSoft.copy(alpha = 0.65f),
            modifier = Modifier.size(16.dp),
        )
        Spacer(Modifier.width(10.dp))
        Text(
            text = roomName,
            style = if (occupied) Knockit.type.bodyStrong.copy(fontSize = Knockit.type.label.fontSize) else Knockit.type.label,
            color = if (occupied) p.ink else p.ink.copy(alpha = 0.84f),
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        if (occupied) {
            Spacer(Modifier.width(8.dp))
            val label = if (occupants.size == 1) {
                occupants.first().facultyName.substringAfterLast(' ').ifBlank { "Live" }
            } else {
                "${occupants.size} live"
            }
            StatusPill(
                label = label,
                color = p.good,
                pulsing = true,
            )
        }
    }
}

private fun normalizeFloorCode(raw: String?): String {
    val trimmed = raw?.trim().orEmpty()
    return when {
        trimmed.equals("ground", ignoreCase = true) || trimmed.equals("g", ignoreCase = true) -> "0"
        else -> trimmed
    }
}

private fun roomMatches(facultyRoom: String?, catalogRoom: String): Boolean {
    if (facultyRoom.isNullOrBlank()) return false
    val a = facultyRoom.trim().lowercase()
    val b = catalogRoom.trim().lowercase()
    if (a.isEmpty() || b.isEmpty()) return false
    if (a == b) return true
    if (a.contains(b) || b.contains(a)) return true
    // Match short room code tokens like "e-008", "f-104", "201", "306".
    val codeRegex = Regex("""(?:e|f)-\d{3}|\b[2-4]\d{2}\b""")
    val codeA = codeRegex.find(a)?.value
    val codeB = codeRegex.find(b)?.value
    return codeA != null && codeA == codeB
}
