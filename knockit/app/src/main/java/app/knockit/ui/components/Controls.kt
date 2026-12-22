package app.knockit.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.CircularProgressIndicator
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sign

// ---------- Status indicator ----------

/**
 * Crisp emerald/amber/muted dot with smooth pulsing radial halo when [pulsing] is true.
 */
@Composable
fun StatusDot(
    color: Color = Knockit.colors.good,
    pulsing: Boolean = true,
    size: Dp = 8.dp,
    modifier: Modifier = Modifier,
) {
    val reduceMotion = rememberReduceMotion()
    val dotAlpha = if (pulsing && !reduceMotion) {
        val infinite = rememberInfiniteTransition(label = "statusPulse")
        val a by infinite.animateFloat(
            initialValue = 0.45f,
            targetValue = 1.0f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1200, easing = LinearEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "pulseAlpha",
        )
        a
    } else {
        1.0f
    }

    Box(
        modifier = modifier
            .size(size)
            .graphicsLayer { alpha = dotAlpha }
            .clip(CircleShape)
            .background(color),
    )
}

/**
 * Compact frosted status capsule (`Live`, `Reconnecting`, `Preview`, etc.).
 */
@Composable
fun StatusPill(
    label: String,
    color: Color = Knockit.colors.good,
    pulsing: Boolean = true,
    onClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val clickMod = if (onClick != null) {
        val src = remember { MutableInteractionSource() }
        Modifier
            .pressScale(src, 0.94f)
            .clickable(src, indication = null, role = Role.Button) {
                haptics.tick()
                onClick()
            }
    } else {
        Modifier
    }

    Row(
        modifier = modifier
            .then(clickMod)
            .glassCapsule(fill = if (p.dark) Color(0xA612161A) else Color(0xC4FFFFFF))
            .padding(start = 8.dp, end = 12.dp, top = 5.dp, bottom = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        StatusDot(color = color, pulsing = pulsing, size = 6.dp)
        BlurText(
            text = label,
            style = Knockit.type.micro,
            color = p.ink.copy(alpha = 0.92f),
        )
    }
}

// ---------- Search Bar ----------

/**
 * Minimal frosted liquid-glass search capsule with focus highlight and animated clear action.
 */
@Composable
fun SearchBar(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String = "Search professor, room, or dept",
    modifier: Modifier = Modifier,
    onSearchAction: (() -> Unit)? = null,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    val borderColor by animateColorAsState(
        targetValue = if (focused) p.ink.copy(alpha = if (p.dark) 0.42f else 0.30f) else Color.Transparent,
        animationSpec = KnockitMotion.FadeSpec(200),
        label = "searchFocusBorder",
    )

    Row(
        modifier = modifier
            .fillMaxWidth()
            .height(50.dp)
            .glassCapsule()
            .border(1.dp, borderColor, KnockitRadius.CapsuleShape)
            .padding(start = 16.dp, end = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = Icons.Rounded.Search,
            contentDescription = null,
            tint = if (focused) p.ink else p.inkSoft,
            modifier = Modifier.size(19.dp),
        )
        Spacer(Modifier.width(10.dp))
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
            if (query.isEmpty()) {
                Text(
                    text = placeholder,
                    style = Knockit.type.body,
                    color = p.inkSoft,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            BasicTextField(
                value = query,
                onValueChange = onQueryChange,
                singleLine = true,
                interactionSource = interaction,
                textStyle = Knockit.type.body.copy(color = p.ink),
                cursorBrush = SolidColor(p.accent),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = { onSearchAction?.invoke() }),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        AnimatedVisibility(
            visible = query.isNotEmpty(),
            enter = fadeIn(KnockitMotion.FadeSpec(180)) + scaleIn(KnockitMotion.PopSpring(), 0.7f),
            exit = fadeOut(KnockitMotion.FadeSpec(150)) + scaleOut(KnockitMotion.SnappySpring(), 0.7f),
        ) {
            val clearSrc = remember { MutableInteractionSource() }
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .pressScale(clearSrc, 0.88f)
                    .clickable(
                        interactionSource = clearSrc,
                        indication = null,
                        role = Role.Button,
                    ) {
                        haptics.tick()
                        onQueryChange("")
                    }
                    .semantics { contentDescription = "Clear search" },
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    Modifier
                        .size(24.dp)
                        .clip(CircleShape)
                        .background(p.inkFaint),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Close,
                        contentDescription = null,
                        tint = p.ink,
                        modifier = Modifier.size(14.dp),
                    )
                }
            }
        }
    }
}

// ---------- Sliding liquid-glass segmented strip & floor filter ----------

val DefaultFloorLabels: List<String> = listOf("All", "G", "1", "2", "3", "4")

/**
 * Reusable iOS liquid-glass segmented capsule with a spring-animated sliding glass lens pill.
 */
@Composable
fun <T> SegmentedGlassStrip(
    options: List<T>,
    selected: T,
    label: (T) -> String,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    height: Dp = 44.dp,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    val count = options.size.coerceAtLeast(1)
    val selectedIndex = options.indexOf(selected).coerceAtLeast(0)
    val currentSelected by rememberUpdatedState(selectedIndex)
    val currentOptions by rememberUpdatedState(options)
    val currentOnSelect by rememberUpdatedState(onSelect)
    val inset = 4.dp

    BoxWithConstraints(
        modifier = modifier
            .fillMaxWidth()
            .height(height)
            .glassCapsule(fill = if (p.dark) Color(0x1AFFFFFF) else Color(0xA3FFFFFF)),
    ) {
        val slotWidth = (maxWidth - inset * 2) / count
        val slotPx = with(density) { slotWidth.toPx() }.coerceAtLeast(1f)
        val insetPx = with(density) { inset.toPx() }
        val maxX = slotPx * (count - 1)
        val lensX = remember { Animatable(selectedIndex * slotPx) }
        val lastSlot = remember { FloatArray(1) { slotPx } }
        var dragging by remember { mutableStateOf(false) }

        LaunchedEffect(selectedIndex, slotPx) {
            val target = selectedIndex * slotPx
            if (lastSlot[0] != slotPx) {
                lastSlot[0] = slotPx
                lensX.snapTo(target)
            } else if (!dragging) {
                lensX.animateTo(target, KnockitMotion.LensSpring())
            }
        }

        val dragScrubModifier = Modifier.pointerInput(slotPx, insetPx, count) {
            awaitEachGesture {
                val down = awaitFirstDown(requireUnconsumed = false)
                try {
                    val start = awaitHorizontalTouchSlopOrCancellation(down.id) { change, _ ->
                        change.consume()
                    } ?: return@awaitEachGesture
                    dragging = true
                    val startLeft = lensX.value
                    val onLens = (down.position.x - insetPx) in startLeft..(startLeft + slotPx)
                    val grab = if (onLens) down.position.x - insetPx - startLeft else slotPx / 2f
                    var hovered = (startLeft / slotPx).roundToInt().coerceIn(0, count - 1)
                    val tracker = VelocityTracker()

                    fun follow(x: Float) {
                        val target = (x - insetPx - grab).coerceIn(0f, maxX)
                        val idx = (target / slotPx).roundToInt().coerceIn(0, count - 1)
                        if (idx != hovered) {
                            hovered = idx
                            haptics.tick()
                        }
                        scope.launch { lensX.snapTo(target) }
                    }

                    tracker.addPosition(start.uptimeMillis, start.position)
                    follow(start.position.x)
                    horizontalDrag(start.id) { change ->
                        tracker.addPosition(change.uptimeMillis, change.position)
                        follow(change.position.x)
                        change.consume()
                    }
                    val velocity = tracker.calculateVelocity().x.coerceIn(-slotPx * 10f, slotPx * 10f)
                    val projected = (lensX.value + velocity * 0.06f).coerceIn(0f, maxX)
                    val snapIndex = (projected / slotPx).roundToInt().coerceIn(0, count - 1)
                    dragging = false
                    haptics.tick()
                    scope.launch {
                        lensX.animateTo(
                            snapIndex * slotPx,
                            KnockitMotion.LensSpring(),
                            initialVelocity = velocity,
                        )
                    }
                    if (snapIndex != currentSelected) {
                        currentOptions.getOrNull(snapIndex)?.let(currentOnSelect)
                    }
                } finally {
                    dragging = false
                }
            }
        }

        // Sliding liquid-glass lens pill (GPU translationX only — zero layout thrashing).
        Box(
            modifier = Modifier
                .padding(vertical = inset)
                .width(slotWidth)
                .fillMaxHeight()
                .graphicsLayer {
                    translationX = insetPx + lensX.value
                    val speed = (abs(lensX.velocity) / 2200.dp.toPx()).coerceAtMost(1f)
                    scaleX = 1f + speed * 0.10f
                    scaleY = 1f - speed * 0.04f
                }
                .clip(KnockitRadius.CapsuleShape)
                .background(Brush.verticalGradient(listOf(p.lensTop, p.lensBottom)))
                .border(0.9.dp, glassRimBrush(p), KnockitRadius.CapsuleShape),
        )

        val lensCenter = lensX.value + slotPx / 2f
        Row(
            modifier = Modifier
                .fillMaxSize()
                .then(dragScrubModifier)
                .padding(horizontal = inset),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            options.forEachIndexed { idx, option ->
                val src = remember { MutableInteractionSource() }
                val near = (1f - abs(lensCenter - (idx + 0.5f) * slotPx) / slotPx).coerceIn(0f, 1f)
                val tint = lerp(p.inkSoft, p.ink, near)
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .pressScale(src, 0.94f)
                        .selectable(
                            selected = idx == selectedIndex,
                            interactionSource = src,
                            indication = null,
                            role = Role.Tab,
                        ) {
                            if (idx != selectedIndex) {
                                haptics.tick()
                                onSelect(option)
                            }
                        },
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = label(option),
                        style = if (near > 0.55f) Knockit.type.bodyStrong.copy(fontSize = Knockit.type.label.fontSize) else Knockit.type.label,
                        color = tint,
                        maxLines = 1,
                    )
                }
            }
        }
    }
}

/**
 * Animated floor filter strip across `All`, `G`, `1`, `2`, `3`, `4` using a sliding glass lens.
 */
@Composable
fun FloorFilterStrip(
    selectedIndex: Int,
    onSelectIndex: (Int) -> Unit,
    modifier: Modifier = Modifier,
    options: List<String> = DefaultFloorLabels,
) {
    val safeIndex = selectedIndex.coerceIn(0, (options.size - 1).coerceAtLeast(0))
    SegmentedGlassStrip(
        options = options.indices.toList(),
        selected = safeIndex,
        label = { options[it] },
        onSelect = onSelectIndex,
        modifier = modifier,
    )
}

/**
 * Label-based overload for `FloorFilterStrip`.
 */
@Composable
fun FloorFilterStrip(
    selectedLabel: String,
    onSelectLabel: (String) -> Unit,
    modifier: Modifier = Modifier,
    options: List<String> = DefaultFloorLabels,
) {
    SegmentedGlassStrip(
        options = options,
        selected = selectedLabel,
        label = { it },
        onSelect = onSelectLabel,
        modifier = modifier,
    )
}

// ---------- Liquid-glass toggle ----------

/**
 * iOS-style spring thumb switch with velocity-driven squash/stretch and liquid-glass glint.
 */
@Composable
fun GlassToggle(
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    interactionSource: MutableInteractionSource = remember { MutableInteractionSource() },
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val trackWidth = 58.dp
    val trackHeight = 32.dp
    val thumbWidth = 34.dp
    val thumbHeight = 26.dp
    val inset = 3.dp
    val pressed by interactionSource.collectIsPressedAsState()
    val track by animateColorAsState(
        targetValue = if (checked) p.good else p.inkFaint,
        animationSpec = KnockitMotion.FadeSpec(240),
        label = "toggleTrack",
    )
    val pos = remember { Animatable(if (checked) 1f else 0f) }
    LaunchedEffect(checked) {
        pos.animateTo(
            targetValue = if (checked) 1f else 0f,
            animationSpec = spring(dampingRatio = 0.62f, stiffness = Spring.StiffnessMediumLow),
        )
    }
    val lens by animateFloatAsState(
        targetValue = when {
            pressed -> 1f
            pos.isRunning -> 0.48f
            else -> 0f
        },
        animationSpec = spring(dampingRatio = 0.46f, stiffness = Spring.StiffnessMedium),
        label = "toggleLens",
    )
    val alpha by animateFloatAsState(if (enabled) 1f else 0.45f, KnockitMotion.FadeSpec(180), label = "toggleAlpha")

    Box(
        modifier = modifier
            .graphicsLayer { this.alpha = alpha }
            .size(width = trackWidth, height = trackHeight)
            .clip(KnockitRadius.CapsuleShape)
            .background(track)
            .border(1.dp, glassRimBrush(p), KnockitRadius.CapsuleShape)
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                enabled = enabled,
                role = Role.Switch,
            ) {
                haptics.toggle(!checked)
                onCheckedChange(!checked)
            },
        contentAlignment = Alignment.CenterStart,
    ) {
        Box(
            modifier = Modifier
                .offset {
                    IntOffset(
                        x = (inset.toPx() + pos.value * (trackWidth - thumbWidth - inset * 2).toPx()).roundToInt(),
                        y = 0,
                    )
                }
                .size(width = thumbWidth, height = thumbHeight)
                .graphicsLayer {
                    val v = pos.velocity
                    val stretch = (abs(v) / 7f).coerceIn(0f, 1f) * (1f - 0.5f * lens.coerceIn(0f, 1f))
                    scaleX = 1f + 0.16f * stretch
                    scaleY = 1f - 0.06f * stretch
                    transformOrigin = TransformOrigin(0.5f - 0.5f * sign(v) * stretch, 0.5f)
                }
                .graphicsLayer {
                    scaleX = 1f + 0.10f * lens
                    scaleY = 1f + 0.14f * lens
                    shape = KnockitRadius.CapsuleShape
                    clip = true
                }
                .background(Color.White.copy(alpha = 1f - 0.30f * lens))
                .drawBehind {
                    if (lens > 0.01f) {
                        drawRect(
                            Brush.radialGradient(
                                listOf(Color.White.copy(alpha = 0.36f * lens), Color.Transparent),
                                center = Offset(size.width * 0.32f, size.height * 0.22f),
                                radius = size.width * 0.45f,
                            ),
                        )
                    }
                }
                .border(
                    width = 1.dp,
                    brush = Brush.linearGradient(
                        0f to Color.White.copy(alpha = 0.72f * lens),
                        0.55f to Color.Transparent,
                        1f to Color.White.copy(alpha = 0.24f * lens),
                    ),
                    shape = KnockitRadius.CapsuleShape,
                ),
        )
    }
}

/**
 * Full-row accessible toggle setting matching iOS grouped settings rhythm.
 */
@Composable
fun GlassToggleRow(
    title: String,
    subtitle: String? = null,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val src = remember { MutableInteractionSource() }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(KnockitRadius.InnerShape)
            .clickable(
                interactionSource = src,
                indication = null,
                enabled = enabled,
                role = Role.Switch,
            ) {
                haptics.toggle(!checked)
                onCheckedChange(!checked)
            }
            .padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f).padding(end = 16.dp)) {
            Text(title, style = Knockit.type.bodyStrong, color = p.ink)
            if (subtitle != null) {
                Spacer(Modifier.height(2.dp))
                Text(subtitle, style = Knockit.type.caption, color = p.inkSoft)
            }
        }
        GlassToggle(
            checked = checked,
            onCheckedChange = onCheckedChange,
            enabled = enabled,
            interactionSource = src,
        )
    }
}

// ---------- Buttons ----------

enum class GlassButtonStyle { PRIMARY, SECONDARY, DANGER }

/**
 * Frosted liquid-glass capsule button (`PRIMARY` high-contrast/accent fill, `SECONDARY` frosted glass,
 * `DANGER` system red) with press scale and haptic tick.
 */
@Composable
fun GlassButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    style: GlassButtonStyle = GlassButtonStyle.PRIMARY,
    icon: ImageVector? = null,
    enabled: Boolean = true,
    loading: Boolean = false,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val src = remember { MutableInteractionSource() }
    val alpha by animateFloatAsState(
        targetValue = if (enabled) 1f else 0.44f,
        animationSpec = KnockitMotion.FadeSpec(180),
        label = "btnAlpha",
    )

    val bgModifier = when (style) {
        GlassButtonStyle.PRIMARY -> Modifier
            .clip(KnockitRadius.CapsuleShape)
            .background(p.ink)
        GlassButtonStyle.DANGER -> Modifier
            .clip(KnockitRadius.CapsuleShape)
            .background(if (p.dark) Color(0xFFC92A2A) else Color(0xFFD92D20))
        GlassButtonStyle.SECONDARY -> Modifier.glassCapsule()
    }
    val fg = when (style) {
        GlassButtonStyle.PRIMARY -> p.canvas
        GlassButtonStyle.DANGER -> Color.White
        GlassButtonStyle.SECONDARY -> p.ink
    }

    Box(
        modifier = modifier
            .height(50.dp)
            .graphicsLayer { this.alpha = alpha }
            .pressScale(src, 0.965f)
            .then(bgModifier)
            .clickable(
                interactionSource = src,
                indication = null,
                enabled = enabled && !loading,
                role = Role.Button,
            ) {
                haptics.tick()
                onClick()
            }
            .padding(horizontal = 20.dp),
        contentAlignment = Alignment.Center,
    ) {
        if (loading) {
            CircularProgressIndicator(
                modifier = Modifier.size(20.dp),
                color = fg,
                strokeWidth = 2.dp,
            )
        } else {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (icon != null) {
                    Icon(
                        imageVector = icon,
                        contentDescription = null,
                        tint = fg,
                        modifier = Modifier.size(18.dp),
                    )
                }
                Text(
                    text = text,
                    style = Knockit.type.bodyStrong,
                    color = fg,
                    maxLines = 1,
                )
            }
        }
    }
}

/**
 * Circular frosted chrome icon button with a comfortable `48.dp` accessible hit area.
 */
@Composable
fun GlassIconCircle(
    icon: ImageVector,
    contentDescription: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    size: Dp = 40.dp,
    tint: Color = Knockit.colors.ink,
) {
    val haptics = rememberKnockitHaptics()
    val src = remember { MutableInteractionSource() }

    Box(
        modifier = modifier
            .size(48.dp)
            .pressScale(src, 0.90f)
            .clickable(
                interactionSource = src,
                indication = null,
                role = Role.Button,
            ) {
                haptics.tick()
                onClick()
            }
            .semantics { this.contentDescription = contentDescription },
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(size)
                .glassChrome(shape = CircleShape, blurRadius = 20.dp),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(size * 0.48f),
            )
        }
    }
}

/**
 * Minimal section heading label with optional trailing caption.
 */
@Composable
fun SectionLabel(
    text: String,
    modifier: Modifier = Modifier,
    trailing: String? = null,
) {
    val p = Knockit.colors
    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 6.dp, vertical = 6.dp),
        verticalAlignment = Alignment.Bottom,
    ) {
        Text(
            text = text.uppercase(),
            style = Knockit.type.micro,
            color = p.inkSoft,
            modifier = Modifier.weight(1f),
        )
        if (trailing != null) {
            Text(
                text = trailing,
                style = Knockit.type.mono,
                color = p.inkSoft,
            )
        }
    }
}
