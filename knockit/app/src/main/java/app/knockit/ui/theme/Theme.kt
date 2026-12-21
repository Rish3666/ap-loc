package app.knockit.ui.theme

import android.provider.Settings
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/**
 * User-selectable appearance mode.
 */
enum class ThemeMode(val label: String) {
    DARK("Dark"),
    LIGHT("Light"),
    SYSTEM("System"),
}

/**
 * Corner radii tokens for KNOCKIT's iOS-native frosted liquid-glass surfaces.
 */
object KnockitRadius {
    val Card: Dp = 28.dp
    val Inner: Dp = 18.dp
    val Sheet: Dp = 32.dp
    val Capsule: Dp = 999.dp

    val CardShape = RoundedCornerShape(Card)
    val InnerShape = RoundedCornerShape(Inner)
    val SheetShape = RoundedCornerShape(topStart = Sheet, topEnd = Sheet)
    val CapsuleShape = RoundedCornerShape(percent = 50)
}

/**
 * Color tokens for KNOCKIT.
 *
 * Dark mode sits on true OLED `#000000` with subtle aurora depth; Light mode floats clear
 * glass over a cool campus-morning radial field (sky, sandstone, sage).
 */
@Immutable
data class KnockitPalette(
    val dark: Boolean,
    val canvas: Color,
    val sheet: Color,
    val ink: Color,
    val inkSoft: Color,
    val inkFaint: Color,
    val glassFill: Color,
    val glassFillLo: Color,
    val glassEdgeHi: Color,
    val glassEdgeLo: Color,
    val glassEdgeTail: Color,
    val chromeTint: Color,
    val chromeSheen: Color,
    val lensTop: Color,
    val lensBottom: Color,
    val good: Color,
    val warn: Color,
    val bad: Color,
    val danger: Color,
    val sky: Color,
    val sand: Color,
    val sage: Color,
    val accent: Color,
    val scrim: Color,
)

val DarkPalette = KnockitPalette(
    dark = true,
    canvas = Color(0xFF000000),
    sheet = Color(0xFF1C1C1E),
    ink = Color(0xFFEAF0F4),
    inkSoft = Color(0xFF97A6B2),
    inkFaint = Color(0x2EEAF0F4),
    glassFill = Color(0x16FFFFFF),
    glassFillLo = Color(0x0EFFFFFF),
    glassEdgeHi = Color(0x38FFFFFF),
    glassEdgeLo = Color(0x0CFFFFFF),
    glassEdgeTail = Color(0x14FFFFFF),
    chromeTint = Color(0x9906080A),
    chromeSheen = Color(0x14FFFFFF),
    lensTop = Color(0x2EFFFFFF),
    lensBottom = Color(0x14FFFFFF),
    good = Color(0xFF4CC9A6),
    warn = Color(0xFFE3A948),
    bad = Color(0xFFF06A52),
    danger = Color(0xFFFF453A),
    sky = Color(0xFF0C2134),
    sand = Color(0xFF1F1910),
    sage = Color(0xFF0B241C),
    accent = Color(0xFF4CC9A6),
    scrim = Color(0x88000000),
)

val LightPalette = KnockitPalette(
    dark = false,
    canvas = Color(0xFFE9EEF1),
    sheet = Color(0xFFF3F6F8),
    ink = Color(0xFF15202B),
    inkSoft = Color(0xFF55636F),
    inkFaint = Color(0x2915202B),
    glassFill = Color(0x99FFFFFF),
    glassFillLo = Color(0x6EFFFFFF),
    glassEdgeHi = Color(0xF2FFFFFF),
    glassEdgeLo = Color(0x40FFFFFF),
    glassEdgeTail = Color(0x52FFFFFF),
    chromeTint = Color(0x8AF4F7F9),
    chromeSheen = Color(0x47FFFFFF),
    lensTop = Color(0xDCFFFFFF),
    lensBottom = Color(0x8EFFFFFF),
    good = Color(0xFF17876E),
    warn = Color(0xFFB0721A),
    bad = Color(0xFFC2412D),
    danger = Color(0xFFFF3B30),
    sky = Color(0xFFA9CBEA),
    sand = Color(0xFFEBD3AE),
    sage = Color(0xFFB5DCC9),
    accent = Color(0xFF17876E),
    scrim = Color(0x66000000),
)

/**
 * Typography scale: tight display tracking, heavy lowercase PinWhere wordmark, crisp body copy,
 * and tabular monospace telemetry for live confidence/timestamps/room codes.
 */
@Immutable
data class KnockitType(
    val wordmark: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Black,
        fontSize = 36.sp,
        lineHeight = 38.sp,
        letterSpacing = (-0.025).em,
    ),
    val hero: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 60.sp,
        lineHeight = 62.sp,
        letterSpacing = (-0.04).em,
        fontFeatureSettings = "tnum",
    ),
    val title: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 30.sp,
        lineHeight = 35.sp,
        letterSpacing = (-0.025).em,
    ),
    val titleMedium: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 17.sp,
        lineHeight = 22.sp,
        letterSpacing = (-0.012).em,
    ),
    val heading: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 20.sp,
        lineHeight = 25.sp,
        letterSpacing = (-0.015).em,
    ),
    val number: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 24.sp,
        lineHeight = 26.sp,
        letterSpacing = (-0.02).em,
        fontFeatureSettings = "tnum",
    ),
    val mono: TextStyle = TextStyle(
        fontFamily = FontFamily.Monospace,
        fontWeight = FontWeight.Medium,
        fontSize = 13.sp,
        lineHeight = 16.sp,
        letterSpacing = (-0.01).em,
        fontFeatureSettings = "tnum",
    ),
    val monoStrong: TextStyle = TextStyle(
        fontFamily = FontFamily.Monospace,
        fontWeight = FontWeight.Bold,
        fontSize = 14.sp,
        lineHeight = 17.sp,
        letterSpacing = (-0.01).em,
        fontFeatureSettings = "tnum",
    ),
    val body: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 15.sp,
        lineHeight = 21.sp,
        letterSpacing = (-0.005).em,
    ),
    val bodyStrong: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp,
        lineHeight = 20.sp,
        letterSpacing = (-0.005).em,
    ),
    val label: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 13.sp,
        lineHeight = 17.sp,
        letterSpacing = 0.01.em,
    ),
    val caption: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 12.sp,
        lineHeight = 16.sp,
        letterSpacing = 0.01.em,
    ),
    val micro: TextStyle = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 11.sp,
        lineHeight = 13.sp,
        letterSpacing = 0.03.em,
    ),
)

val LocalKnockitPalette = staticCompositionLocalOf { DarkPalette }
val LocalKnockitType = staticCompositionLocalOf { KnockitType() }
val LocalHapticsOn = staticCompositionLocalOf { true }

/**
 * Convenience accessor matching CAMU-Plus ergonomics (`Knockit.colors`, `Knockit.type`).
 */
object Knockit {
    val colors: KnockitPalette @Composable get() = LocalKnockitPalette.current
    val type: KnockitType @Composable get() = LocalKnockitType.current
}

/**
 * Theme entry point taking [ThemeMode] (`DARK`, `LIGHT`, `SYSTEM`).
 */
@Composable
fun KnockitTheme(
    mode: ThemeMode = ThemeMode.SYSTEM,
    content: @Composable () -> Unit,
) {
    val systemDark = isSystemInDarkTheme()
    val useDark = when (mode) {
        ThemeMode.DARK -> true
        ThemeMode.LIGHT -> false
        ThemeMode.SYSTEM -> systemDark
    }
    KnockitTheme(dark = useDark, content = content)
}

/**
 * Overload taking an explicit [dark] flag. Colors crossfade smoothly in staggered waves
 * so the canvas turns first, sheets/glass follow, rims next, and text settles last.
 */
@Composable
fun KnockitTheme(
    dark: Boolean,
    content: @Composable () -> Unit,
) {
    val target = if (dark) DarkPalette else LightPalette
    val palette = animatedPalette(target)
    val type = remember { KnockitType() }
    val scheme = if (palette.dark) {
        darkColorScheme(
            primary = palette.accent,
            onPrimary = palette.canvas,
            surface = palette.sheet,
            background = palette.canvas,
            onSurface = palette.ink,
            onBackground = palette.ink,
            error = palette.danger,
        )
    } else {
        lightColorScheme(
            primary = palette.accent,
            onPrimary = Color.White,
            surface = palette.sheet,
            background = palette.canvas,
            onSurface = palette.ink,
            onBackground = palette.ink,
            error = palette.danger,
        )
    }

    MaterialTheme(colorScheme = scheme) {
        CompositionLocalProvider(
            LocalKnockitPalette provides palette,
            LocalKnockitType provides type,
            content = content,
        )
    }
}

@Composable
private fun animatedPalette(target: KnockitPalette): KnockitPalette {
    val context = LocalContext.current
    val reduceMotion = remember {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            ) == 0f
        }.getOrDefault(false)
    }

    @Composable
    fun anim(color: Color, delay: Int, label: String): Color {
        val spec: AnimationSpec<Color> = if (reduceMotion) {
            snap()
        } else {
            tween(durationMillis = 420, delayMillis = delay, easing = FastOutSlowInEasing)
        }
        val value by animateColorAsState(targetValue = color, animationSpec = spec, label = label)
        return value
    }

    return target.copy(
        canvas = anim(target.canvas, 0, "canvas"),
        sky = anim(target.sky, 0, "sky"),
        sand = anim(target.sand, 0, "sand"),
        sage = anim(target.sage, 0, "sage"),
        scrim = anim(target.scrim, 0, "scrim"),
        sheet = anim(target.sheet, 60, "sheet"),
        glassFill = anim(target.glassFill, 60, "glassFill"),
        glassFillLo = anim(target.glassFillLo, 60, "glassFillLo"),
        chromeTint = anim(target.chromeTint, 60, "chromeTint"),
        chromeSheen = anim(target.chromeSheen, 60, "chromeSheen"),
        inkFaint = anim(target.inkFaint, 120, "inkFaint"),
        glassEdgeHi = anim(target.glassEdgeHi, 120, "glassEdgeHi"),
        glassEdgeLo = anim(target.glassEdgeLo, 120, "glassEdgeLo"),
        glassEdgeTail = anim(target.glassEdgeTail, 120, "glassEdgeTail"),
        lensTop = anim(target.lensTop, 120, "lensTop"),
        lensBottom = anim(target.lensBottom, 120, "lensBottom"),
        good = anim(target.good, 180, "good"),
        warn = anim(target.warn, 180, "warn"),
        bad = anim(target.bad, 180, "bad"),
        danger = anim(target.danger, 180, "danger"),
        accent = anim(target.accent, 180, "accent"),
        ink = anim(target.ink, 240, "ink"),
        inkSoft = anim(target.inkSoft, 240, "inkSoft"),
    )
}
