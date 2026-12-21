package app.knockit.ui.screens

import android.content.Context
import android.content.Intent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.Notes
import androidx.compose.material.icons.rounded.LocationOff
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Sensors
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarOutline
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import app.knockit.data.FacultyLocation
import app.knockit.data.LastSeenLocation
import app.knockit.ui.components.GlassButton
import app.knockit.ui.components.GlassButtonStyle
import app.knockit.ui.components.KnockitSheet
import app.knockit.ui.components.StatusPill
import app.knockit.ui.components.glassInner
import app.knockit.ui.components.rememberReduceMotion
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private val ClockFormatter: DateTimeFormatter = DateTimeFormatter.ofPattern("HH:mm:ss")

/**
 * Draggable iOS-style frosted detail sheet for a selected faculty member.
 * Shows live room (or graceful hidden state), availability pill, optional note,
 * wayfinding, animated confidence fill bar, freshness metadata, Pin/Unpin, and Share.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun FacultyDetailSheet(
    faculty: FacultyLocation?,
    lastSeen: LastSeenLocation? = null,
    isPinned: Boolean,
    nowMs: Long,
    isPreview: Boolean = false,
    onTogglePin: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    // Keep the last selected faculty while the exit spring slides the sheet away.
    var lastFaculty by remember { mutableStateOf(faculty) }
    if (faculty != null) {
        lastFaculty = faculty
    }

    val context = LocalContext.current
    val p = Knockit.colors
    val reduceMotion = rememberReduceMotion()
    val shown = faculty ?: lastFaculty

    KnockitSheet(
        visible = faculty != null,
        onDismiss = onDismiss,
        maxHeightFraction = 0.88f,
    ) {
        if (shown != null) {
            val showLiveLocation = shown.isLive && shown.hasLocation
            val confColor = if (showLiveLocation) {
                confidenceColor(shown.confidence, p)
            } else {
                p.inkSoft
            }
            val barProgress = remember(shown.facultyId) { Animatable(0f) }
            val targetConfidence = if (showLiveLocation) {
                shown.confidence.toFloat().coerceIn(0f, 1f)
            } else {
                0f
            }

            LaunchedEffect(shown.facultyId, targetConfidence, faculty != null) {
                if (faculty != null) {
                    if (reduceMotion) {
                        barProgress.snapTo(targetConfidence)
                    } else {
                        barProgress.snapTo(0f)
                        barProgress.animateTo(
                            targetValue = targetConfidence,
                            animationSpec = spring(dampingRatio = 0.82f, stiffness = 170f),
                        )
                    }
                }
            }

            // Header: initials halo, name, department, status & optional availability pills.
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .sheetStagger(0)
                    .padding(top = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                FacultyInitialsAvatar(
                    initials = shown.initials,
                    isLive = shown.isLive,
                    size = 64.dp,
                )

                Spacer(Modifier.height(14.dp))

                Text(
                    text = shown.facultyName,
                    style = Knockit.type.title,
                    color = p.ink,
                    textAlign = TextAlign.Center,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )

                if (shown.department.isNotBlank()) {
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = shown.department,
                        style = Knockit.type.body,
                        color = p.inkSoft,
                        textAlign = TextAlign.Center,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }

                Spacer(Modifier.height(12.dp))

                val (badgeLabel, badgeColor, badgePulse) = when {
                    isPreview && shown.isLive -> Triple("Preview · Live", p.inkSoft, true)
                    isPreview -> Triple("Preview · Away", p.inkSoft, false)
                    shown.isLive -> Triple("Live now", p.good, true)
                    else -> Triple("Offline", p.inkSoft, false)
                }

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    StatusPill(
                        label = badgeLabel,
                        color = badgeColor,
                        pulsing = badgePulse,
                    )
                    shown.availabilityLabel?.let { availability ->
                        AvailabilityPill(label = availability)
                    }
                }
            }

            Spacer(Modifier.height(22.dp))

            // Prominent current room & campus wayfinding block.
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .sheetStagger(1)
                    .glassInner(shape = KnockitRadius.InnerShape)
                    .padding(horizontal = 20.dp, vertical = 18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = when {
                        !shown.hasLocation -> "LOCATION"
                        shown.isLive -> "CURRENT ROOM"
                        else -> "LAST RECORDED ROOM"
                    },
                    style = Knockit.type.micro,
                    color = p.inkSoft,
                )

                Text(
                    text = shown.displayRoom,
                    style = Knockit.type.hero.copy(
                        fontSize = Knockit.type.title.fontSize * 1.15f,
                        lineHeight = Knockit.type.title.lineHeight * 1.1f,
                    ),
                    color = if (shown.hasLocation) p.ink else p.inkSoft,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.padding(top = 2.dp),
                ) {
                    Icon(
                        imageVector = if (shown.hasLocation) {
                            Icons.AutoMirrored.Rounded.DirectionsWalk
                        } else {
                            Icons.Rounded.LocationOff
                        },
                        contentDescription = null,
                        tint = if (showLiveLocation) {
                            if (p.dark) p.good else Color(0xFF0E6E58)
                        } else {
                            p.inkSoft
                        },
                        modifier = Modifier.size(16.dp),
                    )
                    Text(
                        text = shown.wayfindingLine,
                        style = Knockit.type.bodyStrong,
                        color = p.inkSoft,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }

                if (!shown.hasLocation && lastSeen != null) {
                    HorizontalDivider(
                        color = p.inkFaint,
                        thickness = 0.75.dp,
                        modifier = Modifier.padding(vertical = 4.dp),
                    )
                    Text(
                        text = "LAST LOCATION",
                        style = Knockit.type.micro,
                        color = p.inkSoft,
                    )
                    Text(
                        text = lastSeen.room,
                        style = Knockit.type.bodyStrong,
                        color = p.ink,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                    val lastSeenClock = lastSeen.updatedAtEpochMs.takeIf { it > 0L }?.let { ms ->
                        runCatching {
                            ClockFormatter.format(Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()))
                        }.getOrNull()
                    }
                    val lastSeenTimeText = buildString {
                        append("Last seen ")
                        append(lastSeen.freshnessLabel(nowMs))
                        if (lastSeenClock != null) {
                            append(" · ")
                            append(lastSeenClock)
                        }
                    }
                    Text(
                        text = "${lastSeen.wayfindingLine} · $lastSeenTimeText",
                        style = Knockit.type.caption,
                        color = p.inkSoft,
                    )
                }

                shown.noteText?.let { note ->
                    HorizontalDivider(
                        color = p.inkFaint,
                        thickness = 0.75.dp,
                        modifier = Modifier.padding(vertical = 4.dp),
                    )
                    Row(
                        verticalAlignment = Alignment.Top,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.Notes,
                            contentDescription = null,
                            tint = p.inkSoft,
                            modifier = Modifier
                                .padding(top = 2.dp)
                                .size(15.dp),
                        )
                        Text(
                            text = note,
                            style = Knockit.type.body,
                            color = p.ink,
                        )
                    }
                }
            }

            Spacer(Modifier.height(14.dp))

            // Confidence progress bar + last updated timestamp + optional device hint.
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .sheetStagger(2)
                    .glassInner(shape = KnockitRadius.InnerShape)
                    .padding(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = "CONFIDENCE",
                        style = Knockit.type.micro,
                        color = p.inkSoft,
                    )
                    Text(
                        text = when {
                            showLiveLocation -> "${shown.confidencePercent}%"
                            shown.isLive -> "Unavailable"
                            else -> "Offline"
                        },
                        style = Knockit.type.monoStrong.copy(fontWeight = FontWeight.SemiBold),
                        color = confColor,
                    )
                }

                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(8.dp)
                        .clip(KnockitRadius.CapsuleShape)
                        .background(p.inkFaint),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(barProgress.value.coerceIn(0f, 1f))
                            .fillMaxHeight()
                            .clip(KnockitRadius.CapsuleShape)
                            .background(confColor),
                    )
                }

                HorizontalDivider(color = p.inkFaint, thickness = 0.75.dp)

                val epochMs = shown.updatedAtEpochMs
                val clockText = if (epochMs > 0L) {
                    remember(epochMs) {
                        Instant.ofEpochMilli(epochMs)
                            .atZone(ZoneId.systemDefault())
                            .toLocalTime()
                            .format(ClockFormatter)
                    }
                } else {
                    null
                }

                DetailMetaRow(
                    icon = Icons.Rounded.Schedule,
                    label = "Updated",
                    value = if (clockText != null) {
                        "${shown.freshnessLabel(nowMs)} · $clockText"
                    } else {
                        shown.freshnessLabel(nowMs)
                    },
                )

                val deviceHint = shown.sourceDevice?.trim()?.takeIf { it.isNotEmpty() }
                if (deviceHint != null) {
                    DetailMetaRow(
                        icon = Icons.Rounded.Sensors,
                        label = "Source",
                        value = deviceHint,
                    )
                }
            }

            Spacer(Modifier.height(20.dp))

            // Primary actions: Pin / Unpin and Share Location.
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .sheetStagger(3),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                GlassButton(
                    text = if (isPinned) "Unpin" else "Pin",
                    onClick = { onTogglePin(shown.facultyId) },
                    style = GlassButtonStyle.SECONDARY,
                    icon = if (isPinned) Icons.Rounded.Star else Icons.Rounded.StarOutline,
                    modifier = Modifier.weight(1f),
                )
                GlassButton(
                    text = "Share",
                    onClick = { shareFacultyLocation(context, shown, nowMs) },
                    style = GlassButtonStyle.PRIMARY,
                    icon = Icons.Rounded.Share,
                    modifier = Modifier.weight(1f),
                )
            }

            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun DetailMetaRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    value: String,
) {
    val p = Knockit.colors
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = p.inkSoft,
                modifier = Modifier.size(15.dp),
            )
            Text(
                text = label,
                style = Knockit.type.caption,
                color = p.inkSoft,
            )
        }
        Text(
            text = value,
            style = Knockit.type.mono.copy(
                fontSize = Knockit.type.caption.fontSize,
            ),
            color = p.ink,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

private fun shareFacultyLocation(
    context: Context,
    faculty: FacultyLocation,
    nowMs: Long,
) {
    val roomPart = faculty.displayRoom
    val statusPart = when {
        faculty.isLive && faculty.hasLocation -> "Live · ${faculty.confidencePercent}% confidence"
        faculty.isLive -> "Live · ${faculty.wayfindingLine}"
        else -> "Offline · updated ${faculty.freshnessLabel(nowMs)}"
    }
    val shareText = buildString {
        append(faculty.facultyName)
        if (faculty.department.isNotBlank()) {
            append(" (${faculty.department})")
        }
        faculty.availabilityLabel?.let { append(" · $it") }
        append("\n")
        append(roomPart)
        if (faculty.hasLocation) {
            append(" — ")
            append(faculty.wayfindingLine)
        }
        faculty.noteText?.let { append("\nNote: $it") }
        append("\n")
        append(statusPart)
        append("\nShared via PinWhere")
    }
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_SUBJECT, "${faculty.facultyName} — $roomPart")
        putExtra(Intent.EXTRA_TEXT, shareText)
    }
    val chooser = Intent.createChooser(intent, "Share location").apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    runCatching { context.startActivity(chooser) }
}
