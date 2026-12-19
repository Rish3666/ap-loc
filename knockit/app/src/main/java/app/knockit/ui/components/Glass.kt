package app.knockit.ui.components

import android.graphics.RenderEffect
import android.graphics.Shader
import android.os.Build
import androidx.compose.animation.core.EaseIn
import androidx.compose.animation.core.EaseOut
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.asComposeRenderEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitPalette
import app.knockit.ui.theme.KnockitRadius
import dev.chrisbanes.haze.HazeProgressive
import dev.chrisbanes.haze.HazeState
import dev.chrisbanes.haze.HazeStyle
import dev.chrisbanes.haze.HazeTint
import dev.chrisbanes.haze.hazeEffect
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * Shared Haze backdrop state provided by `KnockitRoot`.
 * Floating chrome (`KnockitHeader`, `KnockitNavBar`, `TopProgressiveScrim`) live-blur content
 * scrolling beneath them when this is non-null, with crisp frosted gradient fallback otherwise.
 */
val LocalKnockitHaze = staticCompositionLocalOf<HazeState?> { null }

/** Diagonal bright top-left specular rim brush fading cleanly away to bottom-right. */
fun glassRimBrush(p: KnockitPalette): Brush = Brush.linearGradient(
    0f to p.glassEdgeHi,
    0.42f to p.glassEdgeLo,
    0.78f to p.glassEdgeLo.copy(alpha = p.glassEdgeLo.alpha * 0.5f),
    1f to p.glassEdgeTail,
    start = Offset.Zero,
    end = Offset.Infinite,
)

/** Subtle inner top-left highlight sheen catching overhead light. */
fun glassSheenBrush(p: KnockitPalette): Brush = Brush.linearGradient(
    0f to Color.White.copy(alpha = if (p.dark) 0.08f else 0.32f),
    0.45f to Color.Transparent,
    start = Offset.Zero,
    end = Offset(420f, 320f),
)

/**
 * Optional API 31+ GPU RenderEffect blur (safe no-op on API 26–30).
 * Only apply to decorative/background layers or transient animations — never permanently on body text.
 */
@Composable
fun Modifier.optionalRenderBlur(radius: Dp): Modifier {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || radius <= 0.dp) return this
    return graphicsLayer {
        val px = radius.toPx()
        renderEffect = if (px > 0.5f) {
            RenderEffect.createBlurEffect(px, px, Shader.TileMode.DECAL).asComposeRenderEffect()
        } else {
            null
        }
    }
}

/**
 * Ambient breathing backdrop field:
 * - **Light**: cool campus-morning sky, sandstone, and sage radial blooms drifting slowly over `#E9EEF1`.
 * - **Dark**: true OLED `#000000` canvas tinted by ultra-subtle breathing emerald/slate/amber aurora blooms.
 */
@Composable
fun GlassBackground(
    modifier: Modifier = Modifier,
    content: @Composable BoxScope.() -> Unit = {},
) {
    val p = Knockit.colors
    val reduceMotion = rememberReduceMotion()
    val phase = if (reduceMotion) {
        0f
    } else {
        val infinite = rememberInfiniteTransition(label = "ambientField")
        val value by infinite.animateFloat(
            initialValue = 0f,
            targetValue = (2.0 * PI).toFloat(),
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 22_000, easing = LinearEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "ambientPhase",
        )
        value
    }

    Box(modifier.fillMaxSize().background(p.canvas)) {
        Canvas(Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            val dx1 = sin(phase) * w * 0.08f
            val dy1 = cos(phase) * h * 0.04f
            val dx2 = cos(phase * 0.8f + 1.1f) * w * 0.09f
            val dy2 = sin(phase * 0.8f + 0.5f) * h * 0.05f
            val dx3 = sin(phase * 0.6f + 2.4f) * w * 0.07f
            val dy3 = cos(phase * 0.6f + 2.1f) * h * 0.04f

            if (p.dark) {
                // Subtle OLED aurora blooms — deep enough that most pixels stay near true black.
                ellipticalRadial(
                    color = p.sage.copy(alpha = 0.72f),
                    cx = w * 0.22f + dx1,
                    cy = h * 0.08f + dy1,
                    rx = w * 0.82f,
                    ry = h * 0.38f,
                )
                ellipticalRadial(
                    color = p.sky.copy(alpha = 0.62f),
                    cx = w * 0.84f + dx2,
                    cy = h * 0.26f + dy2,
                    rx = w * 0.75f,
                    ry = h * 0.36f,
                )
                ellipticalRadial(
                    color = p.sand.copy(alpha = 0.42f),
                    cx = w * 0.52f + dx3,
                    cy = h * 0.92f + dy3,
                    rx = w * 0.9f,
                    ry = h * 0.34f,
                )
            } else {
                // Cool morning glass field: sky, sandstone, sage with zenith white lift.
                drawRect(
                    Brush.radialGradient(
                        listOf(Color.White.copy(alpha = 0.62f), Color.Transparent),
                        center = Offset(w * 0.5f, -h * 0.06f),
                        radius = w * 1.15f,
                    ),
                )
                ellipticalRadial(
                    color = p.sky.copy(alpha = 0.62f),
                    cx = w * 0.16f + dx1,
                    cy = h * 0.10f + dy1,
                    rx = w * 0.86f,
                    ry = h * 0.42f,
                )
                ellipticalRadial(
                    color = p.sand.copy(alpha = 0.54f),
                    cx = w * 0.88f + dx2,
                    cy = h * 0.30f + dy2,
                    rx = w * 0.78f,
                    ry = h * 0.40f,
                )
                ellipticalRadial(
                    color = p.sage.copy(alpha = 0.52f),
                    cx = w * 0.38f + dx3,
                    cy = h * 0.88f + dy3,
                    rx = w * 0.92f,
                    ry = h * 0.38f,
                )
                drawRect(
                    Brush.verticalGradient(
                        0.76f to Color.Transparent,
                        1f to p.ink.copy(alpha = 0.03f),
                    ),
                )
            }
        }
        content()
    }
}

private fun DrawScope.ellipticalRadial(
    color: Color,
    cx: Float,
    cy: Float,
    rx: Float,
    ry: Float,
) {
    val safeRy = ry.coerceAtLeast(1f)
    val sx = rx / safeRy
    scale(scaleX = sx, scaleY = 1f, pivot = Offset(cx, cy)) {
        drawRect(
            brush = Brush.radialGradient(
                0f to color,
                0.55f to color.copy(alpha = color.alpha * 0.42f),
                1f to color.copy(alpha = 0f),
                center = Offset(cx, cy),
                radius = safeRy,
            ),
            topLeft = Offset(cx - size.width / sx, -size.height * 0.25f),
            size = Size(size.width / sx * 2f, size.height * 1.5f),
        )
    }
}

/**
 * Primary frosted liquid-glass content card surface (`28.dp` radius default).
 * Layered vertical fill + inner highlight sheen + diagonal bright top-left specular rim.
 * Zero muddy Material drop shadows.
 */
@Composable
fun Modifier.glassCard(
    shape: Shape = KnockitRadius.CardShape,
    fill: Color? = null,
    elevated: Boolean = false,
): Modifier {
    val p = Knockit.colors
    val topFill = fill ?: if (elevated) {
        if (p.dark) Color(0x22FFFFFF) else Color(0xB8FFFFFF)
    } else {
        p.glassFill
    }
    val bottomFill = if (fill != null) {
        fill.copy(alpha = (fill.alpha * 0.72f).coerceIn(0f, 1f))
    } else if (elevated) {
        if (p.dark) Color(0x14FFFFFF) else Color(0x8AFFFFFF)
    } else {
        p.glassFillLo
    }

    return clip(shape)
        .background(Brush.verticalGradient(listOf(topFill, bottomFill)))
        .drawWithContent {
            drawContent()
            drawRect(glassSheenBrush(p))
        }
        .border(1.dp, glassRimBrush(p), shape)
}

/**
 * Compact nested glass surface (`18.dp` radius default) for room badges, chips, and inner controls.
 */
@Composable
fun Modifier.glassInner(
    shape: Shape = KnockitRadius.InnerShape,
    fill: Color? = null,
): Modifier {
    val p = Knockit.colors
    val base = fill ?: if (p.dark) Color(0x1AFFFFFF) else Color(0x7AFFFFFF)
    val lo = base.copy(alpha = (base.alpha * 0.78f).coerceIn(0f, 1f))
    return clip(shape)
        .background(Brush.verticalGradient(listOf(base, lo)))
        .border(0.85.dp, glassRimBrush(p), shape)
}

/**
 * Floating chrome frosted liquid-glass modifier (nav bar, floating action buttons, status pill).
 * Live-blurs content passing underneath via Haze when [LocalKnockitHaze] is provided.
 */
@Composable
fun Modifier.glassChrome(
    shape: Shape = KnockitRadius.CapsuleShape,
    blurRadius: Dp = 26.dp,
    lightFillScale: Float = 1f,
): Modifier {
    val p = Knockit.colors
    val haze = LocalKnockitHaze.current
    val scale = if (p.dark) 1f else lightFillScale
    val baseModifier = if (haze != null) {
        clip(shape).hazeEffect(
            state = haze,
            style = HazeStyle(
                backgroundColor = p.canvas,
                tints = listOf(HazeTint(p.chromeTint.copy(alpha = p.chromeTint.alpha * scale))),
                blurRadius = blurRadius,
                noiseFactor = if (p.dark) 0.03f else 0.025f,
                fallbackTint = HazeTint(p.chromeTint.copy(alpha = (if (p.dark) 0.84f else 0.88f) * scale.coerceAtLeast(0.75f))),
            ),
        )
    } else {
        clip(shape).background(
            Brush.verticalGradient(
                listOf(
                    p.chromeTint.copy(alpha = (if (p.dark) 0.82f else 0.84f) * scale.coerceAtLeast(0.75f)),
                    p.chromeTint.copy(alpha = (if (p.dark) 0.72f else 0.72f) * scale.coerceAtLeast(0.7f)),
                ),
            ),
        )
    }

    return baseModifier
        .background(
            Brush.verticalGradient(
                listOf(p.chromeSheen.copy(alpha = p.chromeSheen.alpha * scale), Color.Transparent),
            ),
        )
        .border(1.dp, glassRimBrush(p), shape)
}

/**
 * Convenience capsule frosted glass modifier (`999.dp` pill).
 */
@Composable
fun Modifier.glassCapsule(fill: Color? = null): Modifier =
    glassInner(shape = KnockitRadius.CapsuleShape, fill = fill)

/**
 * Ready-to-use frosted glass card container.
 */
@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    shape: Shape = KnockitRadius.CardShape,
    elevated: Boolean = false,
    contentPadding: PaddingValues = PaddingValues(20.dp),
    content: @Composable BoxScope.() -> Unit,
) {
    Box(
        modifier = modifier
            .glassCard(shape = shape, elevated = elevated)
            .padding(contentPadding),
        content = content,
    )
}

/**
 * Progressive blur + frosted gradient fade behind the floating top wordmark header.
 */
@Composable
fun TopProgressiveScrim(
    modifier: Modifier = Modifier,
    height: Dp = 124.dp,
    scrolled: Boolean = false,
) {
    val p = Knockit.colors
    val haze = LocalKnockitHaze.current
    val topInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val tintAlpha = if (scrolled) {
        if (p.dark) 0.68f else 0.72f
    } else {
        if (p.dark) 0.34f else 0.42f
    }

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(topInset + height)
            .then(
                if (haze != null) {
                    Modifier.hazeEffect(
                        state = haze,
                        style = HazeStyle(
                            backgroundColor = p.canvas,
                            tints = listOf(HazeTint(p.canvas.copy(alpha = tintAlpha))),
                            blurRadius = if (scrolled) 22.dp else 14.dp,
                            noiseFactor = 0f,
                        ),
                    ) {
                        progressive = HazeProgressive.verticalGradient(
                            easing = EaseOut,
                            startIntensity = 1f,
                            endIntensity = 0f,
                        )
                        fallbackTint = HazeTint(p.canvas.copy(alpha = 0.78f))
                    }
                } else {
                    Modifier
                },
            )
            .background(
                Brush.verticalGradient(
                    0f to p.canvas.copy(alpha = if (scrolled) 0.88f else 0.56f),
                    0.58f to p.canvas.copy(alpha = if (scrolled) 0.45f else 0.16f),
                    1f to Color.Transparent,
                ),
            ),
    )
}

/**
 * Progressive blur + frosted gradient fade rising beneath the floating bottom nav capsule.
 */
@Composable
fun BottomProgressiveScrim(
    modifier: Modifier = Modifier,
    height: Dp = 110.dp,
) {
    val p = Knockit.colors
    val haze = LocalKnockitHaze.current
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(bottomInset + height)
            .then(
                if (haze != null) {
                    Modifier.hazeEffect(
                        state = haze,
                        style = HazeStyle(
                            backgroundColor = p.canvas,
                            tints = listOf(HazeTint(p.canvas.copy(alpha = 0.32f))),
                            blurRadius = 22.dp,
                            noiseFactor = 0f,
                        ),
                    ) {
                        progressive = HazeProgressive.verticalGradient(
                            easing = EaseIn,
                            startIntensity = 0f,
                            endIntensity = 1f,
                        )
                        fallbackTint = HazeTint(p.canvas.copy(alpha = 0.72f))
                    }
                } else {
                    Modifier
                },
            )
            .background(
                Brush.verticalGradient(
                    0f to Color.Transparent,
                    0.62f to p.canvas.copy(alpha = 0.38f),
                    1f to p.canvas.copy(alpha = 0.82f),
                ),
            ),
    )
}
