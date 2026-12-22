package app.knockit.ui.components

import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import kotlinx.coroutines.launch

private val SmoothSettle = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
private val SmoothExit = CubicBezierEasing(0.4f, 0f, 0.2f, 1f)

/**
 * Quick, clean cold-start launch reveal for **PinWhere** (`~620 ms`, GPU-only `graphicsLayer`):
 * - `0–300 ms`: Pin mark settles (`scale 0.90 -> 1.0`, `alpha 0 -> 1`) while one crisp thin
 *   white radar ring expands outward (`scale 0.85 -> 1.70`, `alpha 0.55 -> 0`).
 * - `120–340 ms`: Crisp white `PinWhere` wordmark glides up (`8.dp -> 0.dp`) and fades in.
 * - `420–620 ms`: Overlay fades out (`alpha 1 -> 0`) with subtle forward scale (`1.0 -> 1.04`),
 *   then calls [onFinished] so the overlay is removed from composition cleanly.
 */
@Composable
fun KnockitSplashOverlay(
    onFinished: () -> Unit,
    onExitStart: () -> Unit = {},
) {
    val context = LocalContext.current
    val density = LocalDensity.current
    val wordRisePx = with(density) { 8.dp.toPx() }
    val reduceMotion = remember {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            )
        }.getOrDefault(1f) == 0f
    }

    val pinProgress = remember { Animatable(if (reduceMotion) 1f else 0f) }
    val wordProgress = remember { Animatable(if (reduceMotion) 1f else 0f) }
    val exitProgress = remember { Animatable(0f) }

    LaunchedEffect(Unit) {
        if (reduceMotion) {
            onExitStart()
            exitProgress.animateTo(1f, tween(durationMillis = 160))
            onFinished()
            return@LaunchedEffect
        }

        val pinJob = launch {
            pinProgress.animateTo(1f, tween(durationMillis = 300, easing = SmoothSettle))
        }
        val wordJob = launch {
            wordProgress.animateTo(
                1f,
                tween(durationMillis = 220, delayMillis = 120, easing = SmoothSettle),
            )
        }
        pinJob.join()
        wordJob.join()
        onExitStart()
        exitProgress.animateTo(1f, tween(durationMillis = 200, easing = SmoothExit))
        onFinished()
    }

    val pinT = pinProgress.value
    val wordT = wordProgress.value
    val exitT = exitProgress.value

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer {
                alpha = (1f - exitT).coerceIn(0f, 1f)
                val s = 1f + 0.04f * exitT
                scaleX = s
                scaleY = s
            }
            .background(Color.Black),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier.size(112.dp),
                contentAlignment = Alignment.Center,
            ) {
                // One crisp thin white radar ring expanding outward from behind the pin.
                Canvas(
                    modifier = Modifier
                        .size(56.dp)
                        .graphicsLayer {
                            val ringScale = 0.85f + 0.85f * pinT
                            scaleX = ringScale
                            scaleY = ringScale
                            alpha = (0.55f * (1f - pinT)).coerceIn(0f, 1f)
                        },
                ) {
                    drawCircle(
                        color = Color.White,
                        style = Stroke(width = 1.5.dp.toPx()),
                    )
                }

                PinWhereMark(
                    color = Color.White,
                    size = 64.dp,
                    modifier = Modifier.graphicsLayer {
                        val pinScale = 0.90f + 0.10f * pinT
                        scaleX = pinScale
                        scaleY = pinScale
                        alpha = pinT.coerceIn(0f, 1f)
                    },
                )
            }

            Spacer(Modifier.height(14.dp))

            Text(
                text = "PinWhere",
                style = Knockit.type.wordmark.copy(textDecoration = TextDecoration.None),
                color = Color.White,
                modifier = Modifier.graphicsLayer {
                    translationY = wordRisePx * (1f - wordT)
                    alpha = wordT.coerceIn(0f, 1f)
                },
            )
        }
    }
}
