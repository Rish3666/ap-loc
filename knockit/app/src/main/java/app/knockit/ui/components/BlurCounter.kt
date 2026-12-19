package app.knockit.ui.components

import android.graphics.RenderEffect
import android.graphics.Shader
import android.os.Build
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asComposeRenderEffect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import kotlin.math.abs

/**
 * Smooth rolling animated numeric counter inspired by iOS numeric text transitions.
 *
 * Each digit slides vertically and gently unblurs on change via `AnimatedContent`
 * (sliding upward when the count grows, downward when it shrinks), using tabular numerals
 * so sibling layouts never shift horizontally.
 */
@Composable
fun BlurCounter(
    count: Int,
    modifier: Modifier = Modifier,
    style: TextStyle = Knockit.type.hero,
    color: Color = Knockit.colors.ink,
    suffix: String = "",
) {
    val digitStyle = remember(style) {
        style.merge(TextStyle(fontFeatureSettings = "tnum"))
    }
    val previousRef = remember { intArrayOf(count) }
    val growing = count >= previousRef[0]
    LaunchedEffect(count) { previousRef[0] = count }

    val text = count.toString()

    Row(
        modifier = modifier.clearAndSetSemantics { contentDescription = "$text$suffix" },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        text.forEachIndexed { index, ch ->
            // Key from the right so the ones/tens columns animate independently as digits grow.
            val placeKey = text.length - index
            key(placeKey) {
                RollingGlyph(
                    glyph = ch,
                    growing = growing,
                    style = digitStyle,
                    color = color,
                    staggerMs = ((placeKey - 1).coerceAtLeast(0) * 28),
                )
            }
        }
        if (suffix.isNotEmpty()) {
            Text(text = suffix, style = digitStyle, color = color, maxLines = 1)
        }
    }
}

@Composable
private fun RollingGlyph(
    glyph: Char,
    growing: Boolean,
    style: TextStyle,
    color: Color,
    staggerMs: Int,
) {
    val blurAnim = remember { Animatable(0f) }
    LaunchedEffect(glyph) {
        blurAnim.snapTo(1f)
        blurAnim.animateTo(
            targetValue = 0f,
            animationSpec = tween(
                durationMillis = 360,
                delayMillis = staggerMs.coerceAtMost(84),
                easing = FastOutSlowInEasing,
            ),
        )
    }

    AnimatedContent(
        targetState = glyph,
        transitionSpec = {
            val enterDir = if (growing) 1 else -1
            (slideInVertically(tween(340, staggerMs.coerceAtMost(84), FastOutSlowInEasing)) {
                (it * 0.65f * enterDir).toInt()
            } + fadeIn(tween(260, staggerMs.coerceAtMost(84), FastOutSlowInEasing)))
                .togetherWith(
                    slideOutVertically(tween(280, staggerMs.coerceAtMost(84), FastOutSlowInEasing)) {
                        (-it * 0.65f * enterDir).toInt()
                    } + fadeOut(tween(180, easing = FastOutSlowInEasing)),
                )
        },
        modifier = Modifier.graphicsLayer {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val r = (blurAnim.value * 5.dp.toPx()).coerceAtLeast(0f)
                renderEffect = if (r > 0.6f) {
                    RenderEffect.createBlurEffect(r * 0.35f, r, Shader.TileMode.DECAL).asComposeRenderEffect()
                } else {
                    null
                }
            }
        },
        label = "rollingDigit",
    ) { char ->
        Text(text = char.toString(), style = style, color = color, maxLines = 1)
    }
}

/**
 * Smooth vertical slide + transient blur text swap for live room names, status pills, or labels.
 */
@Composable
fun BlurText(
    text: String,
    modifier: Modifier = Modifier,
    style: TextStyle = Knockit.type.bodyStrong,
    color: Color = Knockit.colors.ink,
    maxLines: Int = 1,
) {
    val blurAnim = remember { Animatable(0f) }
    LaunchedEffect(text) {
        if (abs(blurAnim.value) < 0.01f) {
            blurAnim.snapTo(0.85f)
            blurAnim.animateTo(0f, tween(300, easing = FastOutSlowInEasing))
        }
    }

    AnimatedContent(
        targetState = text,
        transitionSpec = {
            (slideInVertically(tween(280, easing = FastOutSlowInEasing)) { it / 3 } +
                fadeIn(tween(240, easing = FastOutSlowInEasing)))
                .togetherWith(
                    slideOutVertically(tween(220, easing = FastOutSlowInEasing)) { -it / 3 } +
                        fadeOut(tween(160, easing = FastOutSlowInEasing)),
                )
        },
        modifier = modifier.graphicsLayer {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val r = (blurAnim.value * 4.dp.toPx()).coerceAtLeast(0f)
                renderEffect = if (r > 0.6f) {
                    RenderEffect.createBlurEffect(r * 0.3f, r, Shader.TileMode.DECAL).asComposeRenderEffect()
                } else {
                    null
                }
            }
        },
        label = "blurText",
    ) { value ->
        Text(text = value, style = style, color = color, maxLines = maxLines)
    }
}
