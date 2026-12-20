package app.knockit.ui.screens

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarOutline
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.data.FacultyLocation
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.glassCapsule
import app.knockit.ui.components.glassCard
import app.knockit.ui.components.pressScale
import app.knockit.ui.components.rememberKnockitHaptics
import app.knockit.ui.components.rememberReduceMotion
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitPalette
import app.knockit.ui.theme.KnockitRadius

/**
 * Semantic color for room confidence (`>= 75%` good, `>= 50%` warn, else bad).
 * Uses deepened Light-mode hues so small tabular mono text clears WCAG AA (`>= 4.5:1`)
 * even over sky/sand-tinted morning glass cards.
 */
internal fun confidenceColor(confidence: Double, palette: KnockitPalette): Color = when {
    confidence >= 0.75 -> if (palette.dark) palette.good else Color(0xFF0E6E58)
    confidence >= 0.50 -> if (palette.dark) palette.warn else Color(0xFF8C560C)
    else -> if (palette.dark) palette.bad else Color(0xFFB33824)
}

/**
 * Sleek frosted glass faculty row card showing live initials halo, room capsule,
 * tabular confidence percentage, freshness label, and spring-animated pin toggle.
 */
@Composable
fun FacultyCard(
    faculty: FacultyLocation,
    isPinned: Boolean,
    nowMs: Long,
    onClick: () -> Unit,
    onTogglePin: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val cardInteraction = remember { MutableInteractionSource() }
    val confColor = if (faculty.isLive) {
        confidenceColor(faculty.confidence, p)
    } else {
        p.inkSoft
    }

    val roomLabel = when {
        !faculty.isLive -> "Offline"
        faculty.room.isNullOrBlank() -> "Locating..."
        else -> faculty.room
    }
    val freshness = faculty.freshnessLabel(nowMs)

    Row(
        modifier = modifier
            .fillMaxWidth()
            .pressScale(cardInteraction, pressedScale = 0.975f)
            .glassCard(shape = KnockitRadius.CardShape)
            .clickable(
                interactionSource = cardInteraction,
                indication = null,
                role = Role.Button,
            ) {
                haptics.light()
                onClick()
            }
            .padding(start = 16.dp, end = 6.dp, top = 14.dp, bottom = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // Left: soft glass initials circle with animated emerald pulse ring when live.
        FacultyInitialsAvatar(
            initials = faculty.initials,
            isLive = faculty.isLive,
            size = 48.dp,
        )

        Spacer(Modifier.width(14.dp))

        // Center: name, department, prominent room capsule, and floor/building caption.
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(
                text = faculty.facultyName,
                style = Knockit.type.titleMedium,
                color = p.ink,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )

            if (faculty.department.isNotBlank()) {
                Text(
                    text = faculty.department,
                    style = Knockit.type.caption,
                    color = p.inkSoft,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }

            Spacer(Modifier.height(4.dp))

            RoomPill(
                room = roomLabel,
                isLive = faculty.isLive,
            )

            if (faculty.isLive && faculty.hasLocation) {
                Text(
                    text = "${faculty.floorLabel} · ${faculty.building}",
                    style = Knockit.type.caption,
                    color = p.inkSoft,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            } else if (!faculty.isLive) {
                Text(
                    text = "Not sharing location",
                    style = Knockit.type.caption,
                    color = p.inkSoft,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }

        Spacer(Modifier.width(8.dp))

        // Right: tabular confidence + freshness clock, alongside 48dp pin toggle.
        Column(
            horizontalAlignment = Alignment.End,
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Text(
                text = if (faculty.isLive) "${faculty.confidencePercent}%" else "Off",
                style = Knockit.type.monoStrong.copy(
                    fontWeight = FontWeight.SemiBold,
                ),
                color = confColor,
                maxLines = 1,
            )

            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Icon(
                    imageVector = Icons.Rounded.Schedule,
                    contentDescription = null,
                    tint = p.inkSoft.copy(alpha = 0.72f),
                    modifier = Modifier.size(11.dp),
                )
                Text(
                    text = freshness,
                    style = Knockit.type.mono.copy(
                        fontSize = Knockit.type.caption.fontSize,
                    ),
                    color = p.inkSoft,
                    maxLines = 1,
                )
            }
        }

        PinStarButton(
            isPinned = isPinned,
            facultyName = faculty.facultyName,
            onToggle = onTogglePin,
        )
    }
}

/**
 * Circular frosted-glass initials badge with a soft pulsing emerald halo when live.
 */
@Composable
internal fun FacultyInitialsAvatar(
    initials: String,
    isLive: Boolean,
    size: Dp,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val reduceMotion = rememberReduceMotion()
    val pulse = if (isLive && !reduceMotion) {
        val infinite = rememberInfiniteTransition(label = "avatarLivePulse")
        val t by infinite.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 2200, easing = LinearEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "avatarPulseT",
        )
        t
    } else {
        0f
    }

    val ringColor = if (isLive) p.good else p.inkFaint
    val fillTint = if (isLive) {
        if (p.dark) Color(0x1E4CC9A6) else Color(0x2217876E)
    } else {
        if (p.dark) Color(0x14FFFFFF) else Color(0x66FFFFFF)
    }

    Box(
        modifier = modifier.size(size + 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.size(size + 8.dp)) {
            val baseRadius = (size.toPx() / 2f) + 1.dp.toPx()
            if (isLive && !reduceMotion) {
                val expandRadius = baseRadius + pulse * 4.dp.toPx()
                val ringAlpha = ((1f - pulse) * 0.48f).coerceIn(0f, 1f)
                drawCircle(
                    color = p.good.copy(alpha = ringAlpha),
                    radius = expandRadius,
                    style = Stroke(width = 1.6.dp.toPx()),
                )
            }
            drawCircle(
                color = ringColor.copy(alpha = if (isLive) 0.58f else 0.7f),
                radius = baseRadius,
                style = Stroke(width = 1.25.dp.toPx()),
            )
        }

        Box(
            modifier = Modifier
                .size(size)
                .clip(CircleShape)
                .background(fillTint)
                .border(0.75.dp, if (p.dark) p.glassEdgeHi else Color.White.copy(alpha = 0.78f), CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = initials,
                style = if (size >= 60.dp) Knockit.type.title else Knockit.type.bodyStrong,
                color = if (isLive) p.ink else p.inkSoft,
                maxLines = 1,
            )
        }
    }
}

@Composable
private fun RoomPill(
    room: String,
    isLive: Boolean,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val pillFill = when {
        isLive && p.dark -> Color(0x224CC9A6)
        isLive && !p.dark -> Color(0x1817876E)
        else -> if (p.dark) Color(0x1AFFFFFF) else Color(0x99FFFFFF)
    }
    val contentTint = if (isLive) {
        if (p.dark) p.good else Color(0xFF0E6E58)
    } else {
        p.inkSoft
    }

    Row(
        modifier = modifier
            .glassCapsule(fill = pillFill)
            .padding(horizontal = 9.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Icon(
            imageVector = Icons.Rounded.Place,
            contentDescription = null,
            tint = contentTint,
            modifier = Modifier.size(13.dp),
        )
        Text(
            text = room,
            style = Knockit.type.label.copy(
                color = if (isLive) p.ink else p.inkSoft,
                fontWeight = FontWeight.SemiBold,
            ),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun PinStarButton(
    isPinned: Boolean,
    facultyName: String,
    onToggle: () -> Unit,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val src = remember { MutableInteractionSource() }
    val popScale = remember { Animatable(1f) }
    val tint by animateColorAsState(
        targetValue = if (isPinned) {
            if (p.dark) p.warn else Color(0xFF8C560C)
        } else {
            p.inkSoft.copy(alpha = if (p.dark) 0.78f else 0.85f)
        },
        animationSpec = KnockitMotion.FadeSpec(200),
        label = "pinStarTint",
    )

    LaunchedEffect(isPinned) {
        if (isPinned) {
            popScale.snapTo(0.76f)
            popScale.animateTo(1f, KnockitMotion.PopSpring())
        } else {
            popScale.animateTo(1f, KnockitMotion.SnappySpring())
        }
    }

    Box(
        modifier = Modifier
            .size(48.dp)
            .pressScale(src, pressedScale = 0.84f)
            .clickable(
                interactionSource = src,
                indication = null,
                role = Role.Button,
            ) {
                haptics.toggle(!isPinned)
                onToggle()
            }
            .semantics {
                contentDescription = if (isPinned) {
                    "Unpin $facultyName"
                } else {
                    "Pin $facultyName"
                }
            },
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = if (isPinned) Icons.Rounded.Star else Icons.Rounded.StarOutline,
            contentDescription = null,
            tint = tint,
            modifier = Modifier
                .size(21.dp)
                .graphicsLayer {
                    scaleX = popScale.value
                    scaleY = popScale.value
                },
        )
    }
}
