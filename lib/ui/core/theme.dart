import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

enum FrameMaterial {
  sanctuaryGold,
  ruinsStone,
  velvetRelic,
  frostCrystal,
}

class PrismTheme {
  static const Color deepSpace = Color(0xFF060A18);
  static const Color slateDark = Color(0xFF101935);
  static const Color glassSurfaceTop = Color(0xF01C274A);
  static const Color glassSurfaceBottom = Color(0xF50B1124);
  static const Color cardSurface = Color(0xD90E162E);
  static const Color cellDark = Color(0xCC151B2C);
  static const Color cellLight = Color(0xCC1F273D);

  // Luxury casual-puzzle palette tokens
  static const Color goldAccent = Color(0xFFFFD54F);
  static const Color goldDark = Color(0xFFC68400);
  static const Color goldRimLight = Color(0xFFFFF3B0);
  static const Color bronzeTrim = Color(0xFF9C6F28);
  static const Color emeraldGoTop = Color(0xFF39E877);
  static const Color emeraldGoBottom = Color(0xFF0AA84F);
  static const Color emeraldGoLip = Color(0xFF056830);

  static const Color cyanGlow = Color(0xFF40E0FF);
  static const Color prismViolet = Color(0xFFEA80FC);
  static const Color emeraldMint = Color(0xFF00E676);
  static const Color crimsonAlert = Color(0xFFFF5252);
  static const Color silverMetalLight = Color(0xFFB7CFF2);
  static const Color silverMetalDark = Color(0xFF334263);

  static const Color inkPrimary = Color(0xFFFDFEFF);
  static const Color inkSecondary = Color(0xFFD6E2F5);
  static const Color inkMuted = Color(0xFF8FA3C8);

  static const String bodyFont = 'GleamBody';
  static const String displayFont = 'GleamDisplay';
  static const String stencilFont = 'GleamStencil';

  static TextStyle displayStyle({
    double fontSize = 18,
    Color color = inkPrimary,
    double letterSpacing = 0.6,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle stencilStyle({
    double fontSize = 16,
    Color color = goldAccent,
    double letterSpacing = 1.6,
  }) {
    return TextStyle(
      fontFamily: stencilFont,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle eyebrowStyle({
    double fontSize = 10.5,
    Color color = goldAccent,
    double letterSpacing = 1.3,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle bodyStyle({
    double fontSize = 12.5,
    Color color = inkSecondary,
    FontWeight fontWeight = FontWeight.w700,
    double height = 1.32,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  static TextStyle tabularStyle({
    double fontSize = 13,
    Color color = inkPrimary,
    FontWeight fontWeight = FontWeight.w900,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Four distinct tactile material recipes eliminating dark-navy box monotony.
  static BoxDecoration materialCard(
    FrameMaterial material, {
    double radius = 16,
    Color? borderColor,
    double borderOpacity = 0.55,
  }) {
    final (List<Color> fills, Color defaultRim, double rimW) =
        switch (material) {
      FrameMaterial.sanctuaryGold => (
          const [Color(0xEB231B38), Color(0xF2120E24)],
          goldAccent,
          1.5,
        ),
      FrameMaterial.ruinsStone => (
          const [Color(0xEB26231F), Color(0xF2151311)],
          const Color(0xFFD7B377),
          1.6,
        ),
      FrameMaterial.velvetRelic => (
          const [Color(0xEB2B1432), Color(0xF214091C)],
          const Color(0xFFE0B0FF),
          1.5,
        ),
      FrameMaterial.frostCrystal => (
          const [Color(0xE8132642), Color(0xF2091528)],
          cyanGlow,
          1.5,
        ),
    };
    final rim = borderColor ?? defaultRim;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: fills,
      ),
      border: Border.all(
        color: rim.withValues(alpha: borderOpacity),
        width: rimW,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.46),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  static BoxDecoration glassPanel({
    double radius = 24,
    Color borderColor = goldAccent,
    double borderOpacity = 0.68,
    List<Color>? gradientColors,
    Color? shadowColor,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gradientColors ??
            const [
              glassSurfaceTop,
              Color(0xF2121A34),
              glassSurfaceBottom,
            ],
      ),
      border: Border.all(
        color: borderColor.withValues(alpha: borderOpacity),
        width: 2.0,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.78),
          blurRadius: 30,
          offset: const Offset(0, 12),
        ),
        if (shadowColor != null)
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.24),
            blurRadius: 22,
          ),
      ],
    );
  }

  /// Carved recessed temple card inside modals/sheets with subtle warm bevel highlight.
  static BoxDecoration insetCard({
    double radius = 16,
    Color borderColor = goldAccent,
    double borderOpacity = 0.34,
    Color? fillColor,
    FrameMaterial material = FrameMaterial.sanctuaryGold,
  }) {
    if (fillColor == null && material != FrameMaterial.sanctuaryGold) {
      return materialCard(
        material,
        radius: radius,
        borderColor: borderColor,
        borderOpacity: borderOpacity,
      );
    }
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: fillColor != null
            ? [fillColor, fillColor]
            : const [
                Color(0xE61B1A34),
                Color(0xEE0D0F22),
              ],
      ),
      border: Border.all(
        color: borderColor.withValues(alpha: borderOpacity),
        width: 1.45,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.44),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }

  /// Wraps [child] in GPU-safe frosted blur when [lowFx] is false.
  static Widget frostedShell({
    required Widget child,
    required double radius,
    bool lowFx = false,
  }) {
    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: lowFx
          ? child
          : BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: child,
            ),
    );
    return clipped;
  }

  static ThemeData buildTheme() {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: deepSpace,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFFB300),
        brightness: Brightness.dark,
        surface: slateDark,
      ),
      fontFamily: bodyFont,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: bodyFont,
        bodyColor: inkPrimary,
        displayColor: inkPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emeraldGoBottom,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          side: BorderSide(
            color: goldAccent.withValues(alpha: 0.55),
            width: 1.5,
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.25,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x28FFD54F),
        thickness: 1.2,
      ),
    );
  }
}
