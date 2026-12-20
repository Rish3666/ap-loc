import 'package:material_ui/material_ui.dart';

/// Persisted appearance modes for **KNOCK**.
enum AppThemeMode {
  oledDark,
  morning,
  system,
}

extension AppThemeModeCopy on AppThemeMode {
  String get label => switch (this) {
    AppThemeMode.oledDark => 'OLED Dark',
    AppThemeMode.morning => 'Morning',
    AppThemeMode.system => 'System',
  };

  String get description => switch (this) {
    AppThemeMode.oledDark => 'True OLED black canvas with subtle aurora glass.',
    AppThemeMode.morning => 'Soft sky, sand and sage glass.',
    AppThemeMode.system => 'Matches your Android system light or dark setting.',
  };

  AppThemeMode get next => switch (this) {
    AppThemeMode.oledDark => AppThemeMode.morning,
    AppThemeMode.morning => AppThemeMode.system,
    AppThemeMode.system => AppThemeMode.oledDark,
  };
}

/// Allowed accent colors — restricted strictly to Availability chips, the
/// live/sharing green dot, and the ON switch track.
abstract final class KnockAccents {
  static const Color freeGreen = Color(0xFF34C759);
  static const Color switchGreen = Color(0xFF34D399);
  static const Color busyOrange = Color(0xFFFF9F0A);
  static const Color offDutyRed = Color(0xFFFF453A);
}

/// Base monochrome & theme constants.
abstract final class BwColors {
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color gray111 = Color(0xFF111111);
  static const Color gray1A = Color(0xFF1A1A1A);
  static const Color gray1F = Color(0xFF1F1F1F);
  static const Color gray2C = Color(0xFF2C2C2C);
  static const Color gray333 = Color(0xFF333333);
  static const Color gray666 = Color(0xFF666666);
  static const Color gray8A = Color(0xFF8A8A8A);
  static const Color gray999 = Color(0xFF999999);
  static const Color grayE5 = Color(0xFFE5E5E5);
  static const Color grayEA = Color(0xFFEAEAEA);
  static const Color grayF5 = Color(0xFFF5F5F5);

  // OLED Dark aurora hues
  static const Color auroraTeal = Color(0xFF0B3B3F);
  static const Color auroraBlue = Color(0xFF0A1F3D);
  static const Color oledPrimaryBtn = Color(0xFFE8EDF2);

  // Morning palette hues
  static const Color morningSky = Color(0xFFCFE3F5);
  static const Color morningSand = Color(0xFFF1E6D3);
  static const Color morningSage = Color(0xFFD6E5D8);
  static const Color morningText = Color(0xFF0B1220);
  static const Color morningPrimaryBtn = Color(0xFF0B1530);
}

/// Spacing & layout constants.
abstract final class BwSpace {
  static const double xxs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double cardPad = 20;
  static const double l = 24;
  static const double xl = 32;
  static const double touchMin = 48;
  static const double buttonHeight = 52;
  static const double navHeight = 68;
  static const double navMargin = 16;
  static const double maxContentWidth = 560;

  /// Bottom scroll padding so the last item clears the floating pill nav bar.
  static double navBottomPadding(BuildContext context) =>
      navHeight + m + navMargin + MediaQuery.viewPaddingOf(context).bottom;
}

/// Corner radius tokens.
abstract final class BwRadius {
  static const double hero = 28;
  static const double card = 28;
  static const double tile = 24;
  static const double control = 16;
  static const double sheet = 28;
  static const double pill = 999;

  static const BorderRadius heroBorder = BorderRadius.all(Radius.circular(hero));
  static const BorderRadius cardBorder = BorderRadius.all(Radius.circular(card));
  static const BorderRadius tileBorder = BorderRadius.all(Radius.circular(tile));
  static const BorderRadius controlBorder = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius pillBorder = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius sheetTopBorder = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
}

abstract final class BwBorder {
  static const double width = 1;
}

/// Purposeful ease-out motion tokens.
abstract final class BwMotion {
  static const Curve curve = Curves.easeOutCubic;

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration control = Duration(milliseconds: 200);
  static const Duration swap = Duration(milliseconds: 200);
  static const Duration nav = Duration(milliseconds: 250);
  static const Duration tab = Duration(milliseconds: 280);
  static const Duration route = Duration(milliseconds: 300);
  static const Duration theme = Duration(milliseconds: 300);

  // Cold-start KNOCK concentric-rings splash (~1.4 s total).
  static const Duration splashHold = Duration(milliseconds: 1400);

  static const double pressedOpacity = 0.65;
  static const double disabledOpacity = 0.45;

  static Duration resolve(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Smooth `300 ms` fade-through + slight slide-up route transition.
Route<T> bwSlideFadeRoute<T>({
  required Widget page,
  RouteSettings? settings,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: BwMotion.route,
    reverseTransitionDuration: BwMotion.tab,
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (context, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: BwMotion.curve,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// System-font typography tokens (`400`/`600` for UI; `w900` wordmark only).
abstract final class BwType {
  static TextStyle caption(Color color) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: color,
  );

  static TextStyle captionStrong(Color color) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: color,
  );

  static TextStyle sectionLabel(Color color) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
    height: 1.2,
    color: color,
  );

  static TextStyle monoMeta(Color color) => TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.3,
    color: color,
  );

  static TextStyle body(Color color) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: color,
  );

  static TextStyle bodyStrong(Color color) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: color,
  );

  static TextStyle lead(Color color) => TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: color,
  );

  static TextStyle leadStrong(Color color) => TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: color,
  );

  static TextStyle title(Color color) => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.25,
    color: color,
  );

  static TextStyle display(Color color) => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.2,
    color: color,
  );

  static TextStyle greeting(Color color) => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: -0.4,
    color: color,
  );

  /// Heavy uppercase wordmark used ONLY for `KNOCK` header & splash.
  static TextStyle wordmark(Color color, {double size = 34, double spacing = 1.5}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: spacing,
        height: 1.05,
        color: color,
      );
}

/// Complete theme token extension for OLED Dark and Morning aurora glass.
@immutable
class BwPalette extends ThemeExtension<BwPalette> {
  const BwPalette({
    required this.isDark,
    required this.bg,
    required this.auroraTopLeft,
    required this.auroraBottomRight,
    required this.morningTop,
    required this.morningMid,
    required this.morningBottom,
    required this.glassFill,
    required this.glassBorder,
    required this.sheetBg,
    required this.fg,
    required this.fgSecondary,
    required this.fgMuted,
    required this.divider,
    required this.primaryBtnBg,
    required this.primaryBtnFg,
    required this.selectedPillFill,
    required this.accentGreen,
    required this.skeleton,
  });

  /// **Morning** (light): soft sky/sand/sage gradient, translucent white glass.
  static final BwPalette morning = BwPalette(
    isDark: false,
    bg: BwColors.morningSky,
    auroraTopLeft: BwColors.morningSky,
    auroraBottomRight: BwColors.morningSage,
    morningTop: BwColors.morningSky,
    morningMid: BwColors.morningSand,
    morningBottom: BwColors.morningSage,
    glassFill: BwColors.white.withValues(alpha: 0.55),
    glassBorder: BwColors.white.withValues(alpha: 0.70),
    sheetBg: BwColors.grayF5,
    fg: BwColors.morningText,
    fgSecondary: BwColors.gray333,
    fgMuted: BwColors.gray666,
    divider: BwColors.black.withValues(alpha: 0.10),
    primaryBtnBg: BwColors.morningPrimaryBtn,
    primaryBtnFg: BwColors.white,
    selectedPillFill: BwColors.white.withValues(alpha: 0.75),
    accentGreen: KnockAccents.freeGreen,
    skeleton: BwColors.black.withValues(alpha: 0.08),
  );

  /// **OLED Dark**: pure `#000000` canvas, subtle teal/blue aurora, glass cards.
  static final BwPalette oledDark = BwPalette(
    isDark: true,
    bg: BwColors.black,
    auroraTopLeft: BwColors.auroraTeal.withValues(alpha: 0.18),
    auroraBottomRight: BwColors.auroraBlue.withValues(alpha: 0.14),
    morningTop: BwColors.black,
    morningMid: BwColors.black,
    morningBottom: BwColors.black,
    glassFill: BwColors.white.withValues(alpha: 0.06),
    glassBorder: BwColors.white.withValues(alpha: 0.10),
    sheetBg: BwColors.gray111,
    fg: BwColors.white,
    fgSecondary: BwColors.grayE5,
    fgMuted: BwColors.gray999,
    divider: BwColors.white.withValues(alpha: 0.10),
    primaryBtnBg: BwColors.oledPrimaryBtn,
    primaryBtnFg: BwColors.black,
    selectedPillFill: BwColors.white.withValues(alpha: 0.14),
    accentGreen: KnockAccents.switchGreen,
    skeleton: BwColors.white.withValues(alpha: 0.08),
  );

  // Backwards-compatible aliases used across shared helpers.
  static BwPalette get light => morning;
  static BwPalette get dark => oledDark;

  final bool isDark;
  final Color bg;
  final Color auroraTopLeft;
  final Color auroraBottomRight;
  final Color morningTop;
  final Color morningMid;
  final Color morningBottom;
  final Color glassFill;
  final Color glassBorder;
  final Color sheetBg;
  final Color fg;
  final Color fgSecondary;
  final Color fgMuted;
  final Color divider;
  final Color primaryBtnBg;
  final Color primaryBtnFg;
  final Color selectedPillFill;
  final Color accentGreen;
  final Color skeleton;

  // Convenience aliases so existing widgets stay clean.
  Color get surface => glassFill;
  Color get surfaceMuted => selectedPillFill;
  Color get secondaryBg => glassFill;
  Color get border => glassBorder;
  Color get borderStrong => fg;
  Color get inverseBg => primaryBtnBg;
  Color get inverseFg => primaryBtnFg;

  @override
  BwPalette copyWith({
    bool? isDark,
    Color? bg,
    Color? auroraTopLeft,
    Color? auroraBottomRight,
    Color? morningTop,
    Color? morningMid,
    Color? morningBottom,
    Color? glassFill,
    Color? glassBorder,
    Color? sheetBg,
    Color? fg,
    Color? fgSecondary,
    Color? fgMuted,
    Color? divider,
    Color? primaryBtnBg,
    Color? primaryBtnFg,
    Color? selectedPillFill,
    Color? accentGreen,
    Color? skeleton,
  }) {
    return BwPalette(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      auroraTopLeft: auroraTopLeft ?? this.auroraTopLeft,
      auroraBottomRight: auroraBottomRight ?? this.auroraBottomRight,
      morningTop: morningTop ?? this.morningTop,
      morningMid: morningMid ?? this.morningMid,
      morningBottom: morningBottom ?? this.morningBottom,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      sheetBg: sheetBg ?? this.sheetBg,
      fg: fg ?? this.fg,
      fgSecondary: fgSecondary ?? this.fgSecondary,
      fgMuted: fgMuted ?? this.fgMuted,
      divider: divider ?? this.divider,
      primaryBtnBg: primaryBtnBg ?? this.primaryBtnBg,
      primaryBtnFg: primaryBtnFg ?? this.primaryBtnFg,
      selectedPillFill: selectedPillFill ?? this.selectedPillFill,
      accentGreen: accentGreen ?? this.accentGreen,
      skeleton: skeleton ?? this.skeleton,
    );
  }

  @override
  BwPalette lerp(ThemeExtension<BwPalette>? other, double t) {
    if (other is! BwPalette) return this;
    return BwPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      auroraTopLeft:
          Color.lerp(auroraTopLeft, other.auroraTopLeft, t) ?? auroraTopLeft,
      auroraBottomRight:
          Color.lerp(auroraBottomRight, other.auroraBottomRight, t) ??
              auroraBottomRight,
      morningTop: Color.lerp(morningTop, other.morningTop, t) ?? morningTop,
      morningMid: Color.lerp(morningMid, other.morningMid, t) ?? morningMid,
      morningBottom:
          Color.lerp(morningBottom, other.morningBottom, t) ?? morningBottom,
      glassFill: Color.lerp(glassFill, other.glassFill, t) ?? glassFill,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
      sheetBg: Color.lerp(sheetBg, other.sheetBg, t) ?? sheetBg,
      fg: Color.lerp(fg, other.fg, t) ?? fg,
      fgSecondary: Color.lerp(fgSecondary, other.fgSecondary, t) ?? fgSecondary,
      fgMuted: Color.lerp(fgMuted, other.fgMuted, t) ?? fgMuted,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      primaryBtnBg:
          Color.lerp(primaryBtnBg, other.primaryBtnBg, t) ?? primaryBtnBg,
      primaryBtnFg:
          Color.lerp(primaryBtnFg, other.primaryBtnFg, t) ?? primaryBtnFg,
      selectedPillFill:
          Color.lerp(selectedPillFill, other.selectedPillFill, t) ??
              selectedPillFill,
      accentGreen: Color.lerp(accentGreen, other.accentGreen, t) ?? accentGreen,
      skeleton: Color.lerp(skeleton, other.skeleton, t) ?? skeleton,
    );
  }
}

extension BwContext on BuildContext {
  BwPalette get bw =>
      Theme.of(this).extension<BwPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? BwPalette.oledDark
          : BwPalette.morning);
}

abstract final class BwTheme {
  static ThemeData get light => _build(Brightness.light, BwPalette.morning);
  static ThemeData get dark => _build(Brightness.dark, BwPalette.oledDark);

  static ThemeData _build(Brightness brightness, BwPalette p) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primaryBtnBg,
      onPrimary: p.primaryBtnFg,
      secondary: p.glassFill,
      onSecondary: p.fg,
      error: KnockAccents.offDutyRed,
      onError: BwColors.white,
      surface: p.sheetBg,
      onSurface: p.fg,
      outline: p.glassBorder,
      outlineVariant: p.divider,
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BwRadius.controlBorder,
      borderSide: BorderSide(color: p.glassBorder, width: BwBorder.width),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: p.sheetBg,
      shadowColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: p.selectedPillFill,
      extensions: <ThemeExtension<dynamic>>[p],
      textTheme: TextTheme(
        displaySmall: BwType.display(p.fg),
        titleLarge: BwType.title(p.fg),
        titleMedium: BwType.leadStrong(p.fg),
        bodyLarge: BwType.lead(p.fg),
        bodyMedium: BwType.body(p.fg),
        bodySmall: BwType.caption(p.fgMuted),
        labelLarge: BwType.bodyStrong(p.fg),
        labelMedium: BwType.captionStrong(p.fgSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.fg,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: BwType.title(p.fg),
        toolbarHeight: 56,
      ),
      dividerTheme: DividerThemeData(
        color: p.divider,
        thickness: BwBorder.width,
        space: BwBorder.width,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.glassFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BwSpace.m,
          vertical: BwSpace.m,
        ),
        hintStyle: BwType.body(p.fgMuted),
        labelStyle: BwType.body(p.fgSecondary),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BwRadius.controlBorder,
          borderSide: BorderSide(color: p.fgMuted, width: BwBorder.width),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BwRadius.controlBorder,
          borderSide: const BorderSide(
            color: KnockAccents.offDutyRed,
            width: BwBorder.width,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BwRadius.controlBorder,
          borderSide: const BorderSide(
            color: KnockAccents.offDutyRed,
            width: BwBorder.width,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.sheetBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BwRadius.cardBorder,
          side: BorderSide(color: p.glassBorder, width: BwBorder.width),
        ),
        titleTextStyle: BwType.title(p.fg),
        contentTextStyle: BwType.body(p.fgSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.sheetBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BwRadius.sheetTopBorder,
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.sheetBg,
        elevation: 0,
        dialBackgroundColor: p.glassFill,
        dialHandColor: p.primaryBtnBg,
        dialTextColor: p.fg,
        hourMinuteColor: p.glassFill,
        hourMinuteTextColor: p.fg,
        dayPeriodColor: p.selectedPillFill,
        dayPeriodTextColor: p.fg,
        entryModeIconColor: p.fgMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BwRadius.cardBorder,
          side: BorderSide(color: p.glassBorder, width: BwBorder.width),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.primaryBtnBg,
        contentTextStyle: BwType.body(p.primaryBtnFg),
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: BwRadius.pillBorder,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BwSpace.s),
        ),
        side: BorderSide(color: p.fgMuted, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.primaryBtnBg;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(p.primaryBtnFg),
      ),
    );
  }
}
