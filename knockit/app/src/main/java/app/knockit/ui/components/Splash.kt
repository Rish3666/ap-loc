package app.knockit.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import app.knockit.ui.theme.Knockit
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val SPLASH_WORD = "KNOCKIT"

/**
 * Ultra-sleek ~900ms animated **`KNOCKIT`** splash overlay:
 * - Soft frosted glass halo ring pulses behind the wordmark
 * - Wordmark settles from subtle blur/scale/alpha with diagonal specular glint sweep
 * - Seamless crossfade + slight upward scale dissolve into the live home screen
 */
@Composable
fun KnockitSplashOverlay(
    onFinished: () -> Unit,
    onExitStart: () -> Unit = {},
) {
    val p = Knockit.colors
    val reduceMotion = rememberReduceMotion()
    val density = LocalDensity.current

    val wordProgress = remember { Animatable(0f) }
    val haloPulse = remember { Animatable(0f) }
    val glint = remember { Animatable(-0.55f) }
    val exit = remember { Animatable(0f) }

    LaunchedEffect(Unit) {
        if (reduceMotion) {
            wordProgress.snapTo(1f)
            onExitStart()
            withFrameNanos { }
            exit.animateTo(1f, tween(160))
            onFinished()
            return@LaunchedEffect
        }

        coroutineScope {
            launch {
                wordProgress.animateTo(
                    targetValue = 1f,
                    animationSpec = spring(dampingRatio = 0.80f, stiffness = 170f),
                )
            }
            launch {
                haloPulse.animateTo(
                    targetValue = 1f,
                    animationSpec = tween(durationMillis = 680, easing = FastOutSlowInEasing),
                )
            }
            launch {
                delay(180L)
                glint.animateTo(
                    targetValue = 1.55f,
                    animationSpec = tween(durationMillis = 480, easing = CubicBezierEasing(0.45f, 0f, 0.2f, 1f)),
                )
            }
        }
        delay(80L)
        onExitStart()
        withFrameNanos { }
        exit.animateTo(
            targetValue = 1f,
            animationSpec = tween(durationMillis = 320, easing = CubicBezierEasing(0.32f, 0f, 0.2f, 1f)),
        )
        onFinished()
    }

    val exitProgress = exit.value
    val wordV = wordProgress.value
    val haloV = haloPulse.value

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer { alpha = (1f - exitProgress).coerceIn(0f, 1f) }
            .background(p.canvas),
        contentAlignment = Alignment.Center,
    ) {
        // Layered pulsing glass halo ring behind the wordmark
        Canvas(
            modifier = Modifier
                .size(280.dp)
                .graphicsLayer {
                    val ringScale = 0.78f + 0.34f * haloV + 0.12f * exitProgress
                    scaleX = ringScale
                    scaleY = ringScale
                    alpha = (1f - 0.18f * haloV) * (1f - exitProgress)
                },
        ) {
            val glowColor = if (p.dark) p.good.copy(alpha = 0.20f) else p.sky.copy(alpha = 0.42f)
            drawCircle(
                brush = Brush.radialGradient(
                    0f to glowColor,
                    0.58f to glowColor.copy(alpha = glowColor.alpha * 0.28f),
                    1f to Color.Transparent,
                ),
                radius = size.minDimension * 0.56f,
            )
            drawCircle(
                brush = Brush.linearGradient(
                    listOf(
                        p.glassEdgeHi.copy(alpha = if (p.dark) 0.42f else 0.75f),
                        p.glassEdgeLo.copy(alpha = 0.12f),
                    ),
                ),
                radius = size.minDimension * 0.42f,
                style = Stroke(width = 1.25.dp.toPx()),
            )
            drawCircle(
                color = p.glassEdgeHi.copy(alpha = (if (p.dark) 0.16f else 0.35f) * (1f - haloV * 0.5f)),
                radius = size.minDimension * (0.36f + 0.12f * haloV),
                style = Stroke(width = 0.9.dp.toPx()),
            )
        }

        // Crisp KNOCKIT wordmark settling with subtle blur → sharp + diagonal specular glint
        val maxBlurDp = 12.dp
        Row(
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .graphicsLayer {
                    val s = (0.90f + 0.10f * wordV) * (1f + 0.06f * exitProgress)
                    scaleX = s
                    scaleY = s
                    translationY = with(density) { ((1f - wordV) * 14.dp.toPx()) - (exitProgress * 12.dp.toPx()) }
                    alpha = wordV.coerceIn(0f, 1f)
                    compositingStrategy = CompositingStrategy.Offscreen
                }
                .optionalRenderBlur(maxBlurDp * (1f - wordV).coerceAtLeast(0f))
                .drawWithContent {
                    drawContent()
                    val g = glint.value
                    if (g > -0.5f && g < 1.5f) {
                        val w = size.width
                        val h = size.height
                        val cx = w * g
                        val band = w * 0.24f
                        drawRect(
                            brush = Brush.linearGradient(
                                0f to Color.Transparent,
                                0.5f to Color.White.copy(alpha = if (p.dark) 0.78f else 0.92f),
                                1f to Color.Transparent,
                                start = Offset(cx - band, h * 0.1f),
                                end = Offset(cx + band, h * 0.9f),
                            ),
                            blendMode = BlendMode.SrcAtop,
                        )
                    }
                },
        ) {
            Text(
                text = SPLASH_WORD,
                style = Knockit.type.wordmark.copy(
                    fontSize = 46.sp,
                    lineHeight = 48.sp,
                    letterSpacing = 0.06.em,
                ),
                color = p.ink,
                maxLines = 1,
            )
        }
    }
}
