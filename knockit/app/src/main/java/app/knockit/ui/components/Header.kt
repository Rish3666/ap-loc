package app.knockit.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import kotlinx.coroutines.launch

val KnockitHeaderHeight: Dp = 104.dp

/** Visual semantics for the compact animated status pill under the wordmark. */
enum class HeaderStatusKind {
    LIVE,
    CONNECTING,
    RECONNECTING,
    OFFLINE,
    PREVIEW,
}

/**
 * Tiny inline monochrome mark matching the **PinWhere** adaptive launcher icon:
 * minimalist drop-pin with hollow cutout and subtle outward radar arc.
 */
@Composable
fun PinWhereMark(
    color: Color = Knockit.colors.ink,
    size: Dp = 24.dp,
    modifier: Modifier = Modifier,
) {
    Canvas(modifier = modifier.size(size)) {
        val w = this.size.width
        val h = this.size.height
        val pinPath = Path().apply {
            fillType = PathFillType.EvenOdd
            moveTo(w * 0.44f, h * 0.14f)
            cubicTo(w * 0.24f, h * 0.14f, w * 0.12f, h * 0.28f, w * 0.12f, h * 0.46f)
            cubicTo(w * 0.12f, h * 0.68f, w * 0.38f, h * 0.89f, w * 0.44f, h * 0.93f)
            cubicTo(w * 0.50f, h * 0.89f, w * 0.76f, h * 0.68f, w * 0.76f, h * 0.46f)
            cubicTo(w * 0.76f, h * 0.28f, w * 0.64f, h * 0.14f, w * 0.44f, h * 0.14f)
            close()
            // Hollow center cutout
            val holeR = w * 0.11f
            val holeCx = w * 0.44f
            val holeCy = h * 0.45f
            addOval(
                androidx.compose.ui.geometry.Rect(
                    left = holeCx - holeR,
                    top = holeCy - holeR,
                    right = holeCx + holeR,
                    bottom = holeCy + holeR,
                ),
            )
        }
        drawPath(pinPath, color = color)

        // Subtle outward radar/search arc curving around the top-right.
        val stroke = Stroke(width = w * 0.085f, cap = StrokeCap.Round)
        drawArc(
            color = color,
            startAngle = -68f,
            sweepAngle = 62f,
            useCenter = false,
            topLeft = Offset(w * 0.42f, h * 0.07f),
            size = Size(w * 0.46f, h * 0.46f),
            style = stroke,
        )
    }
}

/**
 * Floating centered heavy **`PinWhere`** wordmark header with matching inline pin mark,
 * quick `220ms` fade + scale entrance on first launch (no blocking splash delay), optional
 * compact animated status pill, and trailing circular glass action button.
 */
@Composable
fun KnockitHeader(
    modifier: Modifier = Modifier,
    title: String = "PinWhere",
    statusText: String? = null,
    statusKind: HeaderStatusKind = HeaderStatusKind.LIVE,
    scrolled: Boolean = false,
    onStatusClick: (() -> Unit)? = null,
    trailingIcon: ImageVector? = null,
    trailingContentDescription: String? = null,
    onTrailingClick: (() -> Unit)? = null,
) {
    val p = Knockit.colors
    val dotColor = when (statusKind) {
        HeaderStatusKind.LIVE -> p.good
        HeaderStatusKind.CONNECTING, HeaderStatusKind.RECONNECTING -> p.warn
        HeaderStatusKind.OFFLINE -> p.bad
        HeaderStatusKind.PREVIEW -> p.inkSoft
    }
    val pulsing = statusKind == HeaderStatusKind.LIVE ||
        statusKind == HeaderStatusKind.CONNECTING ||
        statusKind == HeaderStatusKind.RECONNECTING

    // Fast GPU-only header entrance (220ms fade + 0.96 -> 1.0 scale).
    val reduceMotion = rememberReduceMotion()
    val enterAlpha = remember { Animatable(if (reduceMotion) 1f else 0f) }
    val enterScale = remember { Animatable(if (reduceMotion) 1f else 0.96f) }
    LaunchedEffect(Unit) {
        if (!reduceMotion) {
            val spec = tween<Float>(durationMillis = 220, easing = FastOutSlowInEasing)
            launch { enterAlpha.animateTo(1f, spec) }
            launch { enterScale.animateTo(1f, spec) }
        }
    }

    Box(modifier.fillMaxWidth()) {
        TopProgressiveScrim(
            height = if (statusText != null) 128.dp else 92.dp,
            scrolled = scrolled,
        )

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(horizontal = 12.dp, vertical = 6.dp),
        ) {
            Column(
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(horizontal = 52.dp)
                    .graphicsLayer {
                        alpha = enterAlpha.value
                        scaleX = enterScale.value
                        scaleY = enterScale.value
                    },
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    PinWhereMark(color = p.ink, size = 24.dp)
                    Text(
                        text = title,
                        style = Knockit.type.wordmark,
                        color = p.ink,
                        maxLines = 1,
                    )
                }
                AnimatedVisibility(
                    visible = statusText != null,
                    enter = fadeIn(KnockitMotion.FadeSpec(180)),
                    exit = fadeOut(KnockitMotion.FadeSpec(160)),
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Spacer(Modifier.height(6.dp))
                        StatusPill(
                            label = statusText.orEmpty(),
                            color = dotColor,
                            pulsing = pulsing,
                            onClick = onStatusClick,
                        )
                    }
                }
            }

            if (trailingIcon != null && onTrailingClick != null) {
                GlassIconCircle(
                    icon = trailingIcon,
                    contentDescription = trailingContentDescription ?: "Action",
                    onClick = onTrailingClick,
                    modifier = Modifier.align(Alignment.TopEnd).padding(top = 2.dp),
                )
            }
        }
    }
}
