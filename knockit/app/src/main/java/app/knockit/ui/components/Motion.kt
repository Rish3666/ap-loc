package app.knockit.ui.components

import android.content.Context
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.os.Build
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.LocalHapticsOn
import kotlinx.coroutines.delay

/**
 * Reusable physics & timing tokens tuned for iOS-native liquid-glass motion.
 */
object KnockitMotion {
    /** Critically fluid default spring with subtle living give. */
    fun <T> LiquidSpring() = spring<T>(dampingRatio = 0.78f, stiffness = 360f)

    /** Tight, crisp spring for taps, micro-presses, and icon pops. */
    fun <T> SnappySpring() = spring<T>(dampingRatio = Spring.DampingRatioNoBouncy, stiffness = 860f)

    /** Smooth modal bottom sheet presentation spring. */
    fun <T> SheetSpring() = spring<T>(dampingRatio = 0.85f, stiffness = 340f)

    /** Sliding liquid-glass lens pill spring (slight silky overshoot). */
    fun <T> LensSpring() = spring<T>(dampingRatio = 0.76f, stiffness = 420f)

    /** Direct finger-tracking follow spring during drag gestures. */
    fun <T> FollowSpring() = spring<T>(dampingRatio = 0.86f, stiffness = 1450f)

    /** Playful pop spring for favorite star pins and active icons. */
    fun <T> PopSpring() = spring<T>(dampingRatio = 0.54f, stiffness = 520f)

    /** Clean opacity crossfade spec. */
    fun <T> FadeSpec(durationMillis: Int = 260) =
        tween<T>(durationMillis = durationMillis, easing = FastOutSlowInEasing)
}

// ---------- Staggered arrival ----------

/** One per screen visit so scrolled-in cards after the entrance window appear cleanly. */
class StaggerState {
    var settled by mutableStateOf(false)
}

val LocalStagger = compositionLocalOf<StaggerState?> { null }

@Composable
fun StaggerHost(key: Any?, windowMs: Long = 750L, content: @Composable () -> Unit) {
    val state = remember(key) { StaggerState() }
    LaunchedEffect(state) {
        delay(windowMs)
        state.settled = true
    }
    CompositionLocalProvider(LocalStagger provides state, content = content)
}

/**
 * Smooth upward spring + fade + subtle scale arrival staggered by [index].
 */
@Composable
fun Modifier.staggeredReveal(
    index: Int,
    delayStepMs: Long = 45L,
    rise: Dp = 18.dp,
): Modifier {
    val stagger = LocalStagger.current
    val skip = stagger?.settled == true
    val progress = remember { Animatable(if (skip) 1f else 0f) }
    val reduceMotion = rememberReduceMotion()
    LaunchedEffect(Unit) {
        if (reduceMotion || skip) {
            progress.snapTo(1f)
            return@LaunchedEffect
        }
        if (progress.value < 1f) {
            delay(36L + index.coerceIn(0, 12) * delayStepMs)
            progress.animateTo(1f, spring(dampingRatio = 0.82f, stiffness = 210f))
        }
    }
    val risePx = with(LocalDensity.current) { rise.toPx() }
    return graphicsLayer {
        val v = progress.value
        alpha = v.coerceIn(0f, 1f)
        translationY = (1f - v) * risePx
        val s = 0.965f + 0.035f * v
        scaleX = s
        scaleY = s
    }
}

// ---------- Press feedback ----------

/**
 * Spring scale-down tied to a [MutableInteractionSource], with optional subtle haptic tick on press.
 */
@Composable
fun Modifier.pressScale(
    interactionSource: MutableInteractionSource,
    pressedScale: Float = 0.965f,
    hapticOnPress: Boolean = false,
): Modifier {
    val isPressed by interactionSource.collectIsPressedAsState()
    val haptics = rememberKnockitHaptics()
    LaunchedEffect(isPressed) {
        if (isPressed && hapticOnPress) haptics.light()
    }
    val s by animateFloatAsState(
        targetValue = if (isPressed) pressedScale else 1f,
        animationSpec = KnockitMotion.SnappySpring(),
        label = "pressScale",
    )
    return graphicsLayer {
        scaleX = s
        scaleY = s
    }
}

/**
 * Standalone spring press scale that observes pointer down/up without consuming events,
 * so it composes cleanly alongside `clickable { ... }`.
 */
@Composable
fun Modifier.pressScale(
    pressedScale: Float = 0.965f,
    hapticOnPress: Boolean = false,
): Modifier {
    var pressed by remember { mutableStateOf(false) }
    val haptics = rememberKnockitHaptics()
    val s by animateFloatAsState(
        targetValue = if (pressed) pressedScale else 1f,
        animationSpec = KnockitMotion.SnappySpring(),
        label = "pressScaleStandalone",
    )
    return pointerInput(hapticOnPress) {
        awaitPointerEventScope {
            while (true) {
                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                pressed = true
                if (hapticOnPress) haptics.light()
                waitForUpOrCancellation(pass = PointerEventPass.Initial)
                pressed = false
            }
        }
    }.graphicsLayer {
        scaleX = s
        scaleY = s
    }
}

// ---------- Shimmer glow ----------

/**
 * Subtle alive diagonal sheen gliding across loading, connecting, or preview surfaces.
 */
@Composable
fun Modifier.shimmerGlow(
    enabled: Boolean = true,
    tint: Color = Color.White.copy(alpha = 0.18f),
    durationMs: Int = 1850,
): Modifier {
    if (!enabled || rememberReduceMotion()) return this
    val transition = rememberInfiniteTransition(label = "shimmerGlow")
    val shift by transition.animateFloat(
        initialValue = -0.6f,
        targetValue = 1.6f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMs, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "shimmerShift",
    )
    return drawWithContent {
        drawContent()
        val w = size.width
        val h = size.height
        val band = (w * 0.36f).coerceAtLeast(1f)
        val cx = w * shift
        drawRect(
            brush = Brush.linearGradient(
                0f to Color.Transparent,
                0.5f to tint,
                1f to Color.Transparent,
                start = Offset(cx - band, 0f),
                end = Offset(cx + band, h * 0.85f),
            ),
            blendMode = BlendMode.SrcAtop,
        )
    }
}

// ---------- Reduced motion helper ----------

@Composable
internal fun rememberReduceMotion(): Boolean {
    val context = LocalContext.current
    return remember(context) {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            ) == 0f
        }.getOrDefault(false)
    }
}

// ---------- Haptics ----------

class KnockitHaptics(
    private val enabled: Boolean,
    private val feedback: HapticFeedback,
    private val vibrator: Vibrator?,
) {
    private fun vibrate(effect: VibrationEffect): Boolean = runCatching {
        val device = vibrator?.takeIf { it.hasVibrator() } ?: return@runCatching false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            device.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH),
            )
        } else {
            device.vibrate(effect)
        }
        true
    }.getOrDefault(false)

    private fun pulse(durationMs: Long, amplitude: Int) {
        if (!enabled) return
        val played = vibrate(
            VibrationEffect.createOneShot(durationMs, amplitude.coerceIn(1, 255)),
        )
        if (!played) {
            runCatching { feedback.performHapticFeedback(HapticFeedbackType.TextHandleMove) }
        }
    }

    /** Ultra-light tactile kiss for press-down feedback. */
    fun light() = pulse(12L, 95)

    /** Crisp mechanical tick for tab/filter/button taps. */
    fun tick() = pulse(18L, 155)

    /** Distinct toggle feel: firmer when switching on. */
    fun toggle(on: Boolean) = pulse(if (on) 26L else 18L, if (on) 205 else 150)

    /** Double-pulse confirmation for pinning, update ready, etc. */
    fun confirm() {
        if (!enabled) return
        val played = vibrate(
            VibrationEffect.createWaveform(
                longArrayOf(0, 20, 32, 30),
                intArrayOf(0, 165, 0, 220),
                -1,
            )
        )
        if (!played) {
            runCatching { feedback.performHapticFeedback(HapticFeedbackType.LongPress) }
        }
    }

    /** Low firm pulse on error or unavailable action. */
    fun reject() = pulse(42L, 210)
}

@Composable
fun rememberKnockitHaptics(): KnockitHaptics {
    val feedback = LocalHapticFeedback.current
    val enabled = LocalHapticsOn.current
    val context = LocalContext.current
    val vibrator = remember(context) {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        }.getOrNull()
    }
    val systemEnabled = remember(context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // API 33+ applies system haptic preferences automatically to USAGE_TOUCH.
            true
        } else {
            runCatching {
                @Suppress("DEPRECATION")
                Settings.System.getInt(
                    context.contentResolver,
                    Settings.System.HAPTIC_FEEDBACK_ENABLED,
                    1,
                ) != 0
            }.getOrDefault(true)
        }
    }
    return remember(feedback, enabled, vibrator, systemEnabled) {
        KnockitHaptics(enabled && systemEnabled, feedback, vibrator)
    }
}
