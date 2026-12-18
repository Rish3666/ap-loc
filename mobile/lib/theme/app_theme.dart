import 'package:material_ui/material_ui.dart';

/// Strict dark-mode color tokens verified against WCAG 2.1 in `.planning/UI-SPEC.md`.
abstract final class AppColors {
  static const Color canvas = Color(0xFF0F1115);
  static const Color surface = Color(0xFF181B22);
  static const Color surfaceRaised = Color(0xFF1F232C);
  static const Color borderHairline = Color(0xFF2A2F3A);
  static const Color outlineControl = Color(0xFF6E788A);

  static const Color textPrimary = Color(0xFFEAECEF);
  static const Color textSecondary = Color(0xFF9AA2B1);
  static const Color textHint = Color(0xFF7D8798);

  static const Color accentEmerald = Color(0xFF3FB896);
  static const Color accentEmeraldBg = Color(0xFF142420);

  static const Color accentAmber = Color(0xFFE8A849);
  static const Color accentAmberBg = Color(0xFF241E15);

  static const Color accentCoral = Color(0xFFF07B72);
  static const Color accentCoralBg = Color(0xFF26191A);

  static const Color onAccent = Color(0xFF0F1115);

  static const Color disabledBg = Color(0xFF222630);
  static const Color disabledFg = Color(0xFF858E9E);
}

/// Spacing, sizing, and layout constants from `.planning/UI-SPEC.md`.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double gap = 12;
  static const double md = 16;
  static const double lg = 24;

  static const double targetMin = 48;
  static const double ctaHeight = 56;
  static const double tabBarHeight = 68;
  static const double listItemExtent = 56;
  static const double wideBreakpoint = 600;
  static const double maxContentWidth = 640;

  static const double radiusSm = 10;
  static const double radiusMd = 12;
}

/// Tabular monospace style for telemetry (`BSSID`, `dBm`, `freq_mhz`, `scan_id`, countdowns).
TextStyle monoStyle({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w500,
  Color color = AppColors.textPrimary,
  double height = 1.2,
}) {
  return TextStyle(
    fontFamily: 'monospace',
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Semantic RSSI signal color matching `.planning/UI-SPEC.md` thresholds:
/// - `>= -60 dBm`: strong (emerald `#3FB896`)
/// - `-61` to `-75 dBm`: mid (secondary `#9AA2B1`)
/// - `<= -76 dBm`: weak (amber `#E8A849`)
Color signalColor(int rssiDbm) {
  if (rssiDbm >= -60) return AppColors.accentEmerald;
  if (rssiDbm >= -75) return AppColors.textSecondary;
  return AppColors.accentAmber;
}

/// Sole dark-mode theme entrypoint matching `.planning/UI-SPEC.md`.
/// No light theme exists by design.
abstract final class AppTheme {
  static ThemeData get dark => buildAppTheme();
}

/// Builds the sole dark Material 3 theme for Campus Mapper.
/// No light theme exists by design.
ThemeData buildAppTheme() {
  const colorScheme = ColorScheme.dark(
    primary: AppColors.accentEmerald,
    onPrimary: AppColors.onAccent,
    primaryContainer: AppColors.accentEmeraldBg,
    onPrimaryContainer: AppColors.accentEmerald,
    secondary: AppColors.textSecondary,
    onSecondary: AppColors.onAccent,
    secondaryContainer: AppColors.surfaceRaised,
    onSecondaryContainer: AppColors.textPrimary,
    tertiary: AppColors.accentAmber,
    onTertiary: AppColors.onAccent,
    tertiaryContainer: AppColors.accentAmberBg,
    onTertiaryContainer: AppColors.accentAmber,
    error: AppColors.accentCoral,
    onError: AppColors.onAccent,
    errorContainer: AppColors.accentCoralBg,
    onErrorContainer: AppColors.accentCoral,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    outline: AppColors.outlineControl,
    outlineVariant: AppColors.borderHairline,
    surfaceContainerLowest: AppColors.canvas,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceRaised,
    surfaceContainerHighest: AppColors.surfaceRaised,
  );

  final textTheme = const TextTheme(
    titleMedium: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: AppColors.textPrimary,
    ),
    bodyMedium: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: AppColors.textPrimary,
    ),
    labelLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: AppColors.textPrimary,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.25,
      color: AppColors.textSecondary,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.3,
      color: AppColors.textSecondary,
    ),
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
    borderSide: const BorderSide(color: AppColors.borderHairline, width: 1),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.canvas,
    canvasColor: AppColors.canvas,
    textTheme: textTheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.canvas,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 56,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppColors.textPrimary,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderHairline,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      isDense: false,
      constraints: const BoxConstraints(minHeight: 52),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap,
        vertical: AppSpacing.gap,
      ),
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
      floatingLabelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.accentEmerald,
      ),
      hintStyle: const TextStyle(
        fontSize: 15,
        color: AppColors.textHint,
      ),
      errorStyle: const TextStyle(
        fontSize: 12,
        color: AppColors.accentCoral,
        height: 1.2,
      ),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: const BorderSide(color: AppColors.accentEmerald, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: const BorderSide(color: AppColors.accentCoral, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: const BorderSide(color: AppColors.accentCoral, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSpacing.targetMin, AppSpacing.ctaHeight),
        ),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.disabledBg;
          }
          return AppColors.accentEmerald;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.disabledFg;
          }
          return AppColors.onAccent;
        }),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSpacing.targetMin, AppSpacing.targetMin),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpacing.gap),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.25,
          ),
        ),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.disabledFg;
          }
          return AppColors.textPrimary;
        }),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSpacing.targetMin, AppSpacing.targetMin),
        ),
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return const BorderSide(color: AppColors.borderHairline, width: 1);
          }
          return const BorderSide(color: AppColors.outlineControl, width: 1);
        }),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: AppSpacing.tabBarHeight,
      elevation: 0,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.accentEmeraldBg,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: AppColors.accentEmerald, size: 24);
        }
        return const IconThemeData(color: AppColors.textSecondary, size: 24);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.accentEmerald,
            height: 1.25,
          );
        }
        return const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
          height: 1.25,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: const TextStyle(
        fontSize: 14,
        color: AppColors.textPrimary,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        side: const BorderSide(color: AppColors.borderHairline, width: 1),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.accentEmeraldBg,
      side: BorderSide(color: AppColors.borderHairline, width: 1),
      labelStyle: TextStyle(fontSize: 13, color: AppColors.textSecondary),
      secondaryLabelStyle: TextStyle(fontSize: 13, color: AppColors.accentEmerald),
      checkmarkColor: AppColors.accentEmerald,
      elevation: 0,
      pressElevation: 0,
    ),
  );
}
