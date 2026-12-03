import 'package:flutter/material.dart';

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color ink;
  final Color muted;
  final Color border;
  final Color emerald;
  final Color emeraldSoft;
  final Color emeraldOn;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;

  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.ink,
    required this.muted,
    required this.border,
    required this.emerald,
    required this.emeraldSoft,
    required this.emeraldOn,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
  });

  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF8FAFC), // Slate 50
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF1F5F9), // Slate 100
    ink: Color(0xFF0F172A), // Slate 900
    muted: Color(0xFF64748B), // Slate 500
    border: Color(0xFFE2E8F0), // Slate 200
    emerald: Color(0xFF059669), // Emerald 600
    emeraldSoft: Color(0xFFD1FAE5), // Emerald 100
    emeraldOn: Color(0xFFFFFFFF),
    warning: Color(0xFFD97706), // Amber 600
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFE11D48), // Rose 600
    dangerSoft: Color(0xFFFFE4E6),
    info: Color(0xFF0284C7), // Sky 600
    infoSoft: Color(0xFFE0F2FE),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF020617), // Slate 950
    surface: Color(0xFF0F172A), // Slate 900
    surfaceElevated: Color(0xFF1E293B), // Slate 800
    ink: Color(0xFFF8FAFC), // Slate 50
    muted: Color(0xFF94A3B8), // Slate 400
    border: Color(0xFF1E293B), // Slate 800
    emerald: Color(0xFF34D399), // Emerald 400
    emeraldSoft: Color(0xFF064E3B), // Emerald 900
    emeraldOn: Color(0xFF022C22),
    warning: Color(0xFFFBBF24), // Amber 400
    warningSoft: Color(0xFF451A03),
    danger: Color(0xFFFB7185), // Rose 400
    dangerSoft: Color(0xFF4C0519),
    info: Color(0xFF38BDF8), // Sky 400
    infoSoft: Color(0xFF0C4A6E),
  );

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? ink,
    Color? muted,
    Color? border,
    Color? emerald,
    Color? emeraldSoft,
    Color? emeraldOn,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      emerald: emerald ?? this.emerald,
      emeraldSoft: emeraldSoft ?? this.emeraldSoft,
      emeraldOn: emeraldOn ?? this.emeraldOn,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      emeraldSoft: Color.lerp(emeraldSoft, other.emeraldSoft, t)!,
      emeraldOn: Color.lerp(emeraldOn, other.emeraldOn, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  static ThemeData build(AppPalette p) {
    final isDark = p.brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.emerald,
      onPrimary: p.emeraldOn,
      secondary: p.info,
      onSecondary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: p.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? p.surfaceElevated : p.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.emerald, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.emerald,
          foregroundColor: p.emeraldOn,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          side: BorderSide(color: p.border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceElevated,
        selectedColor: p.emeraldSoft,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
