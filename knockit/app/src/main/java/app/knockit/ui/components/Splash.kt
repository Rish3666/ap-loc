package app.knockit.ui.components

import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.StartOffset
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import app.knockit.ui.theme.Knockit
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val SPLASH_WORD = "PinWhere"
private const val LETTER_GAP_MS = 55L

/**
 * Compact, snappy launch moment modeled on CAMU-Plus:
 * "PinWhere" resolves letter by letter (blur-to-sharp rise), catches a ~20° white specular glint,
 * then scales down (`1f -> 0.62f`) and glides straight up into the top header wordmark slot
 * as the background dissolves cleanly into the live home screen.
 */
@Composable
fun KnockitSplashOverlay(
    onFinished: () -> Unit,
    onExitStart: () -> Unit = {},
) {
    val p = Knockit.colors
    val context = LocalContext.current
    val animationScale = remember {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            )
        }.getOrDefault(1f).coerceIn(0f, 2f)
    }
    val reduceMotion = animationScale == 0f
    val letters = remember { SPLASH_WORD.map { Animatable(0f) } }
    val glint = remember { Animatable(-0.6f) }
    val exit = remember { Animatable(0f) }
    val density = LocalDensity.current
    val maxBlur = with(density) { 14.dp.toPx() }
    val rise = with(density) { 12.dp.toPx() }
    val screenHeight = with(density) { LocalConfiguration.current.screenHeightDp.dp.toPx() }
    val bob = if (reduceMotion) {
        0f
    } else {
        rememberInfiniteTransition(label = "splash-float")
            .animateFloat(
                initialValue = -2.5f,
                targetValue = 2.5f,
                animationSpec = infiniteRepeatable(
                    tween((480 * animationScale.coerceAtLeast(0.5f)).toInt(), easing = LinearEasing),
                    RepeatMode.Reverse,
                    StartOffset(60),
                ),
                label = "splash-float-offset",
            ).value
    }

    LaunchedEffect(Unit) {
        if (reduceMotion) {
            letters.forEach { it.snapTo(1f) }
            onExitStart()
            withFrameNanos { }
            exit.animateTo(1f, tween(150))
            onFinished()
            return@LaunchedEffect
        }

        delay((50 * animationScale).toLong())
        coroutineScope {
            letters.forEachIndexed { i, a ->
                launch {
                    delay((i * LETTER_GAP_MS * animationScale).toLong())
                    a.animateTo(
                        targetValue = 1f,
                        animationSpec = spring(
                            dampingRatio = Spring.DampingRatioNoBouncy,
                            stiffness = 180f,
                        ),
                    )
                }
            }
            launch {
                delay((150 * animationScale).toLong())
                glint.animateTo(
                    targetValue = 1.6f,
                    animationSpec = tween(
                        durationMillis = (420 * animationScale).toInt().coerceAtLeast(120),
                        easing = CubicBezierEasing(0.45f, 0f, 0.2f, 1f),
                    ),
                )
            }
        }
        delay((110 * animationScale).toLong())
        onExitStart()
        withFrameNanos { }
        exit.animateTo(
            targetValue = 1f,
            animationSpec = tween(
                durationMillis = (380 * animationScale).toInt().coerceAtLeast(120),
                easing = CubicBezierEasing(0.3f, 0f, 0.2f, 1f),
            ),
        )
        onFinished()
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer { alpha = (1f - exit.value).coerceIn(0f, 1f) }
            .background(p.canvas),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy((-0.5).dp),
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .graphicsLayer {
                    val s = 1f - 0.38f * exit.value // settles at 0.62f -> matches Header wordmark (58 * 0.62 ≈ 36sp)
                    scaleX = s
                    scaleY = s
                    translationY = -screenHeight * 0.39f * exit.value + bob * density.density * (1f - exit.value)
                    // Offscreen so the specular glint only illuminates the letters, not the backdrop.
                    compositingStrategy = CompositingStrategy.Offscreen
                }
                .drawWithContent {
                    drawContent()
                    val g = glint.value
                    if (g > -0.6f && g < 1.6f) {
                        val w = size.width
                        val h = size.height
                        val cx = w * g
                        val band = w * 0.22f
                        drawRect(
                            brush = Brush.linearGradient(
                                0f to Color.Transparent,
                                0.5f to Color.White.copy(alpha = if (p.dark) 0.78f else 0.92f),
                                1f to Color.Transparent,
                                // Tilted ~20°, like light catching a polished edge.
                                start = Offset(cx - band, h * 0.15f),
                                end = Offset(cx + band, h * 0.85f - band * 0.35f),
                            ),
                            blendMode = BlendMode.SrcAtop,
                        )
                    }
                },
        ) {
            val letterStyle = Knockit.type.wordmark.copy(
                fontSize = 58.sp,
                lineHeight = 62.sp,
                letterSpacing = (-0.025).em,
            )
            SPLASH_WORD.forEachIndexed { i, ch ->
                val a = letters[i]
                Text(
                    text = ch.toString(),
                    style = letterStyle,
                    color = p.ink,
                    modifier = Modifier
                        .graphicsLayer {
                            val v = a.value
                            alpha = v.coerceIn(0f, 1f)
                            translationY = (1f - v) * rise
                        }
                        .blur(
                            radius = with(density) { ((1f - a.value) * maxBlur).coerceAtLeast(0f).toDp() },
                            edgeTreatment = BlurredEdgeTreatment.Unbounded,
                        ),
                )
            }
        }
    }
}
