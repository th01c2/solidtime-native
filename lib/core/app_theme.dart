import 'package:material_ui/material_ui.dart';

class SolidPalette {
  const SolidPalette({
    required this.background,
    required this.surface,
    required this.card,
    required this.tertiary,
    required this.elevated,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentSoft,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Color background;
  final Color surface;
  final Color card;
  final Color tertiary;
  final Color elevated;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentSoft;
  final Color success;
  final Color warning;
  final Color danger;

  static const dark = SolidPalette(
    background: Color(0xFF08090B),
    surface: Color(0xFF111214),
    card: Color(0xFF191A1D),
    tertiary: Color(0xFF242529),
    elevated: Color(0xFF1D1E21),
    border: Color(0xFF2A2B30),
    borderStrong: Color(0xFF373840),
    textPrimary: Color(0xFFF6F7F8),
    textSecondary: Color(0xFFD5D7DC),
    textTertiary: Color(0xFF9B9DA6),
    accent: Color(0xFF38BDF8),
    accentSoft: Color(0xFF15394A),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
  );

  static const light = SolidPalette(
    background: Color(0xFFF5F5F5),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFCFCFC),
    tertiary: Color(0xFFEEEEEF),
    elevated: Color(0xFFFFFFFF),
    border: Color(0xFFE5E5E5),
    borderStrong: Color(0xFFD1D1D4),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF3F3F46),
    textTertiary: Color(0xFF6B6B73),
    accent: Color(0xFF0EA5E9),
    accentSoft: Color(0xFFE0F2FE),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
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
    onPrimary: brightness == Brightness.dark
        ? const Color(0xFF062A3A)
        : Colors.white,
    secondary: p.accent,
    onSecondary: Colors.white,
    error: p.danger,
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.textPrimary,
  );

  final base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: p.surface,
    colorScheme: colorScheme,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.compact,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
      ),
      headlineMedium: TextStyle(
        color: p.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: TextStyle(
        color: p.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: p.textPrimary, fontSize: 14, height: 1.45),
      bodyMedium: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.45),
      bodySmall: TextStyle(color: p.textTertiary, fontSize: 12, height: 1.35),
      labelLarge: TextStyle(
        color: p.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        color: p.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerColor: p.border,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      labelStyle: TextStyle(color: p.textTertiary),
      hintStyle: TextStyle(color: p.textTertiary),
      prefixIconColor: p.textTertiary,
      suffixIconColor: p.textTertiary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: p.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: p.accent, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: p.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: p.danger, width: 1.4),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.elevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.border),
      ),
      textStyle: TextStyle(color: p.textPrimary, fontSize: 12),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(7),
      radius: const Radius.circular(8),
      thumbColor: WidgetStatePropertyAll(p.tertiary),
    ),
  );
}
