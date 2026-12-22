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
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.LocationOff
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
import app.knockit.data.LastSeenLocation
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
 * Contrast-safe semantic color for faculty `availability` status labels.
 * Returns `null` for neutral/custom strings so callers can use muted `inkSoft`.
 */
internal fun availabilityAccent(availability: String, palette: KnockitPalette): Color? {
    val norm = availability.trim().lowercase()
    return when {
        norm.contains("avail") || norm.contains("free") || norm.contains("office") || norm.contains("open") ->
            if (palette.dark) palette.good else Color(0xFF0E6E58)
        norm.contains("class") || norm.contains("meeting") || norm.contains("teach") ||
            norm.contains("lecture") || norm.contains("lab") ->
            if (palette.dark) palette.warn else Color(0xFF8C560C)
        norm.contains("busy") || norm.contains("dnd") || norm.contains("do not") ->
            if (palette.dark) palette.bad else Color(0xFFB33824)
        else -> null
    }
}

/**
 * Sleek frosted glass faculty row card showing live initials halo, room capsule,
 * optional availability pill & note, tabular confidence, freshness label, and
 * spring-animated pin toggle.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun FacultyCard(
    faculty: FacultyLocation,
    isPinned: Boolean,
    nowMs: Long,
    onClick: () -> Unit,
    onTogglePin: () -> Unit,
    modifier: Modifier = Modifier,
    lastSeen: LastSeenLocation? = null,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val cardInteraction = remember { MutableInteractionSource() }
    val showLiveLocation = faculty.isLive && faculty.hasLocation
    val confColor = if (showLiveLocation) {
        confidenceColor(faculty.confidence, p)
    } else {
        p.inkSoft
    }

    val roomLabel = faculty.displayRoom
    val freshness = faculty.freshnessLabel(nowMs)
    val availability = faculty.availabilityLabel
    val note = faculty.noteText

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

        // Center: name, department, room + optional availability pills, wayfinding, optional note.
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

            Spacer(Modifier.height(3.dp))

            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                RoomPill(
                    room = roomLabel,
                    isLive = showLiveLocation,
                    hasLocation = faculty.hasLocation,
                )
                if (availability != null) {
                    AvailabilityPill(label = availability)
                }
            }

            val secondaryLocationLine = if (!faculty.hasLocation && lastSeen != null) {
                "Last: ${lastSeen.room} · ${lastSeen.wayfindingLine} · ${lastSeen.freshnessLabel(nowMs)}"
            } else {
                faculty.wayfindingLine
            }
            Text(
                text = secondaryLocationLine,
                style = Knockit.type.caption,
                color = p.inkSoft,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )

            if (note != null) {
                Text(
                    text = note,
                    style = Knockit.type.caption,
                    color = p.inkSoft.copy(alpha = if (p.dark) 0.88f else 0.92f),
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
                text = when {
                    showLiveLocation -> "${faculty.confidencePercent}%"
                    faculty.isLive -> "Live"
                    else -> "Off"
                },
                style = Knockit.type.monoStrong.copy(
                    fontWeight = FontWeight.SemiBold,
                ),
                color = if (faculty.isLive && !faculty.hasLocation) {
                    if (p.dark) p.good else Color(0xFF0E6E58)
                } else {
                    confColor
                },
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

/**
 * Compact contrast-safe status capsule for faculty `availability` labels
 * (`Available`, `In Class`, `Busy`, etc.).
 */
@Composable
internal fun AvailabilityPill(
    label: String,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val accent = availabilityAccent(label, p)
    val fill = when {
        accent != null && p.dark -> accent.copy(alpha = 0.16f)
        accent != null && !p.dark -> accent.copy(alpha = 0.11f)
        p.dark -> p.ink.copy(alpha = 0.10f)
        else -> p.ink.copy(alpha = 0.06f)
    }
    val borderColor = when {
        accent != null -> accent.copy(alpha = if (p.dark) 0.36f else 0.28f)
        else -> p.glassEdgeLo
    }
    val textColor = accent ?: p.inkSoft
    val dotColor = accent ?: p.inkSoft

    Row(
        modifier = modifier
            .clip(KnockitRadius.CapsuleShape)
            .background(fill)
            .border(0.75.dp, borderColor, KnockitRadius.CapsuleShape)
            .padding(horizontal = 8.dp, vertical = 3.5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Box(
            modifier = Modifier
                .size(5.dp)
                .clip(CircleShape)
                .background(dotColor),
        )
        Text(
            text = label,
            style = Knockit.type.micro.copy(fontWeight = FontWeight.SemiBold),
            color = textColor,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun RoomPill(
    room: String,
    isLive: Boolean,
    hasLocation: Boolean,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val pillFill = when {
        isLive && p.dark -> Color(0x224CC9A6)
        isLive && !p.dark -> Color(0x1817876E)
        p.dark -> p.ink.copy(alpha = 0.08f)
        else -> p.ink.copy(alpha = 0.06f)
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
            imageVector = if (hasLocation) Icons.Rounded.Place else Icons.Rounded.LocationOff,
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
