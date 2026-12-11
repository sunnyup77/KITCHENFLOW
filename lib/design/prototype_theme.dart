import 'package:material_ui/material_ui.dart';

abstract final class LayoutTokens {
  static const tight = 8.0;
  static const small = 12.0;
  static const medium = 16.0;
  static const large = 24.0;
  static const section = 32.0;
  static const touchTarget = 48.0;
  static const fieldRadius = 14.0;
  static const cardRadius = 24.0;
  static const panelRadius = 32.0;
}

class BrandColors {
  const BrandColors({
    required this.background,
    required this.card,
    required this.artworkPanel,
    required this.ink,
    required this.mutedInk,
    required this.accent,
    required this.onAccent,
    required this.border,
    required this.success,
    required this.warning,
    required this.error,
  });

  static const light = BrandColors(
    background: Color(0xFFFCF7EF),
    card: Color(0xFFFFFCF7),
    artworkPanel: Color(0xFFF5E8D7),
    ink: Color(0xFF19271F),
    mutedInk: Color(0xFF4C5850),
    accent: Color(0xFFA43C19),
    onAccent: Color(0xFFFFFFFF),
    border: Color(0xFFE7D7C4),
    success: Color(0xFF276747),
    warning: Color(0xFF815214),
    error: Color(0xFFA33125),
  );

  static const dark = BrandColors(
    background: Color(0xFF1A211D),
    card: Color(0xFF232C25),
    artworkPanel: Color(0xFF333A30),
    ink: Color(0xFFF4EFE4),
    mutedInk: Color(0xFFC9CFC2),
    accent: Color(0xFFFFB491),
    onAccent: Color(0xFF3D1809),
    border: Color(0xFF536055),
    success: Color(0xFF9ED8B4),
    warning: Color(0xFFFFCB87),
    error: Color(0xFFFFB4A9),
  );

  final Color background;
  final Color card;
  final Color artworkPanel;
  final Color ink;
  final Color mutedInk;
  final Color accent;
  final Color onAccent;
  final Color border;
  final Color success;
  final Color warning;
  final Color error;

  static BrandColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

ThemeData buildPrototypeTheme(Brightness brightness) {
  final brand = brightness == Brightness.dark
      ? BrandColors.dark
      : BrandColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFFB3411B),
    brightness: brightness,
    primary: brand.accent,
    onPrimary: brand.onAccent,
    surface: brand.background,
    onSurface: brand.ink,
    onSurfaceVariant: brand.mutedInk,
    outlineVariant: brand.border,
    error: brand.error,
    onError: brand.onAccent,
  );

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
  final control = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size(0, LayoutTokens.touchTarget),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: LayoutTokens.small),
    ),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(style: control),
    outlinedButtonTheme: OutlinedButtonThemeData(style: control),
    textButtonTheme: TextButtonThemeData(style: control),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: brand.card,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: LayoutTokens.medium,
        vertical: LayoutTokens.medium,
      ),
      border: border,
      enabledBorder: border.copyWith(
        borderSide: BorderSide(color: brand.mutedInk.withValues(alpha: 0.62)),
      ),
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: brand.accent, width: 2),
      ),
    ),
  );
}
