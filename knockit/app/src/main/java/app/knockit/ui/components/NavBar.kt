package app.knockit.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material.icons.outlined.Sensors
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.Sensors
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitPalette
import app.knockit.ui.theme.KnockitRadius
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Primary top-level destinations for KNOCKIT.
 */
enum class KnockitTab(
    val label: String,
    val icon: ImageVector,
    val selectedIcon: ImageVector,
) {
    LIVE("Live", Icons.Outlined.Sensors, Icons.Rounded.Sensors),
    FLOORS("Floors", Icons.Outlined.Layers, Icons.Rounded.Layers),
    SETTINGS("Settings", Icons.Outlined.Tune, Icons.Rounded.Tune),
}

val KnockitNavBarHeight: Dp = 66.dp
val KnockitNavBarClearance: Dp = 104.dp

private val BarInset = 6.dp
private val LensGap = 2.dp

private fun mix(a: Float, b: Float, t: Float) = a + (b - a) * t

/**
 * Floating iOS liquid-glass capsule bottom navigation bar (`66.dp` height) with a spring-animated
 * sliding glass lens pill (`dampingRatio = 0.76f`), interactive drag-to-scrub gesture, velocity
 * squash-and-stretch, haptic ticks, and icon pop on switch.
 */
@Composable
fun KnockitNavBar(
    selectedTab: KnockitTab,
    onSelectTab: (KnockitTab) -> Unit,
    modifier: Modifier = Modifier,
    tabs: List<KnockitTab> = KnockitTab.entries,
    pagerOffset: Float? = null,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    val selectedIndex = tabs.indexOf(selectedTab).coerceAtLeast(0)
    val currentSelected by rememberUpdatedState(selectedIndex)
    val currentOnSelect by rememberUpdatedState(onSelectTab)
    val count = tabs.size.coerceAtLeast(1)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxWidth()
                .height(KnockitNavBarHeight),
        ) {
            val slot = (maxWidth - BarInset * 2) / count
            val slotPx = with(density) { slot.toPx() }.coerceAtLeast(1f)
            val insetPx = with(density) { BarInset.toPx() }
            val gapPx = with(density) { LensGap.toPx() }
            val lensW = (slotPx - gapPx * 2).coerceAtLeast(1f)
            val maxX = slotPx * (count - 1)

            val lensX = remember { Animatable(selectedIndex * slotPx) }
            var pressed by remember { mutableStateOf(false) }
            var dragging by remember { mutableStateOf(false) }
            val lastSlot = remember { FloatArray(1) { slotPx } }

            LaunchedEffect(selectedIndex, slotPx, pagerOffset) {
                if (dragging) return@LaunchedEffect
                if (pagerOffset != null) {
                    val target = (pagerOffset.coerceIn(0f, (count - 1).toFloat())) * slotPx
                    lastSlot[0] = slotPx
                    lensX.snapTo(target)
                } else {
                    val target = selectedIndex * slotPx
                    if (lastSlot[0] != slotPx) {
                        lastSlot[0] = slotPx
                        lensX.snapTo(target)
                    } else {
                        lensX.animateTo(target, KnockitMotion.LensSpring())
                    }
                }
            }

            val lift by animateFloatAsState(
                targetValue = if (pressed || dragging) 1f else 0f,
                animationSpec = spring(dampingRatio = 0.52f, stiffness = 500f),
                label = "navLensLift",
            )

            // Drag-to-scrub liquid lens across tabs (bubbles after clickable handles taps).
            val dragModifier = Modifier.pointerInput(slotPx, insetPx, count) {
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false)
                    val startLeft = lensX.value
                    val onLens = (down.position.x - insetPx) in startLeft..(startLeft + slotPx)
                    if (onLens) pressed = true
                    try {
                        val start = awaitHorizontalTouchSlopOrCancellation(down.id) { change, _ ->
                            change.consume()
                        } ?: return@awaitEachGesture
                        dragging = true
                        val grab = if (onLens) down.position.x - insetPx - startLeft else slotPx / 2f
                        var hovered = (startLeft / slotPx).roundToInt()
                        val tracker = VelocityTracker()
                        fun follow(x: Float) {
                            val target = (x - insetPx - grab).coerceIn(0f, maxX)
                            val now = (target / slotPx).roundToInt()
                            if (now != hovered) {
                                hovered = now
                                haptics.tick()
                            }
                            scope.launch { lensX.animateTo(target, KnockitMotion.FollowSpring()) }
                        }
                        tracker.addPosition(start.uptimeMillis, start.position)
                        follow(start.position.x)
                        horizontalDrag(start.id) { change ->
                            tracker.addPosition(change.uptimeMillis, change.position)
                            follow(change.position.x)
                            change.consume()
                        }
                        val velocity = tracker.calculateVelocity().x.coerceIn(-slotPx * 12f, slotPx * 12f)
                        val projected = (lensX.targetValue + velocity * 0.08f).coerceIn(0f, maxX)
                        val snapIndex = (projected / slotPx).roundToInt().coerceIn(0, count - 1)
                        dragging = false
                        haptics.tick()
                        scope.launch {
                            lensX.animateTo(snapIndex * slotPx, KnockitMotion.LensSpring(), initialVelocity = velocity)
                        }
                        if (snapIndex != currentSelected) {
                            currentOnSelect(tabs[snapIndex])
                        }
                    } finally {
                        pressed = false
                        dragging = false
                    }
                }
            }

            // Frosted chrome capsule backdrop (live Haze blur when inside KnockitRoot).
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .glassChrome(shape = KnockitRadius.CapsuleShape, blurRadius = 26.dp, lightFillScale = 0.72f),
            )

            // Sliding liquid-glass lens (GPU translationX only — zero layout thrashing).
            Box(
                modifier = Modifier
                    .width(with(density) { lensW.toDp() })
                    .fillMaxHeight()
                    .padding(vertical = BarInset)
                    .graphicsLayer {
                        translationX = insetPx + lensX.value + gapPx
                        val speed = (abs(lensX.velocity) / 2200.dp.toPx()).coerceAtMost(1f)
                        val stretch = speed * 0.24f * (0.45f + 0.55f * lift)
                        scaleX = mix(1f, 1.10f, lift) * (1f + stretch)
                        scaleY = mix(1f, 1.18f, lift) * (1f - stretch * 0.30f)
                    }
                    .drawBehind { drawNavLens(p, lift) },
            )

            val lensCenter = lensX.value + slotPx / 2f
            val labelStyle = Knockit.type.micro.copy(fontSize = 11.sp, lineHeight = 13.sp)
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .then(dragModifier)
                    .padding(horizontal = BarInset),
                horizontalArrangement = Arrangement.Start,
            ) {
                tabs.forEachIndexed { i, tab ->
                    val src = remember { MutableInteractionSource() }
                    val near = (1f - abs(lensCenter - (i + 0.5f) * slotPx) / slotPx).coerceIn(0f, 1f)
                    val tint = lerp(p.inkSoft, p.ink, near)
                    val isSelected = i == selectedIndex
                    val pop by animateFloatAsState(
                        targetValue = if (isSelected) 1.06f else 1f,
                        animationSpec = KnockitMotion.PopSpring(),
                        label = "navIconPop",
                    )
                    val iconScale = pop + near * 0.06f * lift

                    Column(
                        modifier = Modifier
                            .width(slot)
                            .fillMaxHeight()
                            .pressScale(src, 0.90f)
                            .selectable(
                                selected = isSelected,
                                interactionSource = src,
                                indication = null,
                                role = Role.Tab,
                            ) {
                                if (!isSelected) {
                                    haptics.tick()
                                    onSelectTab(tab)
                                }
                            },
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center,
                    ) {
                        Icon(
                            imageVector = if (isSelected) tab.selectedIcon else tab.icon,
                            contentDescription = null,
                            tint = tint,
                            modifier = Modifier
                                .size(22.dp)
                                .graphicsLayer {
                                    scaleX = iconScale
                                    scaleY = iconScale
                                },
                        )
                        Spacer(Modifier.height(3.dp))
                        Text(
                            text = tab.label,
                            color = tint,
                            textAlign = TextAlign.Center,
                            maxLines = 1,
                            style = labelStyle,
                        )
                    }
                }
            }
        }
    }
}

private fun DrawScope.lensStroke(brush: Brush, width: Float, radius: Float) {
    val half = width / 2f
    val inner = Size((size.width - width).coerceAtLeast(0f), (size.height - width).coerceAtLeast(0f))
    val outline = RoundedCornerShape((radius - half).coerceAtLeast(0f))
        .createOutline(inner, layoutDirection, this)
    translate(half, half) {
        drawOutline(outline, brush, style = Stroke(width))
    }
}

private fun DrawScope.drawNavLens(p: KnockitPalette, lift: Float) {
    val radius = size.height / 2f
    val fill = RoundedCornerShape(radius).createOutline(size, layoutDirection, this)
    val l = lift.coerceIn(0f, 1f)
    val topColor = lerp(p.lensTop, Color.White.copy(alpha = if (p.dark) 0.14f else 0.42f), l)
    val botColor = lerp(p.lensBottom, Color.White.copy(alpha = if (p.dark) 0.05f else 0.18f), l)
    drawOutline(fill, Brush.verticalGradient(listOf(topColor, botColor)))
    if (l > 0.01f) {
        drawOutline(
            fill,
            Brush.radialGradient(
                listOf(Color.White.copy(alpha = 0.44f * l), Color.Transparent),
                center = Offset(size.width * 0.30f, size.height * 0.12f),
                radius = size.width * 0.56f,
            ),
        )
        drawOutline(
            fill,
            Brush.verticalGradient(0.65f to Color.Transparent, 1f to Color.White.copy(alpha = 0.22f * l)),
        )
    }
    val strokePx = mix(1f, 1.5f, l).dp.toPx()
    lensStroke(glassRimBrush(p), strokePx, radius)
    if (l > 0.01f) {
        lensStroke(
            Brush.linearGradient(
                listOf(
                    Color.White.copy(alpha = 0.92f * l),
                    Color.White.copy(alpha = 0.22f * l),
                    Color.White.copy(alpha = 0.68f * l),
                ),
            ),
            strokePx,
            radius,
        )
    }
}
