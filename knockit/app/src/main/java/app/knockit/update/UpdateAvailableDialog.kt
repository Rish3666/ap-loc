package app.knockit.update

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import app.knockit.ui.components.GlassButton
import app.knockit.ui.components.GlassButtonStyle
import app.knockit.ui.components.KnockitMotion
import app.knockit.ui.components.KnockitSheet
import app.knockit.ui.components.StatusPill
import app.knockit.ui.components.glassInner
import app.knockit.ui.components.rememberKnockitHaptics
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius
import java.io.File
import java.util.Locale

/**
 * Sleek frosted liquid-glass update sheet matching CAMU-Plus's download/verify/install UX
 * with PinWhere branding, tabular monospace progress readouts, and GitHub redirect fallback.
 */
@Composable
fun UpdateAvailableDialog(
    visible: Boolean,
    update: AppUpdate,
    progress: InstallProgress,
    onUpdateNow: () -> Unit,
    onInstallNow: (File) -> Unit,
    onAllowInstalls: () -> Unit,
    onOpenOnGitHub: () -> Unit,
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()

    LaunchedEffect(progress) {
        when (progress) {
            is InstallProgress.ReadyToInstall -> haptics.confirm()
            is InstallProgress.Failed -> haptics.reject()
            else -> Unit
        }
    }

    KnockitSheet(
        visible = visible,
        onDismiss = onDismiss,
        modifier = modifier,
        maxHeightFraction = 0.88f,
        dismissible = progress !is InstallProgress.Verifying,
    ) {
        // Branded frosted download emblem
        Row(
            modifier = Modifier
                .sheetStagger(0)
                .fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            UpdateEmblem()
            Column(modifier = Modifier.weight(1f)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        text = "Update available",
                        style = Knockit.type.label,
                        color = p.inkSoft,
                    )
                    if (update.isPrerelease) {
                        StatusPill(
                            label = "Pre-release",
                            color = p.warn,
                            pulsing = false,
                        )
                    }
                }
                Spacer(Modifier.height(2.dp))
                Text(
                    text = "PinWhere v${update.version}",
                    style = Knockit.type.title,
                    color = p.ink,
                )
                update.apkSizeBytes?.let { bytes ->
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = "${formatMegabytes(bytes)} · ${update.tagName}",
                        style = Knockit.type.mono,
                        color = p.inkSoft,
                    )
                }
            }
        }

        Spacer(Modifier.height(18.dp))

        // Scrollable release notes card
        Box(
            modifier = Modifier
                .sheetStagger(1)
                .fillMaxWidth()
                .glassInner()
                .heightIn(min = 56.dp, max = 180.dp)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 14.dp),
        ) {
            Text(
                text = update.releaseNotes,
                style = Knockit.type.body,
                color = p.inkSoft,
            )
        }

        Spacer(Modifier.height(20.dp))

        // Dynamic progress & action area
        Column(
            modifier = Modifier
                .sheetStagger(2)
                .fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            when (progress) {
                is InstallProgress.Downloading -> {
                    UpdateProgressBar(
                        fraction = progress.fraction,
                        accent = p.good,
                        indeterminate = progress.fraction == null,
                    )
                    val readout = formatDownloadReadout(progress.bytesDownloaded, progress.totalBytes, progress.fraction)
                    Text(
                        text = readout,
                        style = Knockit.type.monoStrong,
                        color = p.inkSoft,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Spacer(Modifier.height(4.dp))
                    GlassButton(
                        text = "Later",
                        onClick = onDismiss,
                        style = GlassButtonStyle.SECONDARY,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                InstallProgress.Verifying -> {
                    UpdateProgressBar(
                        fraction = null,
                        accent = p.good,
                        indeterminate = true,
                    )
                    Text(
                        text = "Verifying SHA-256 checksum…",
                        style = Knockit.type.mono,
                        color = p.inkSoft,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                is InstallProgress.NeedsInstallPermission -> {
                    Text(
                        text = "Allow PinWhere to install updates from this source to continue.",
                        style = Knockit.type.caption,
                        color = p.warn,
                        textAlign = TextAlign.Center,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 4.dp, vertical = 2.dp),
                    )
                    GlassButton(
                        text = "Allow installs",
                        icon = Icons.Rounded.Security,
                        onClick = onAllowInstalls,
                        style = GlassButtonStyle.PRIMARY,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    SecondaryActionRow(
                        onOpenOnGitHub = onOpenOnGitHub,
                        onDismiss = onDismiss,
                    )
                }

                is InstallProgress.ReadyToInstall -> {
                    Text(
                        text = "Verified and ready to install.",
                        style = Knockit.type.caption,
                        color = p.good,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    GlassButton(
                        text = "Install now",
                        icon = Icons.Rounded.InstallMobile,
                        onClick = { onInstallNow(progress.file) },
                        style = GlassButtonStyle.PRIMARY,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    SecondaryActionRow(
                        onOpenOnGitHub = onOpenOnGitHub,
                        onDismiss = onDismiss,
                    )
                }

                is InstallProgress.Failed -> {
                    Text(
                        text = progress.message,
                        style = Knockit.type.caption,
                        color = p.bad,
                        textAlign = TextAlign.Center,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 4.dp),
                    )
                    if (update.hasDirectApk) {
                        GlassButton(
                            text = "Update now",
                            icon = Icons.Rounded.Refresh,
                            onClick = onUpdateNow,
                            style = GlassButtonStyle.PRIMARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        SecondaryActionRow(
                            onOpenOnGitHub = onOpenOnGitHub,
                            onDismiss = onDismiss,
                        )
                    } else {
                        GlassButton(
                            text = "Open on GitHub",
                            icon = Icons.AutoMirrored.Rounded.OpenInNew,
                            onClick = onOpenOnGitHub,
                            style = GlassButtonStyle.PRIMARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        GlassButton(
                            text = "Later",
                            onClick = onDismiss,
                            style = GlassButtonStyle.SECONDARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }

                InstallProgress.Idle -> {
                    if (update.hasDirectApk) {
                        GlassButton(
                            text = "Update now",
                            icon = Icons.Rounded.Download,
                            onClick = onUpdateNow,
                            style = GlassButtonStyle.PRIMARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        SecondaryActionRow(
                            onOpenOnGitHub = onOpenOnGitHub,
                            onDismiss = onDismiss,
                        )
                    } else {
                        GlassButton(
                            text = "Open on GitHub",
                            icon = Icons.AutoMirrored.Rounded.OpenInNew,
                            onClick = onOpenOnGitHub,
                            style = GlassButtonStyle.PRIMARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                        GlassButton(
                            text = "Later",
                            onClick = onDismiss,
                            style = GlassButtonStyle.SECONDARY,
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun SecondaryActionRow(
    onOpenOnGitHub: () -> Unit,
    onDismiss: () -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        GlassButton(
            text = "Open on GitHub",
            icon = Icons.AutoMirrored.Rounded.OpenInNew,
            onClick = onOpenOnGitHub,
            style = GlassButtonStyle.SECONDARY,
            modifier = Modifier.fillMaxWidth(),
        )
        GlassButton(
            text = "Later",
            onClick = onDismiss,
            style = GlassButtonStyle.SECONDARY,
            modifier = Modifier.fillMaxWidth(),
        )
    }
}

@Composable
private fun UpdateEmblem() {
    Box(
        modifier = Modifier
            .size(64.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(
                Brush.linearGradient(
                    colors = listOf(Color(0xFF5475E8), Color(0xFF4CC9A6)),
                ),
            )
            .semantics { contentDescription = "PinWhere update" },
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.size(30.dp)) {
            val stroke = size.minDimension * 0.095f
            val cx = size.width / 2f
            drawLine(Color.White, Offset(cx, size.height * 0.10f), Offset(cx, size.height * 0.58f), stroke, cap = StrokeCap.Round)
            drawLine(Color.White, Offset(cx, size.height * 0.58f), Offset(size.width * 0.28f, size.height * 0.40f), stroke, cap = StrokeCap.Round)
            drawLine(Color.White, Offset(cx, size.height * 0.58f), Offset(size.width * 0.72f, size.height * 0.40f), stroke, cap = StrokeCap.Round)
            drawLine(Color.White, Offset(size.width * 0.20f, size.height * 0.84f), Offset(size.width * 0.80f, size.height * 0.84f), stroke, cap = StrokeCap.Round)
            drawLine(Color.White, Offset(size.width * 0.20f, size.height * 0.84f), Offset(size.width * 0.20f, size.height * 0.68f), stroke, cap = StrokeCap.Round)
            drawLine(Color.White, Offset(size.width * 0.80f, size.height * 0.84f), Offset(size.width * 0.80f, size.height * 0.68f), stroke, cap = StrokeCap.Round)
        }
    }
}

@Composable
private fun UpdateProgressBar(
    fraction: Float?,
    accent: Color,
    indeterminate: Boolean,
) {
    val p = Knockit.colors
    val animatedFraction by animateFloatAsState(
        targetValue = (fraction ?: 0f).coerceIn(0f, 1f),
        animationSpec = KnockitMotion.LiquidSpring(),
        label = "updateProgressFraction",
    )

    val sweepOffset = if (indeterminate) {
        val transition = rememberInfiniteTransition(label = "updateIndeterminate")
        val value by transition.animateFloat(
            initialValue = -0.35f,
            targetValue = 1.0f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1200, easing = LinearEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "updateIndeterminateOffset",
        )
        value
    } else {
        0f
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(8.dp)
            .clip(KnockitRadius.CapsuleShape)
            .background(p.inkFaint),
    ) {
        if (indeterminate) {
            Box(
                modifier = Modifier
                    .fillMaxWidth(0.35f)
                    .fillMaxHeight()
                    .graphicsLayer {
                        translationX = sweepOffset * (size.width / 0.35f)
                    }
                    .clip(KnockitRadius.CapsuleShape)
                    .background(
                        Brush.horizontalGradient(
                            colors = listOf(accent.copy(alpha = 0.25f), accent, accent.copy(alpha = 0.25f)),
                        ),
                    ),
            )
        } else {
            Box(
                modifier = Modifier
                    .fillMaxWidth(animatedFraction.coerceAtLeast(0.02f))
                    .fillMaxHeight()
                    .clip(KnockitRadius.CapsuleShape)
                    .background(accent),
            )
        }
    }
}

internal fun formatDownloadReadout(
    bytesDownloaded: Long,
    totalBytes: Long?,
    fraction: Float?,
): String {
    val downloadedMb = formatMegabytes(bytesDownloaded)
    return if (totalBytes != null && totalBytes > 0L) {
        val totalMb = formatMegabytes(totalBytes)
        val pct = ((fraction ?: (bytesDownloaded.toFloat() / totalBytes.toFloat())) * 100f)
            .toInt()
            .coerceIn(0, 100)
        "$downloadedMb / $totalMb · $pct%"
    } else {
        "$downloadedMb downloaded"
    }
}

internal fun formatMegabytes(bytes: Long): String {
    val mb = bytes.coerceAtLeast(0L) / (1024.0 * 1024.0)
    return String.format(Locale.US, "%.1f MB", mb)
}
