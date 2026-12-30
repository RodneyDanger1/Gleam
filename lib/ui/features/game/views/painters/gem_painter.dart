import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/gem_type.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../core/visual_assets.dart';

class _GemPictureCache {
  static final Map<String, ui.Picture> _cache = {};

  static void clear() {
    for (final p in _cache.values) {
      p.dispose();
    }
    _cache.clear();
  }

  static ui.Picture getOrRecord(
    GemColor color,
    double radius,
    GemSkinId skin,
    bool colorblindRunes,
    bool useSprite,
  ) {
    final quantizedR = (radius * 2).round() / 2.0;
    final key =
        '${color.index}|${skin.index}|$quantizedR|$colorblindRunes|$useSprite';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    if (_cache.length >= 160) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey)?.dispose();
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromCircle(center: Offset.zero, radius: quantizedR * 1.5),
    );
    GemRenderer._drawStaticCrystalBody(
      canvas,
      color,
      quantizedR,
      1.0,
      skin: skin,
      colorblindRunes: colorblindRunes,
      useSprite: useSprite,
    );
    final picture = recorder.endRecording();
    _cache[key] = picture;
    return picture;
  }
}

class GemRenderer {
  static const MaskFilter _blur5 = MaskFilter.blur(BlurStyle.normal, 5);
  static const MaskFilter _blur35 = MaskFilter.blur(BlurStyle.normal, 3.5);
  static final Paint _bloomPaint = Paint()..blendMode = ui.BlendMode.plus;
  static final Paint _spritePaint = Paint()
    ..filterQuality = FilterQuality.medium;
  static final Paint _shadowPaint = Paint();

  static void clearCache() => _GemPictureCache.clear();

  /// Renders a single tile (gem, special power-up, or excavation obstacle) centered at [center] inside [cellSize].
  static void drawTile(
    Canvas canvas, {
    required Tile tile,
    required Offset center,
    required double cellSize,
    required double timeSec,
    double scale = 1.0,
    double? scaleX,
    double? scaleY,
    double opacity = 1.0,
    bool whiteFlash = false,
    double glintBoost = 0.0,
    GemSkinId skin = GemSkinId.classicMineral,
    bool colorblindRunes = false,
    bool lowFx = false,
  }) {
    if (!opacity.isFinite || opacity <= 0.01) return;
    if (!cellSize.isFinite || cellSize <= 1.0) return;
    final sx = scaleX ?? scale;
    final sy = scaleY ?? scale;
    if (!sx.isFinite || !sy.isFinite || sx <= 0.005 || sy <= 0.005) return;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (tile.special != SpecialType.none && !whiteFlash && !lowFx) {
      final breath = 1.0 + 0.032 * sin(timeSec * 4.8 + tile.id * 0.7);
      canvas.scale(sx * breath, sy * breath);
    } else {
      canvas.scale(sx, sy);
    }

    final radius = cellSize * 0.41;

    if (tile.isObstacle) {
      _drawObstacle(canvas, tile, radius, timeSec, opacity);
      canvas.restore();
      return;
    }

    if (whiteFlash) {
      _drawSilhouetteSolid(
        canvas,
        tile,
        radius,
        Colors.white.withValues(alpha: opacity),
      );
      canvas.restore();
      return;
    }

    // Subtle under-tile prismatic caustic bloom when boosted, Golden Surge, or special
    if (!lowFx &&
        (tile.special != SpecialType.none ||
            tile.isGoldenSurge ||
            glintBoost > 0.12)) {
      final glowAlpha = tile.special != SpecialType.none
          ? 0.28 * opacity
          : (tile.isGoldenSurge
              ? 0.30 * opacity
              : (glintBoost * 0.24 * opacity));
      final glowColor = tile.special == SpecialType.prismaticOrb
          ? HSVColor.fromAHSV(glowAlpha, (timeSec * 90) % 360, 0.92, 1.0)
              .toColor()
          : (tile.isGoldenSurge
              ? const Color(0xFFFFD54F).withValues(alpha: glowAlpha)
              : tile.color.highlightColor.withValues(alpha: glowAlpha));
      _bloomPaint
        ..color = glowColor
        ..maskFilter = _blur5;
      canvas.drawCircle(Offset.zero, radius * 1.18, _bloomPaint);
    }

    // Special tile pre-glow behind crystal
    if (tile.special == SpecialType.powerBlaster) {
      _drawPowerBlasterAura(canvas, tile.color, radius, timeSec, opacity);
    } else if (tile.special == SpecialType.prismSeeker) {
      _drawPrismSeekerAura(
        canvas,
        tile.color,
        radius,
        timeSec,
        opacity,
        lowFx: lowFx,
      );
    } else if (tile.special == SpecialType.crossNova) {
      _drawCrossNovaFlares(
        canvas,
        tile.color,
        radius,
        timeSec,
        opacity,
        lowFx: lowFx,
      );
    } else if (tile.special == SpecialType.superNova) {
      _drawSuperNovaRings(
        canvas,
        tile.color,
        radius,
        timeSec,
        opacity,
        lowFx: lowFx,
      );
    }

    if (tile.special == SpecialType.prismaticOrb) {
      _drawPrismaticOrb(canvas, radius, timeSec, opacity, lowFx: lowFx);
    } else if (tile.special == SpecialType.prismSeeker) {
      _drawPrismSeekerBody(
        canvas,
        tile.color,
        radius,
        timeSec,
        opacity,
        lowFx: lowFx,
      );
    } else {
      _drawFacetedCrystal(
        canvas,
        tile.color,
        radius,
        timeSec,
        opacity,
        glintBoost,
        skin: skin,
        colorblindRunes: colorblindRunes,
      );
    }

    // Special foreground overlay (orbital sparks / gyro star / nova flare)
    if (tile.special == SpecialType.powerBlaster) {
      _drawPowerBlasterSparks(canvas, radius, timeSec, opacity);
    } else if (tile.special == SpecialType.crossNova) {
      _drawCrossNovaCenter(canvas, radius, timeSec, opacity);
    } else if (tile.special == SpecialType.superNova) {
      _drawSuperNovaCore(canvas, radius, timeSec, opacity, lowFx: lowFx);
    }

    // 2x Golden Surge jewel seal
    if (tile.isGoldenSurge) {
      _drawGoldenSurgeBadge(canvas, radius, timeSec, opacity);
    }

    // Blitz Time-Extension badge (+5s / +10s)
    if (tile.bonusSeconds > 0) {
      _drawTimeBadge(canvas, tile.bonusSeconds, radius, opacity);
    }

    // Ice-Column Defense translucent Rime Frost Shell
    if (tile.hasFrostShell) {
      _drawFrostShellOverlay(canvas, radius, timeSec, opacity);
    }

    // Campaign Chain-Lock filigree padlock clasp
    if (tile.isChainLocked) {
      _drawChainLockOverlay(canvas, radius, timeSec, opacity);
    }

    canvas.restore();
  }

  static void _drawFacetedCrystal(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity,
    double glintBoost, {
    GemSkinId skin = GemSkinId.classicMineral,
    bool colorblindRunes = false,
  }) {
    final hasSprite = VisualAssets.instance.gemSprite(color) != null;
    if (opacity >= 0.99 && r >= 4.0) {
      final pic = _GemPictureCache.getOrRecord(
        color,
        r,
        skin,
        colorblindRunes,
        hasSprite,
      );
      final quantizedR = (r * 2).round() / 2.0;
      final ratio = r / quantizedR;
      if ((ratio - 1.0).abs() > 0.005) {
        canvas.save();
        canvas.scale(ratio, ratio);
        canvas.drawPicture(pic);
        canvas.restore();
      } else {
        canvas.drawPicture(pic);
      }
    } else {
      _drawStaticCrystalBody(
        canvas,
        color,
        r,
        opacity,
        skin: skin,
        colorblindRunes: colorblindRunes,
        useSprite: hasSprite,
      );
    }

    // Top-left live specular star glint (choreographed wave + hover/hint boost)
    final glintAlpha = ((0.58 + 0.28 * sin(timeSec * 2.8 + color.index * 1.4)) +
            glintBoost * 0.48)
        .clamp(0.0, 1.0) *
        opacity;
    final glintSize = r * (0.25 + glintBoost * 0.14);
    final glintCenter = Offset(-r * 0.30, -r * 0.31);
    _drawFourPointStar(
      canvas,
      glintCenter,
      glintSize,
      Colors.white.withValues(alpha: glintAlpha),
    );
  }

  static void _drawStaticCrystalBody(
    Canvas canvas,
    GemColor color,
    double r,
    double opacity, {
    GemSkinId skin = GemSkinId.classicMineral,
    bool colorblindRunes = false,
    bool useSprite = false,
  }) {
    final sprite = useSprite ? VisualAssets.instance.gemSprite(color) : null;
    if (sprite != null) {
      // Soft floor bounce contact shadow beneath the 3D crystal sprite
      _shadowPaint
        ..color = Colors.black.withValues(alpha: 0.44 * opacity)
        ..maskFilter = _blur35;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, r * 0.88),
          width: r * 1.48,
          height: r * 0.36,
        ),
        _shadowPaint,
      );
      _spritePaint.color = Colors.white.withValues(alpha: opacity);
      final src = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      final dst = Rect.fromCircle(center: Offset.zero, radius: r * 1.13);
      canvas.drawImageRect(sprite, src, dst, _spritePaint);

      if (skin == GemSkinId.royalCrown) {
        final prongPaint = Paint()
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.96 * opacity);
        for (final a in [pi * 0.25, pi * 0.75, pi * 1.25, pi * 1.75]) {
          final p = Offset(cos(a) * r * 0.93, sin(a) * r * 0.93);
          canvas.drawCircle(p, max(1.8, r * 0.12), prongPaint);
        }
      } else if (skin == GemSkinId.cyberHolo) {
        canvas.drawCircle(
          Offset.zero,
          r * 0.92,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFF18FFFF).withValues(alpha: 0.78 * opacity),
        );
      } else if (skin == GemSkinId.moltenCore) {
        canvas.drawCircle(
          Offset.zero,
          r * 0.94,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xFFFF9100).withValues(alpha: 0.84 * opacity),
        );
      } else if (skin == GemSkinId.astralNebula) {
        canvas.drawCircle(
          Offset.zero,
          r * 0.95,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFFE0B0FF).withValues(alpha: 0.86 * opacity),
        );
        final starPaint = Paint()
          ..color = const Color(0xFF80F8FF).withValues(alpha: 0.94 * opacity);
        for (final a in [0.4, 2.5, 4.6]) {
          canvas.drawCircle(
            Offset(cos(a) * r * 0.78, sin(a) * r * 0.78),
            max(1.3, r * 0.08),
            starPaint,
          );
        }
      } else if (skin == GemSkinId.sakuraPorcelain) {
        canvas.drawCircle(
          Offset.zero,
          r * 0.93,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..color = const Color(0xFFF8BBD0).withValues(alpha: 0.88 * opacity),
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * 0.84),
          -pi * 0.65,
          pi * 0.85,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFFFFD54F).withValues(alpha: 0.88 * opacity),
        );
      }

      if (colorblindRunes) {
        _drawColorblindRune(canvas, color, Offset.zero, r * 0.28, opacity);
      }
      return;
    }
    final outer = _buildSilhouettePath(color, r);
    final crownScale = color == GemColor.sapphire ? 0.76 : 0.78;
    final tableScale = color == GemColor.sapphire ? 0.48 : 0.52;
    final innerOffset = color == GemColor.sapphire
        ? Offset(0, -r * 0.07)
        : (color == GemColor.amethyst ? Offset(0, r * 0.08) : Offset.zero);
    final crown = _buildSilhouettePath(color, r * crownScale)
        .shift(innerOffset * 0.5);
    final table =
        _buildSilhouettePath(color, r * tableScale).shift(innerOffset);

    // 1. Soft colored floor bounce + elliptical contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, r * 0.88),
        width: r * 1.52,
        height: r * 0.38,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.44 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.drawPath(
      outer.shift(Offset(0, r * 0.08)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.46 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );

    // 2. Saturated deep pavilion base gradient
    final bodyColors = switch (skin) {
      GemSkinId.cyberHolo => [
          color.highlightColor.withValues(alpha: 0.92 * opacity),
          const Color(0xFF141B38).withValues(alpha: 0.96 * opacity),
          color.darkShade.withValues(alpha: opacity),
        ],
      GemSkinId.astralNebula => [
          Color.lerp(color.highlightColor, const Color(0xFFE0B0FF), 0.38)!
              .withValues(alpha: opacity),
          Color.lerp(color.primaryColor, const Color(0xFF281152), 0.42)!
              .withValues(alpha: opacity),
          const Color(0xFF0E0828).withValues(alpha: opacity),
        ],
      GemSkinId.sakuraPorcelain => [
          const Color(0xFFFFF8FB).withValues(alpha: opacity),
          Color.lerp(color.primaryColor, const Color(0xFFF8BBD0), 0.45)!
              .withValues(alpha: opacity),
          Color.lerp(color.darkShade, const Color(0xFF6A1B4D), 0.32)!
              .withValues(alpha: opacity),
        ],
      _ => [
          color.highlightColor.withValues(alpha: opacity),
          color.primaryColor.withValues(alpha: opacity),
          color.darkShade.withValues(alpha: opacity),
        ],
    };

    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bodyColors,
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );

    // Clip all internal optical facets strictly inside the outer silhouette
    canvas.save();
    canvas.clipPath(outer);

    final outerPts = _buildVertices(color, r);
    final crownPts = _buildVertices(color, r * crownScale)
        .map((p) => p + innerOffset * 0.5)
        .toList();
    final tablePts = _buildVertices(color, r * tableScale)
        .map((p) => p + innerOffset)
        .toList();

    // 3. Outer Girdle -> Crown beveled facets with directional key + bounce illumination
    if (outerPts.length == crownPts.length && outerPts.isNotEmpty) {
      final count = outerPts.length;
      for (var i = 0; i < count; i++) {
        final next = (i + 1) % count;
        final facet = Path()
          ..moveTo(outerPts[i].dx, outerPts[i].dy)
          ..lineTo(outerPts[next].dx, outerPts[next].dy)
          ..lineTo(crownPts[next].dx, crownPts[next].dy)
          ..lineTo(crownPts[i].dx, crownPts[i].dy)
          ..close();

        final mid = (outerPts[i] + outerPts[next]) * 0.5;
        final len = max(1.0, mid.distance);
        final keyDot = (-mid.dx * 0.65 - mid.dy * 0.76) / len;
        final rimBounce = (mid.dx * 0.55 + mid.dy * 0.83) / len;

        final Color shadeColor;
        if (keyDot > 0.05) {
          shadeColor = Colors.white
              .withValues(alpha: (0.14 + 0.34 * keyDot) * opacity);
        } else if (rimBounce > 0.35) {
          // Warm internal reflection along bottom-right pavilion girdle
          shadeColor = color.highlightColor
              .withValues(alpha: 0.22 * rimBounce * opacity);
        } else {
          shadeColor = Colors.black
              .withValues(alpha: (0.12 + 0.30 * (-keyDot).clamp(0.0, 1.0)) * opacity);
        }
        canvas.drawPath(facet, Paint()..color = shadeColor);

        // Razor-crisp facet junction rib
        canvas.drawLine(
          outerPts[i],
          crownPts[i],
          Paint()
            ..color = Colors.white.withValues(alpha: 0.42 * opacity)
            ..strokeWidth = 0.85,
        );
      }
    }

    // 4. Crown -> Inner Table shoulder facets
    if (crownPts.length == tablePts.length && crownPts.isNotEmpty) {
      final count = crownPts.length;
      for (var i = 0; i < count; i++) {
        final next = (i + 1) % count;
        final cFacet = Path()
          ..moveTo(crownPts[i].dx, crownPts[i].dy)
          ..lineTo(crownPts[next].dx, crownPts[next].dy)
          ..lineTo(tablePts[next].dx, tablePts[next].dy)
          ..lineTo(tablePts[i].dx, tablePts[i].dy)
          ..close();
        final mid = (crownPts[i] + crownPts[next]) * 0.5;
        final lightDot =
            (-mid.dx * 0.72 - mid.dy * 0.69) / max(1.0, mid.distance);
        canvas.drawPath(
          cFacet,
          Paint()
            ..color = (lightDot > 0
                ? Colors.white.withValues(alpha: 0.20 * lightDot * opacity)
                : Colors.black
                    .withValues(alpha: 0.16 * (-lightDot) * opacity)),
        );
        canvas.drawLine(
          crownPts[i],
          tablePts[i],
          Paint()
            ..color = Colors.white.withValues(alpha: 0.28 * opacity)
            ..strokeWidth = 0.7,
        );
      }
    }

    // Crown ring outline
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = Colors.white.withValues(alpha: 0.34 * opacity),
    );

    // 5. Inner Table lustrous core + wet liquid specular crescent
    canvas.drawPath(
      table,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.42 * opacity),
            color.highlightColor.withValues(alpha: 0.90 * opacity),
            color.primaryColor.withValues(alpha: 0.88 * opacity),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Rect.fromCircle(center: innerOffset, radius: r * 0.56)),
    );

    // Archetype-specific internal refraction detailing
    if (color == GemColor.diamond) {
      final starPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.58 * opacity)
        ..strokeWidth = 0.9;
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        canvas.drawLine(
          Offset.zero,
          Offset(cos(a) * r * 0.96, sin(a) * r * 0.96),
          starPaint,
        );
      }
      // Chromatic dispersion rainbow glints inside diamond cut
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 0.50),
        -pi * 0.88,
        pi * 0.48,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFF80D8FF).withValues(alpha: 0.62 * opacity),
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 0.50),
        pi * 0.14,
        pi * 0.48,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFFF80AB).withValues(alpha: 0.52 * opacity),
      );
    } else if (color == GemColor.emerald) {
      final stepInner = _buildSilhouettePath(color, r * 0.28);
      canvas.drawPath(
        stepInner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.05
          ..color = Colors.white.withValues(alpha: 0.52 * opacity),
      );
    } else if (color == GemColor.citrine) {
      final kitePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.52 * opacity)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(0, -r * 0.58), Offset(0, r * 0.58), kitePaint);
      canvas.drawLine(Offset(-r * 0.54, 0), Offset(r * 0.54, 0), kitePaint);
    }

    // 6. Deep internal culet glow & glossy wet-glass top-left reflection sweep
    canvas.drawCircle(
      innerOffset,
      r * 0.52,
      Paint()
        ..blendMode = ui.BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            (skin == GemSkinId.moltenCore
                    ? const Color(0xFFFF9100)
                    : color.highlightColor)
                .withValues(alpha: 0.45 * opacity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: innerOffset, radius: r * 0.52)),
    );

    canvas.save();
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.12, -r * 0.42),
        width: r * 0.92,
        height: r * 0.30,
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.56 * opacity),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCenter(
            center: Offset(-r * 0.12, -r * 0.42),
            width: r * 0.92,
            height: r * 0.30,
          ),
        ),
    );
    canvas.restore();

    // 7. Distinct Skin Overlays inside clipped body
    if (skin == GemSkinId.royalCrown) {
      canvas.drawPath(
        table,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..color = const Color(0xFFFFE082).withValues(alpha: 0.90 * opacity),
      );
      canvas.drawPath(
        crown,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFFFB300).withValues(alpha: 0.72 * opacity),
      );
    } else if (skin == GemSkinId.cyberHolo) {
      final holoPaint = Paint()
        ..color = const Color(0xFF18FFFF).withValues(alpha: 0.62 * opacity)
        ..strokeWidth = 1.25;
      canvas.drawLine(Offset(-r * 0.75, -r * 0.25), Offset(r * 0.75, -r * 0.25), holoPaint);
      canvas.drawLine(
        Offset(-r * 0.70, r * 0.26),
        Offset(r * 0.70, r * 0.26),
        Paint()
          ..color = const Color(0xFFFF2A85).withValues(alpha: 0.58 * opacity)
          ..strokeWidth = 1.25,
      );
      canvas.drawCircle(
        innerOffset,
        r * 0.24,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = const Color(0xFF84FFFF).withValues(alpha: 0.75 * opacity),
      );
    } else if (skin == GemSkinId.moltenCore) {
      final crackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFAB40).withValues(alpha: 0.80 * opacity);
      canvas.drawLine(Offset(-r * 0.65, -r * 0.35), innerOffset, crackPaint);
      canvas.drawLine(Offset(r * 0.58, r * 0.42), innerOffset, crackPaint);
      canvas.drawLine(Offset(-r * 0.30, r * 0.65), innerOffset, crackPaint);
      canvas.drawCircle(
        innerOffset,
        r * 0.26,
        Paint()
          ..color = const Color(0xFFFFAB40).withValues(alpha: 0.62 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    } else if (skin == GemSkinId.astralNebula) {
      canvas.drawCircle(
        innerOffset + Offset(r * 0.12, -r * 0.08),
        r * 0.36,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFEA80FC).withValues(alpha: 0.58 * opacity),
              const Color(0xFF311B92).withValues(alpha: 0.25 * opacity),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.6)),
      );
      final dotPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.88 * opacity);
      for (final pt in [
        Offset(-r * 0.38, -r * 0.22),
        Offset(r * 0.36, -r * 0.16),
        Offset(r * 0.14, r * 0.34),
        Offset(-r * 0.26, r * 0.30),
      ]) {
        canvas.drawCircle(pt, max(1.0, r * 0.065), dotPaint);
      }
    } else if (skin == GemSkinId.sakuraPorcelain) {
      canvas.drawArc(
        Rect.fromCircle(center: innerOffset, radius: r * 0.52),
        -pi * 0.8,
        pi * 1.1,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.82 * opacity),
      );
      final kintsugiPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.85 * opacity);
      canvas.drawLine(Offset(-r * 0.58, r * 0.18), innerOffset, kintsugiPaint);
      canvas.drawLine(innerOffset, Offset(r * 0.46, -r * 0.42), kintsugiPaint);
    }

    canvas.drawPath(
      table,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = Colors.white.withValues(alpha: 0.68 * opacity),
    );

    if (colorblindRunes) {
      _drawColorblindRune(canvas, color, innerOffset, r * 0.26, opacity);
    }

    canvas.restore(); // end clipPath(outer)

    // 8. Outer Fresnel specular rim + Royal Crown micro-claws
    final rimColors = switch (skin) {
      GemSkinId.classicMineral => [
          Colors.white.withValues(alpha: 0.92 * opacity),
          color.highlightColor.withValues(alpha: 0.60 * opacity),
          Colors.white.withValues(alpha: 0.78 * opacity),
        ],
      GemSkinId.royalCrown => [
          const Color(0xFFFFF8E1).withValues(alpha: 0.96 * opacity),
          const Color(0xFFFFD54F).withValues(alpha: 0.92 * opacity),
          const Color(0xFFFF8F00).withValues(alpha: 0.90 * opacity),
        ],
      GemSkinId.cyberHolo => [
          const Color(0xFF18FFFF).withValues(alpha: 0.96 * opacity),
          Colors.white.withValues(alpha: 0.85 * opacity),
          const Color(0xFFFF2A85).withValues(alpha: 0.94 * opacity),
        ],
      GemSkinId.moltenCore => [
          const Color(0xFFFFCC80).withValues(alpha: 0.94 * opacity),
          const Color(0xFFFF6D00).withValues(alpha: 0.80 * opacity),
          const Color(0xFF3E1308).withValues(alpha: 0.90 * opacity),
        ],
      GemSkinId.astralNebula => [
          const Color(0xFFE0B0FF).withValues(alpha: 0.96 * opacity),
          const Color(0xFF7C4DFF).withValues(alpha: 0.88 * opacity),
          const Color(0xFF18FFFF).withValues(alpha: 0.90 * opacity),
        ],
      GemSkinId.sakuraPorcelain => [
          const Color(0xFFFFF8E1).withValues(alpha: 0.98 * opacity),
          const Color(0xFFF8BBD0).withValues(alpha: 0.88 * opacity),
          const Color(0xFFFFD54F).withValues(alpha: 0.94 * opacity),
        ],
    };

    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = skin == GemSkinId.classicMineral ? 1.55 : 2.1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: rimColors,
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );

    if (skin == GemSkinId.royalCrown) {
      final prongPaint = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.95 * opacity);
      for (final a in [pi * 0.25, pi * 0.75, pi * 1.25, pi * 1.75]) {
        final p = Offset(cos(a) * r * 0.93, sin(a) * r * 0.93);
        canvas.drawCircle(p, max(1.6, r * 0.11), prongPaint);
      }
    }
  }

  static void _drawColorblindRune(
    Canvas canvas,
    GemColor color,
    Offset center,
    double sz,
    double opacity,
  ) {
    final runeImg = VisualAssets.instance.runeSprite((color.index % 6) + 1);
    if (runeImg != null && color != GemColor.diamond) {
      canvas.drawCircle(
        center,
        sz * 1.12,
        Paint()..color = Colors.black.withValues(alpha: 0.48 * opacity),
      );
      final dst = Rect.fromCircle(center: center, radius: sz * 1.02);
      final src = Rect.fromLTWH(
        0,
        0,
        runeImg.width.toDouble(),
        runeImg.height.toDouble(),
      );
      canvas.drawImageRect(
        runeImg,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            Colors.white.withValues(alpha: 0.96 * opacity),
            BlendMode.modulate,
          ),
      );
      return;
    }

    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.62 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round;
    final fgPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.95 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;

    final Path path;
    switch (color) {
      case GemColor.ruby:
        path = Path()..addOval(Rect.fromCircle(center: center, radius: sz));
      case GemColor.topaz:
        path = Path();
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3;
          final p = center + Offset(cos(a) * sz, sin(a) * sz);
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        path.close();
      case GemColor.citrine:
        path = Path()
          ..moveTo(center.dx, center.dy - sz * 1.1)
          ..lineTo(center.dx + sz * 0.9, center.dy)
          ..lineTo(center.dx, center.dy + sz * 1.1)
          ..lineTo(center.dx - sz * 0.9, center.dy)
          ..close();
      case GemColor.emerald:
        path = Path()
          ..addRect(Rect.fromCenter(
              center: center, width: sz * 1.5, height: sz * 1.5));
      case GemColor.sapphire:
        path = Path()
          ..moveTo(center.dx, center.dy - sz)
          ..lineTo(center.dx + sz, center.dy + sz * 0.8)
          ..lineTo(center.dx - sz, center.dy + sz * 0.8)
          ..close();
      case GemColor.amethyst:
        path = Path()
          ..moveTo(center.dx - sz * 0.85, center.dy)
          ..lineTo(center.dx + sz * 0.85, center.dy)
          ..moveTo(center.dx, center.dy - sz * 0.85)
          ..lineTo(center.dx, center.dy + sz * 0.85);
      case GemColor.diamond:
        path = Path();
        for (var i = 0; i < 8; i++) {
          final r = i.isEven ? sz * 1.05 : sz * 0.42;
          final a = i * pi / 4 - pi / 2;
          final p = center + Offset(cos(a) * r, sin(a) * r);
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        path.close();
    }
    canvas.drawPath(path, bgPaint);
    canvas.drawPath(path, fgPaint);
  }

  static Path _buildSilhouettePath(GemColor color, double r) {
    if (color == GemColor.diamond) {
      return Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: r * 0.95));
    }
    if (color == GemColor.amethyst) {
      final path = Path();
      path.moveTo(0, -r * 1.02);
      path.cubicTo(
        r * 0.55,
        -r * 0.35,
        r * 0.95,
        r * 0.15,
        r * 0.75,
        r * 0.62,
      );
      path.quadraticBezierTo(0, r * 1.12, -r * 0.75, r * 0.62);
      path.cubicTo(
        -r * 0.95,
        r * 0.15,
        -r * 0.55,
        -r * 0.35,
        0,
        -r * 1.02,
      );
      path.close();
      return path;
    }
    final pts = _buildVertices(color, r);
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
    return path;
  }

  static List<Offset> _buildVertices(GemColor color, double r) {
    switch (color) {
      case GemColor.ruby:
        final d = r * 0.92;
        final c = r * 0.54;
        return [
          Offset(-c, -d),
          Offset(c, -d),
          Offset(d, -c),
          Offset(d, c),
          Offset(c, d),
          Offset(-c, d),
          Offset(-d, c),
          Offset(-d, -c),
        ];
      case GemColor.topaz:
        return List.generate(6, (i) {
          final angle = -pi / 2 + i * pi / 3;
          return Offset(cos(angle) * r * 0.96, sin(angle) * r * 0.96);
        });
      case GemColor.citrine:
        return [
          Offset(0, -r * 1.04),
          Offset(r * 0.94, 0),
          Offset(0, r * 1.04),
          Offset(-r * 0.94, 0),
        ];
      case GemColor.emerald:
        final w = r * 0.84;
        final h = r * 0.96;
        final cw = r * 0.48;
        final ch = r * 0.62;
        return [
          Offset(-cw, -h),
          Offset(cw, -h),
          Offset(w, -ch),
          Offset(w, ch),
          Offset(cw, h),
          Offset(-cw, h),
          Offset(-w, ch),
          Offset(-w, -ch),
        ];
      case GemColor.sapphire:
        return [
          Offset(-r * 0.96, -r * 0.72),
          Offset(r * 0.96, -r * 0.72),
          Offset(r * 0.82, -r * 0.44),
          Offset(0.14 * r, r * 0.98),
          Offset(-0.14 * r, r * 0.98),
          Offset(-r * 0.82, -r * 0.44),
        ];
      case GemColor.amethyst:
        return [
          Offset(0, -r * 0.98),
          Offset(r * 0.72, r * 0.08),
          Offset(r * 0.62, r * 0.72),
          Offset(0, r * 0.96),
          Offset(-r * 0.62, r * 0.72),
          Offset(-r * 0.72, r * 0.08),
        ];
      case GemColor.diamond:
        return List.generate(8, (i) {
          final angle = i * pi / 4;
          return Offset(cos(angle) * r * 0.94, sin(angle) * r * 0.94);
        });
    }
  }

  static void _drawSilhouetteSolid(
    Canvas canvas,
    Tile tile,
    double r,
    Color color,
  ) {
    if (tile.special == SpecialType.prismaticOrb) {
      canvas.drawCircle(Offset.zero, r * 0.95, Paint()..color = color);
    } else {
      canvas.drawPath(_buildSilhouettePath(tile.color, r), Paint()..color = color);
    }
  }

  static void _drawPowerBlasterAura(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity,
  ) {
    final pulse = 1.0 + 0.14 * sin(timeSec * 8.0);
    canvas.drawCircle(
      Offset.zero,
      r * 1.24 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF59D).withValues(alpha: 0.78 * opacity),
            const Color(0xFFFF6D00).withValues(alpha: 0.54 * opacity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.35)),
    );
    canvas.drawCircle(
      Offset.zero,
      r * 1.08,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.68 * opacity),
    );
  }

  static void _drawPowerBlasterSparks(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity,
  ) {
    final sparkPaint = Paint()
      ..blendMode = ui.BlendMode.plus
      ..color = const Color(0xFFFFEE58).withValues(alpha: 0.94 * opacity);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = Colors.white.withValues(alpha: 0.8 * opacity);
    for (var i = 0; i < 4; i++) {
      final a = timeSec * 4.8 + i * pi / 2;
      final dist = r * (0.88 + 0.16 * sin(timeSec * 9 + i));
      final pt = Offset(cos(a) * dist, sin(a) * dist);
      canvas.drawCircle(pt, 2.5, sparkPaint);
      canvas.drawCircle(pt, 1.4, ringPaint);
    }
  }

  static void _drawCrossNovaFlares(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    final ext = r * (1.34 + 0.14 * sin(timeSec * 6));
    final glowPaint = Paint()
      ..blendMode = ui.BlendMode.plus
      ..color = Colors.white.withValues(alpha: 0.72 * opacity)
      ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 4);

    // Tapered horizontal and vertical plasma blades
    final hBlade = Path()
      ..moveTo(-ext, 0)
      ..lineTo(0, -r * 0.18)
      ..lineTo(ext, 0)
      ..lineTo(0, r * 0.18)
      ..close();
    final vBlade = Path()
      ..moveTo(0, -ext)
      ..lineTo(r * 0.18, 0)
      ..lineTo(0, ext)
      ..lineTo(-r * 0.18, 0)
      ..close();
    canvas.drawPath(hBlade, glowPaint);
    canvas.drawPath(vBlade, glowPaint);
  }

  static void _drawCrossNovaCenter(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity,
  ) {
    canvas.save();
    canvas.rotate(timeSec * 2.1);
    canvas.drawCircle(
      Offset.zero,
      r * 0.56,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.75 * opacity),
    );
    _drawFourPointStar(
      canvas,
      Offset.zero,
      r * 0.70,
      Colors.white.withValues(alpha: 0.90 * opacity),
    );
    canvas.restore();
  }

  static void _drawSuperNovaRings(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    final ringR = r * (1.14 + 0.16 * sin(timeSec * 7));
    canvas.drawCircle(
      Offset.zero,
      ringR,
      Paint()
        ..blendMode = ui.BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..color = Colors.white.withValues(alpha: 0.85 * opacity)
        ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      Offset.zero,
      ringR * 0.84,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.78 * opacity),
    );
    if (!lowFx) {
      final coronaHue = (timeSec * 120) % 360;
      final coronaPaint = Paint()
        ..blendMode = ui.BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.9
        ..color = HSVColor.fromAHSV(0.75 * opacity, coronaHue, 0.9, 1.0)
            .toColor();
      final rect = Rect.fromCircle(center: Offset.zero, radius: ringR * 1.08);
      for (var i = 0; i < 3; i++) {
        final a = -timeSec * 3.1 + i * (2 * pi / 3);
        canvas.drawArc(rect, a, pi * 0.42, false, coronaPaint);
      }
    }
    _drawCrossNovaFlares(
      canvas,
      color,
      r * 1.18,
      timeSec,
      opacity,
      lowFx: lowFx,
    );
  }

  static void _drawSuperNovaCore(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    canvas.drawCircle(
      Offset.zero,
      r * (0.44 + 0.10 * sin(timeSec * 10)),
      Paint()
        ..blendMode = ui.BlendMode.plus
        ..color = Colors.white.withValues(alpha: 0.94 * opacity)
        ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  static void _drawPrismaticOrb(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: r * 0.96);
    if (!lowFx) {
      final orbProg = VisualAssets.instance.glowOrbProgram;
      if (orbProg != null) {
        final boxSide = r * 2.55;
        final col = HSVColor.fromAHSV(
          1.0,
          (timeSec * 85) % 360,
          0.90,
          1.0,
        ).toColor();
        final shader = orbProg.fragmentShader()
          ..setFloat(0, boxSide)
          ..setFloat(1, boxSide)
          ..setFloat(2, timeSec)
          ..setFloat(3, 0.5)
          ..setFloat(4, 0.5)
          ..setFloat(5, 0.36)
          ..setFloat(6, 0.85 * opacity)
          ..setFloat(7, col.r)
          ..setFloat(8, col.g)
          ..setFloat(9, col.b)
          ..setFloat(10, 2.8);
        canvas.save();
        canvas.translate(-boxSide * 0.5, -boxSide * 0.5);
        canvas.drawRect(
          Offset.zero & Size.square(boxSide),
          Paint()
            ..shader = shader
            ..blendMode = ui.BlendMode.plus,
        );
        canvas.restore();
      } else {
        _bloomPaint
          ..color =
              HSVColor.fromAHSV(0.48 * opacity, (timeSec * 90) % 360, 0.9, 1.0)
                  .toColor()
          ..maskFilter = _blur5;
        canvas.drawCircle(Offset.zero, r * 1.14, _bloomPaint);
      }

      final coronaRect = Rect.fromCircle(center: Offset.zero, radius: r * 1.08);
      final coronaPaint = Paint()
        ..blendMode = ui.BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.65;
      for (var i = 0; i < 4; i++) {
        final a = timeSec * 2.4 + i * (pi * 0.5);
        coronaPaint.color =
            HSVColor.fromAHSV(0.72 * opacity, (timeSec * 110 + i * 90) % 360, 0.95, 1.0)
                .toColor();
        canvas.drawArc(coronaRect, a, pi * 0.28, false, coronaPaint);
      }
    }

    final orbSprite = VisualAssets.instance.prismaticOrbSprite;
    if (orbSprite != null) {
      canvas.save();
      canvas.rotate(sin(timeSec * 1.4) * 0.24);
      _spritePaint.color = Colors.white.withValues(alpha: opacity);
      canvas.drawImageRect(
        orbSprite,
        Rect.fromLTWH(
          0,
          0,
          orbSprite.width.toDouble(),
          orbSprite.height.toDouble(),
        ),
        Rect.fromCircle(center: Offset.zero, radius: r * 1.16),
        _spritePaint,
      );
      canvas.restore();
    } else {
      final sweep = SweepGradient(
        transform: GradientRotation(timeSec * 2.5),
        colors: [
          const Color(0xFFFF1744).withValues(alpha: opacity),
          const Color(0xFFFF9100).withValues(alpha: opacity),
          const Color(0xFFFFEA00).withValues(alpha: opacity),
          const Color(0xFF00E676).withValues(alpha: opacity),
          const Color(0xFF00B0FF).withValues(alpha: opacity),
          const Color(0xFFD500F9).withValues(alpha: opacity),
          const Color(0xFFFF1744).withValues(alpha: opacity),
        ],
      );
      canvas.drawCircle(
        Offset.zero,
        r * 0.92,
        Paint()..shader = sweep.createShader(rect),
      );

      // Glossy inner core + glass crescent
      canvas.drawCircle(
        Offset.zero,
        r * 0.46,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.96 * opacity),
              Colors.white.withValues(alpha: 0.28 * opacity),
              Colors.transparent,
            ],
          ).createShader(rect),
      );

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-r * 0.22, -r * 0.36),
          width: r * 0.64,
          height: r * 0.24,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.52 * opacity),
      );
    }

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..color = Colors.white.withValues(alpha: 0.92 * opacity);
    for (var i = 0; i < 3; i++) {
      final baseAngle = timeSec * 3.8 + i * (2 * pi / 3);
      final p1 = Offset(cos(baseAngle) * r * 0.25, sin(baseAngle) * r * 0.25);
      final pMid = Offset(
        cos(baseAngle + 0.25) * r * 0.62,
        sin(baseAngle + 0.25) * r * 0.62,
      );
      final p2 = Offset(cos(baseAngle) * r * 0.92, sin(baseAngle) * r * 0.92);
      canvas.drawPath(
        Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(pMid.dx, pMid.dy)
          ..lineTo(p2.dx, p2.dy),
        arcPaint,
      );
    }

    canvas.drawCircle(
      Offset.zero,
      r * 0.92,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Colors.white.withValues(alpha: 0.85 * opacity),
    );
  }

  static final Map<String, TextPainter> _badgeTpCache = {};

  static TextPainter _getCachedBadgeTp(
      String text, double fontSize, Color color) {
    final qSize = (fontSize * 2).round() / 2.0;
    final key = '$text|$qSize|${color.toARGB32()}';
    final cached = _badgeTpCache[key];
    if (cached != null) return cached;
    if (_badgeTpCache.length >= 32) {
      _badgeTpCache.remove(_badgeTpCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: qSize,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _badgeTpCache[key] = tp;
    return tp;
  }

  static void _drawGoldenSurgeBadge(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity,
  ) {
    final pulse = 0.85 + 0.15 * sin(timeSec * 5.0);
    canvas.drawCircle(
      Offset.zero,
      r * 1.05,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..color =
            const Color(0xFFFFD54F).withValues(alpha: 0.78 * pulse * opacity),
    );
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(-r * 0.44, -r * 0.54),
        width: r * 0.88,
        height: r * 0.50,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFF59D).withValues(alpha: 0.98 * opacity),
            const Color(0xFFFFA000).withValues(alpha: 0.98 * opacity),
          ],
        ).createShader(badgeRect.outerRect),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFF4E2A00).withValues(alpha: 0.88 * opacity),
    );
    final tp = _getCachedBadgeTp(
      '2×',
      max(8.5, r * 0.34),
      const Color(0xFF2E1500),
    );
    tp.paint(
      canvas,
      Offset(-r * 0.44 - tp.width / 2, -r * 0.54 - tp.height / 2),
    );
  }

  static void _drawTimeBadge(
    Canvas canvas,
    int seconds,
    double r,
    double opacity,
  ) {
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(r * 0.42, r * 0.56),
        width: r * 1.1,
        height: r * 0.54,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF40E0FF).withValues(alpha: 0.96 * opacity),
            const Color(0xFF0091EA).withValues(alpha: 0.96 * opacity),
          ],
        ).createShader(badgeRect.outerRect),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: opacity),
    );

    final tp = _getCachedBadgeTp(
      '+${seconds}s',
      max(9.0, r * 0.36),
      Colors.white,
    );
    tp.paint(
      canvas,
      Offset(r * 0.42 - tp.width / 2, r * 0.56 - tp.height / 2),
    );
  }

  static void _drawObstacle(
    Canvas canvas,
    Tile tile,
    double r,
    double timeSec,
    double opacity,
  ) {
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: r * 2.04,
        height: r * 2.04,
      ),
      Radius.circular(r * 0.24),
    );

    if (tile.kind == CellKind.dirt) {
      canvas.drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF9C786C).withValues(alpha: opacity),
              const Color(0xFF5D4037).withValues(alpha: opacity),
              const Color(0xFF3E2723).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFD7CCC8).withValues(alpha: 0.55 * opacity),
      );
      final p = Paint()
        ..color = const Color(0xFF3E2723).withValues(alpha: 0.65 * opacity);
      canvas.drawCircle(Offset(-r * 0.35, -r * 0.25), r * 0.14, p);
      canvas.drawCircle(Offset(r * 0.32, r * 0.28), r * 0.18, p);
      canvas.drawCircle(Offset(r * 0.15, -r * 0.42), r * 0.10, p);
    } else if (tile.kind == CellKind.stone) {
      canvas.drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF90A4AE).withValues(alpha: opacity),
              const Color(0xFF455A64).withValues(alpha: opacity),
              const Color(0xFF263238).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawRRect(
        box.deflate(2.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.24 * opacity),
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFCFD8DC).withValues(alpha: 0.72 * opacity),
      );
      final crackPaint = Paint()
        ..color = Colors.black
            .withValues(alpha: (tile.hp <= 1 ? 0.88 : 0.42) * opacity)
        ..strokeWidth = tile.hp <= 1 ? 2.3 : 1.4
        ..style = PaintingStyle.stroke;
      canvas.drawPath(
        Path()
          ..moveTo(-r * 0.55, -r * 0.3)
          ..lineTo(-r * 0.1, 0)
          ..lineTo(r * 0.45, -r * 0.45)
          ..moveTo(-r * 0.1, 0)
          ..lineTo(r * 0.25, r * 0.6),
        crackPaint,
      );
    } else if (tile.kind == CellKind.relic) {
      canvas.drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF795548).withValues(alpha: opacity),
              const Color(0xFF3E2723).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.55 * opacity),
      );
      final shimmer = 0.75 + 0.25 * sin(timeSec * 4.0);
      final nugget = Path()
        ..moveTo(-r * 0.48, 0)
        ..lineTo(-r * 0.15, -r * 0.54)
        ..lineTo(r * 0.50, -r * 0.26)
        ..lineTo(r * 0.44, r * 0.44)
        ..lineTo(-r * 0.22, r * 0.50)
        ..close();
      canvas.drawPath(
        nugget,
        Paint()
          ..shader = LinearGradient(
            colors: [
              const Color(0xFFFFF59D).withValues(alpha: opacity * shimmer),
              const Color(0xFFFFB300).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawPath(
        nugget,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.78 * opacity),
      );
      final glint = 0.5 + 0.5 * sin(timeSec * 5.0);
      _drawFourPointStar(
        canvas,
        Offset(-r * 0.18, -r * 0.20),
        r * (0.20 + 0.08 * glint),
        Colors.white.withValues(alpha: 0.90 * opacity),
      );
    } else if (tile.kind == CellKind.mirrorPrism) {
      canvas.drawRRect(
        box,
        Paint()
          ..shader = SweepGradient(
            transform: GradientRotation(timeSec * 0.9),
            colors: [
              const Color(0xFFB3E5FC).withValues(alpha: opacity),
              const Color(0xFFE1BEE7).withValues(alpha: opacity),
              const Color(0xFF455A64).withValues(alpha: opacity),
              const Color(0xFF80F8FF).withValues(alpha: opacity),
              const Color(0xFFB3E5FC).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      final facet = Path()
        ..moveTo(-r * 0.72, -r * 0.72)
        ..lineTo(r * 0.72, -r * 0.72)
        ..lineTo(r * 0.32, 0)
        ..lineTo(-r * 0.72, r * 0.52)
        ..close();
      canvas.drawPath(
        facet,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.68 * opacity),
              const Color(0xFF80F8FF).withValues(alpha: 0.18 * opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = const Color(0xFFE0F7FA).withValues(alpha: 0.90 * opacity),
      );
      if (tile.hp <= 1) {
        canvas.drawPath(
          Path()
            ..moveTo(-r * 0.60, -r * 0.28)
            ..lineTo(0, r * 0.08)
            ..lineTo(r * 0.56, -r * 0.34)
            ..moveTo(0, r * 0.08)
            ..lineTo(-r * 0.18, r * 0.68),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.9
            ..color = const Color(0xFF0A1428).withValues(alpha: 0.85 * opacity),
        );
      }
      _drawFourPointStar(
        canvas,
        Offset(r * 0.26, -r * 0.28),
        r * 0.22,
        Colors.white.withValues(alpha: 0.92 * opacity),
      );
    } else if (tile.kind == CellKind.magmaCore) {
      final pulse = 0.68 + 0.32 * sin(timeSec * 4.5);
      canvas.drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF422723).withValues(alpha: opacity),
              const Color(0xFF1F1112).withValues(alpha: opacity),
              const Color(0xFF0E080A).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawCircle(
        Offset.zero,
        r * (0.44 + 0.08 * pulse),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF59D).withValues(alpha: opacity * pulse),
              const Color(0xFFFF6D00).withValues(alpha: 0.90 * opacity),
              const Color(0x00FF3D00),
            ],
          ).createShader(box.outerRect),
      );
      final veinPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = tile.hp <= 1 ? 2.4 : 1.7
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(
          const Color(0xFFFF6D00),
          const Color(0xFFFFF176),
          pulse,
        )!
            .withValues(alpha: opacity);
      canvas.drawPath(
        Path()
          ..moveTo(-r * 0.72, -r * 0.56)
          ..lineTo(-r * 0.22, -r * 0.14)
          ..lineTo(r * 0.66, -r * 0.42)
          ..moveTo(0, 0)
          ..lineTo(-r * 0.48, r * 0.62)
          ..moveTo(0, 0)
          ..lineTo(r * 0.54, r * 0.56),
        veinPaint,
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..color = const Color(0xFFFF8A65).withValues(alpha: 0.78 * opacity),
      );
    } else if (tile.kind == CellKind.spreadingMoss) {
      final mossSprite = VisualAssets.instance.mossObstacleSprite;
      final pulse = 0.85 + 0.15 * sin(timeSec * 3.6 + tile.id * 0.5);
      if (mossSprite != null) {
        _spritePaint.color = Colors.white.withValues(alpha: opacity);
        canvas.drawImageRect(
          mossSprite,
          Rect.fromLTWH(
            0,
            0,
            mossSprite.width.toDouble(),
            mossSprite.height.toDouble(),
          ),
          Rect.fromCenter(
            center: Offset.zero,
            width: r * 2.16,
            height: r * 2.16,
          ),
          _spritePaint,
        );
      } else {
        canvas.drawRRect(
          box,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF2E7D32).withValues(alpha: opacity),
                const Color(0xFF1B5E20).withValues(alpha: opacity),
                const Color(0xFF0A2E14).withValues(alpha: opacity),
              ],
            ).createShader(box.outerRect),
        );
        final vinePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF69F0AE).withValues(alpha: 0.88 * opacity);
        canvas.drawPath(
          Path()
            ..moveTo(-r * 0.76, r * 0.52)
            ..quadraticBezierTo(-r * 0.18, -r * 0.16, r * 0.68, -r * 0.58)
            ..moveTo(-r * 0.58, -r * 0.42)
            ..quadraticBezierTo(0, r * 0.20, r * 0.64, r * 0.54),
          vinePaint,
        );
      }
      canvas.drawCircle(
        Offset(-r * 0.28, -r * 0.24),
        r * 0.16 * pulse,
        Paint()
          ..color = const Color(0xFFB9F6CA).withValues(alpha: 0.72 * opacity),
      );
    } else if (tile.kind == CellKind.colorSeal) {
      final pulse = 0.78 + 0.22 * sin(timeSec * 4.4);
      canvas.drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(tile.color.primaryColor, const Color(0xFF1B243B), 0.35)!
                  .withValues(alpha: opacity),
              const Color(0xFF0A1024).withValues(alpha: opacity),
            ],
          ).createShader(box.outerRect),
      );
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = tile.color.highlightColor.withValues(alpha: 0.94 * opacity),
      );
      // Inner color-keyed crystal sigil
      final sigil = _buildSilhouettePath(tile.color, r * 0.56);
      canvas.drawPath(
        sigil,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.85 * opacity * pulse),
              tile.color.highlightColor.withValues(alpha: 0.92 * opacity),
              tile.color.darkShade.withValues(alpha: 0.92 * opacity),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.6)),
      );
      canvas.drawPath(
        sigil,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: 0.88 * opacity),
      );
      // Remaining seal charges counter badge
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(r * 0.48, r * 0.52),
          width: r * 0.82,
          height: r * 0.56,
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        badgeRect,
        Paint()..color = const Color(0xEE090E1E).withValues(alpha: opacity),
      );
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = tile.color.highlightColor.withValues(alpha: opacity),
      );
      final tp = _getCachedBadgeTp(
        '${tile.hp}',
        max(9.5, r * 0.38),
        Colors.white,
      );
      tp.paint(
        canvas,
        Offset(r * 0.48 - tp.width / 2, r * 0.52 - tp.height / 2),
      );
    }
  }

  static void _drawPrismSeekerAura(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    final wingPulse = 0.78 + 0.22 * sin(timeSec * 8.5);
    if (!lowFx) {
      _bloomPaint
        ..color = color.highlightColor.withValues(alpha: 0.34 * opacity * wingPulse)
        ..maskFilter = _blur5;
      canvas.drawCircle(Offset.zero, r * 1.18, _bloomPaint);
    }
    canvas.drawCircle(
      Offset.zero,
      r * (0.98 + 0.06 * wingPulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF80F8FF).withValues(alpha: 0.70 * opacity),
    );
  }

  static void _drawPrismSeekerBody(
    Canvas canvas,
    GemColor color,
    double r,
    double timeSec,
    double opacity, {
    bool lowFx = false,
  }) {
    final sprite = VisualAssets.instance.prismSeekerSprite;
    final flutter = sin(timeSec * 9.0) * 0.06;
    canvas.save();
    canvas.rotate(flutter);
    if (sprite != null) {
      _shadowPaint
        ..color = Colors.black.withValues(alpha: 0.40 * opacity)
        ..maskFilter = _blur35;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, r * 0.88),
          width: r * 1.44,
          height: r * 0.34,
        ),
        _shadowPaint,
      );
      _spritePaint.color = Colors.white.withValues(alpha: opacity);
      canvas.drawImageRect(
        sprite,
        Rect.fromLTWH(
          0,
          0,
          sprite.width.toDouble(),
          sprite.height.toDouble(),
        ),
        Rect.fromCircle(center: Offset.zero, radius: r * 1.18),
        _spritePaint,
      );
      // Tinted color gem core so player always reads the Seeker's match color!
      canvas.drawCircle(
        Offset.zero,
        r * 0.30,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.92 * opacity),
              color.highlightColor.withValues(alpha: 0.92 * opacity),
              color.primaryColor.withValues(alpha: 0.88 * opacity),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.32)),
      );
      canvas.drawCircle(
        Offset.zero,
        r * 0.30,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFFFE082).withValues(alpha: 0.92 * opacity),
      );
    } else {
      // Sculpted winged crystal scarab vector fallback
      final wingSpan = 1.0 + 0.08 * sin(timeSec * 12.0);
      for (final side in [-1.0, 1.0]) {
        final wing = Path()
          ..moveTo(0, -r * 0.10)
          ..quadraticBezierTo(
            side * r * 1.05 * wingSpan,
            -r * 0.78,
            side * r * 0.92 * wingSpan,
            -r * 0.06,
          )
          ..quadraticBezierTo(
            side * r * 0.80 * wingSpan,
            r * 0.56,
            0,
            r * 0.24,
          )
          ..close();
        canvas.drawPath(
          wing,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.86 * opacity),
                color.highlightColor.withValues(alpha: 0.78 * opacity),
                const Color(0xFF40E0FF).withValues(alpha: 0.65 * opacity),
              ],
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
        );
        canvas.drawPath(
          wing,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xFFFFE082).withValues(alpha: 0.90 * opacity),
        );
      }
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r * 0.76, height: r * 1.02),
        Radius.circular(r * 0.38),
      );
      canvas.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.highlightColor.withValues(alpha: opacity),
              color.primaryColor.withValues(alpha: opacity),
              color.darkShade.withValues(alpha: opacity),
            ],
          ).createShader(body.outerRect),
      );
      canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFD54F).withValues(alpha: opacity),
      );
    }
    if (!lowFx) {
      _drawFourPointStar(
        canvas,
        Offset(-r * 0.26, -r * 0.28),
        r * 0.24,
        Colors.white.withValues(alpha: 0.88 * opacity),
      );
    }
    canvas.restore();
  }

  static void _drawFrostShellOverlay(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity,
  ) {
    final shellSprite = VisualAssets.instance.frostShellSprite;
    if (shellSprite != null) {
      _spritePaint.color = Colors.white.withValues(alpha: 0.78 * opacity);
      canvas.drawImageRect(
        shellSprite,
        Rect.fromLTWH(
          0,
          0,
          shellSprite.width.toDouble(),
          shellSprite.height.toDouble(),
        ),
        Rect.fromCenter(
          center: Offset.zero,
          width: r * 2.18,
          height: r * 2.18,
        ),
        _spritePaint,
      );
      return;
    }
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: r * 1.98, height: r * 1.98),
      Radius.circular(r * 0.26),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..color = const Color(0xFF80D8FF).withValues(alpha: 0.28 * opacity),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFE0F7FA).withValues(alpha: 0.85 * opacity),
    );
  }

  static void _drawChainLockOverlay(
    Canvas canvas,
    double r,
    double timeSec,
    double opacity,
  ) {
    final chainDark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(3.2, r * 0.19)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1A2233).withValues(alpha: 0.90 * opacity);
    final chainMetal = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.9, r * 0.11)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB0BEC5).withValues(alpha: 0.95 * opacity);

    final tl = Offset(-r * 0.88, -r * 0.88);
    final tr = Offset(r * 0.88, -r * 0.88);
    final bl = Offset(-r * 0.88, r * 0.88);
    final br = Offset(r * 0.88, r * 0.88);
    canvas.drawLine(tl, br, chainDark);
    canvas.drawLine(tr, bl, chainDark);
    canvas.drawLine(tl, br, chainMetal);
    canvas.drawLine(tr, bl, chainMetal);

    final lockRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, r * 0.08),
        width: r * 0.54,
        height: r * 0.44,
      ),
      Radius.circular(r * 0.10),
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, -r * 0.10),
        width: r * 0.34,
        height: r * 0.36,
      ),
      pi,
      pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(2.2, r * 0.12)
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.96 * opacity),
    );
    canvas.drawRRect(
      lockRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFE082).withValues(alpha: 0.98 * opacity),
            const Color(0xFFB77B14).withValues(alpha: 0.98 * opacity),
          ],
        ).createShader(lockRect.outerRect),
    );
    canvas.drawRRect(
      lockRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF3E2723).withValues(alpha: 0.90 * opacity),
    );
    final shimmer = 0.65 + 0.35 * sin(timeSec * 3.8);
    canvas.drawCircle(
      Offset(0, r * 0.07),
      max(2.0, r * 0.08),
      Paint()
        ..color = const Color(0xFF0E162B).withValues(alpha: 0.92 * opacity * shimmer),
    );
  }

  static double radiusForRect(double r) => r * 1.02;

  static void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double size,
    Color color,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + size, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + size)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - size, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - size)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }
}
