import 'package:material_ui/material_ui.dart';

/// Solidtime v0.25.0 theme tokens.
///
/// The values mirror `resources/js/packages/ui/styles.css` from upstream
/// commit c7afc0c (the revision running on the self-hosted instance). The dark
/// neutrals are the sRGB equivalents of upstream's achromatic OKLCH values.
class SolidPalette {
  const SolidPalette({
    required this.background,
    required this.chrome,
    required this.card,
    required this.secondary,
    required this.tertiary,
    required this.quaternary,
    required this.elevated,
    required this.border,
    required this.cardBorder,
    required this.borderTertiary,
    required this.inputBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textQuaternary,
    required this.accent,
    required this.chart,
    required this.accentSoft,
    required this.primaryButtonBackground,
    required this.primaryButtonBackgroundHover,
    required this.primaryButtonBorder,
    required this.primaryButtonText,
    required this.success,
    required this.warning,
    required this.danger,
  });

  /// The content/page surface (`--theme-color-default-background`).
  final Color background;

  /// Recessed navigation chrome (`--color-bg-background`).
  final Color chrome;

  /// Cards, inputs and elevated tables (`--theme-color-card-background`).
  final Color card;

  /// `--color-bg-secondary`.
  final Color secondary;

  /// Hover and active rows (`--color-bg-tertiary`).
  final Color tertiary;

  /// Secondary controls and pressed states (`--color-bg-quaternary`).
  final Color quaternary;

  /// Menus, popovers and dialogs (`--color-bg-elevated`).
  final Color elevated;

  /// Default separators (`--color-border-primary`).
  final Color border;

  /// Card borders (`--color-border-secondary`).
  final Color cardBorder;

  /// Table/chart split lines (`--color-border-tertiary`).
  final Color borderTertiary;

  /// Input borders (`--color-border-quaternary`).
  final Color inputBorder;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textQuaternary;
  final Color accent;
  final Color chart;
  final Color accentSoft;
  final Color primaryButtonBackground;
  final Color primaryButtonBackgroundHover;
  final Color primaryButtonBorder;
  final Color primaryButtonText;
  final Color success;
  final Color warning;
  final Color danger;

  /// Compatibility aliases used by a few focused widgets.
  Color get surface => chrome;
  Color get borderStrong => inputBorder;

  static const dark = SolidPalette(
    background: Color(0xFF0F0F0F),
    chrome: Color(0xFF090909),
    card: Color(0xFF161616),
    secondary: Color(0xFF161616),
    tertiary: Color(0xFF222222),
    quaternary: Color(0xFF2B2B2B),
    elevated: Color(0xFF1B1B1B),
    border: Color(0xFF1F1F1F),
    cardBorder: Color(0xFF292929),
    borderTertiary: Color(0xFF333333),
    inputBorder: Color(0xFF3D3D3D),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFCECECE),
    textTertiary: Color(0xFF9E9E9E),
    textQuaternary: Color(0xFF717171),
    accent: Color(0xFF7DD3FC),
    chart: Color(0xFFBAE6FD),
    accentSoft: Color(0x1A7DD3FC),
    primaryButtonBackground: Color(0x1A7DD3FC),
    primaryButtonBackgroundHover: Color(0x337DD3FC),
    primaryButtonBorder: Color(0x337DD3FC),
    primaryButtonText: Color(0xFFF5F5F5),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
  );

  static const light = SolidPalette(
    background: Color(0xFFFCFCFC),
    chrome: Color(0xFFF5F5F5),
    card: Color(0xFFFFFFFF),
    secondary: Color(0xFFFCFCFC),
    tertiary: Color(0xFFEEEEEF),
    quaternary: Color(0xFFE1E1E3),
    elevated: Color(0xFFFFFFFF),
    border: Color(0xFFE7E7E7),
    cardBorder: Color(0xFFE5E5E5),
    borderTertiary: Color(0xFFDFDFDF),
    inputBorder: Color(0xFFD1D1D1),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF3F3F46),
    textTertiary: Color(0xFF57575C),
    textQuaternary: Color(0xFFA1A1AA),
    accent: Color(0xFF0284C7),
    chart: Color(0xFF38BDF8),
    accentSoft: Color(0xFFE0F2FE),
    primaryButtonBackground: Color(0xE60284C7),
    primaryButtonBackgroundHover: Color(0xFF0284C7),
    primaryButtonBorder: Color(0xFF0284C7),
    primaryButtonText: Color(0xFFFFFFFF),
    success: Color(0xFF22C55E),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
  );

  static SolidPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

ThemeData buildSolidtimeTheme(Brightness brightness) {
  final p = brightness == Brightness.dark
      ? SolidPalette.dark
      : SolidPalette.light;
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.primaryButtonText,
    secondary: p.tertiary,
    onSecondary: p.textPrimary,
    error: p.danger,
    onError: brightness == Brightness.dark
        ? const Color(0xFF18181B)
        : Colors.white,
    surface: p.card,
    onSurface: p.textPrimary,
  );

  final base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: p.background,
    colorScheme: colorScheme,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: p.tertiary.withValues(alpha: 0.72),
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.35,
      ),
      headlineMedium: TextStyle(
        color: p.textPrimary,
        fontSize: 20,
        height: 28 / 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      headlineSmall: TextStyle(
        color: p.textPrimary,
        fontSize: 18,
        height: 24 / 18,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: TextStyle(
        color: p.textPrimary,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
      ),
      titleSmall: TextStyle(
        color: p.textPrimary,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        color: p.textSecondary,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        color: p.textSecondary,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: TextStyle(
        color: p.textSecondary,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        color: p.textTertiary,
        fontSize: 10,
        height: 12 / 10,
        fontWeight: FontWeight.w500,
      ),
    ),
    dividerColor: p.border,
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: brightness == Brightness.dark,
      fillColor: p.card,
      isDense: true,
      labelStyle: TextStyle(color: p.textTertiary, fontSize: 13),
      floatingLabelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
      hintStyle: TextStyle(color: p.textQuaternary, fontSize: 13),
      prefixIconColor: p.textTertiary,
      suffixIconColor: p.textTertiary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      constraints: const BoxConstraints(minHeight: 36),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: p.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: p.textTertiary, width: 1.25),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: p.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: p.danger, width: 1.25),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: p.border),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: 0.24),
      selectionHandleColor: p.accent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.elevated,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shadowColor: Colors.black.withValues(
        alpha: brightness == Brightness.dark ? 0.55 : 0.12,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.cardBorder),
      ),
      textStyle: TextStyle(
        color: p.textPrimary,
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.cardBorder),
      ),
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: TextStyle(
        color: p.textSecondary,
        fontFamily: 'Inter',
        fontSize: 13,
        height: 1.45,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.elevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.cardBorder),
      ),
      textStyle: TextStyle(
        color: p.textPrimary,
        fontSize: 12,
        fontFamily: 'Inter',
      ),
      waitDuration: const Duration(milliseconds: 350),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(8),
      thumbColor: WidgetStatePropertyAll(p.tertiary),
      crossAxisMargin: 2,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.tertiary,
    ),
  );
}
