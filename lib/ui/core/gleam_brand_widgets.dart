import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/models/game_mode.dart';
import '../../domain/models/gem_type.dart';
import '../../domain/models/meta_progression.dart';
import '../features/game/views/painters/gem_painter.dart';
import 'visual_assets.dart';

/// Custom-painted Gleam signature brand mark featuring the luminous center
/// Diamond encircled by the 6 orbiting game crystal archetypes.
class GleamBrandEmblem extends StatelessWidget {
  const GleamBrandEmblem({
    super.key,
    this.size = 116,
    this.phase = 0.0,
    this.skin = GemSkinId.classicMineral,
    this.lowFx = false,
  });

  final double size;
  final double phase;
  final GemSkinId skin;
  final bool lowFx;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GleamBrandEmblemPainter(
          phase: phase,
          skin: skin,
          lowFx: lowFx,
        ),
      ),
    );
  }
}

class _GleamBrandEmblemPainter extends CustomPainter {
  _GleamBrandEmblemPainter({
    required this.phase,
    required this.skin,
    required this.lowFx,
  });

  final double phase;
  final GemSkinId skin;
  final bool lowFx;

  static const List<GemColor> _ringColors = [
    GemColor.ruby,
    GemColor.topaz,
    GemColor.citrine,
    GemColor.emerald,
    GemColor.sapphire,
    GemColor.amethyst,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) * 0.48;

    // 1. Prismatic radial / live GLSL glow_orb backdrop aura
    final orbProg = lowFx ? null : VisualAssets.instance.glowOrbProgram;
    if (orbProg != null) {
      final shader = orbProg.fragmentShader()
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, phase)
        ..setFloat(3, 0.5)
        ..setFloat(4, 0.5)
        ..setFloat(5, 0.34)
        ..setFloat(6, 0.92)
        ..setFloat(7, 0.25)
        ..setFloat(8, 0.88)
        ..setFloat(9, 1.0)
        ..setFloat(10, 2.2);
      canvas.drawCircle(c, r * 1.06, Paint()..shader = shader);
    } else {
      canvas.drawCircle(
        c,
        r * 1.05,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF40E0FF).withValues(alpha: 0.34),
              const Color(0xFF7C4DFF).withValues(alpha: 0.16),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.05)),
      );
    }

    // 2. Astrolabe orbital filigree tracks
    canvas.drawCircle(
      c,
      r * 0.80,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      c,
      r * 0.64,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF80D8FF).withValues(alpha: 0.30),
    );

    // 3. Subtle chromatic ray spokes connecting center diamond to the 6 orbital gems
    final spokePaint = Paint()
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < _ringColors.length; i++) {
      final angle = -pi / 2 + i * (pi / 3) + phase * 0.35;
      final pt = c + Offset(cos(angle) * r * 0.80, sin(angle) * r * 0.80);
      canvas.drawLine(c, pt, spokePaint);
    }

    // 4. Hero Brilliant Diamond Core rendered via live GemRenderer
    GemRenderer.drawTile(
      canvas,
      tile: const Tile(
        id: 0,
        kind: CellKind.gem,
        color: GemColor.diamond,
        special: SpecialType.superNova,
      ),
      center: c,
      cellSize: r * 0.82,
      timeSec: phase,
      skin: skin,
      lowFx: lowFx,
    );

    // 5. Six Orbiting Signature Game Gems
    for (var i = 0; i < _ringColors.length; i++) {
      final angle = -pi / 2 + i * (pi / 3) + phase * 0.35;
      final pos = c + Offset(cos(angle) * r * 0.80, sin(angle) * r * 0.80);
      GemRenderer.drawTile(
        canvas,
        tile: Tile(id: i + 1, kind: CellKind.gem, color: _ringColors[i]),
        center: pos,
        cellSize: r * 0.34,
        timeSec: phase + i * 0.4,
        skin: skin,
        lowFx: true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GleamBrandEmblemPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.skin != skin ||
      oldDelegate.lowFx != lowFx;
}

/// Renders a crisp faceted in-game crystal icon anywhere in UI pills or cards.
class GleamGemGlyph extends StatelessWidget {
  const GleamGemGlyph({
    super.key,
    required this.color,
    this.special = SpecialType.none,
    this.size = 24,
    this.skin = GemSkinId.classicMineral,
  });

  final GemColor color;
  final SpecialType special;
  final double size;
  final GemSkinId skin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GleamGemGlyphPainter(
          color: color,
          special: special,
          skin: skin,
        ),
      ),
    );
  }
}

class _GleamGemGlyphPainter extends CustomPainter {
  _GleamGemGlyphPainter({
    required this.color,
    required this.special,
    required this.skin,
  });

  final GemColor color;
  final SpecialType special;
  final GemSkinId skin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    GemRenderer.drawTile(
      canvas,
      tile: Tile(id: 0, kind: CellKind.gem, color: color, special: special),
      center: size.center(Offset.zero),
      cellSize: min(size.width, size.height) * 0.96,
      timeSec: 0.4,
      skin: skin,
      lowFx: special == SpecialType.none,
    );
  }

  @override
  bool shouldRepaint(covariant _GleamGemGlyphPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.special != special ||
      oldDelegate.skin != skin;
}

/// Renders bespoke custom-painted artwork representing each of Gleam's 6 Game Modes.
class ModePortalMedallion extends StatelessWidget {
  const ModePortalMedallion({
    super.key,
    required this.mode,
    this.size = 54,
    this.skin = GemSkinId.classicMineral,
  });

  final GameMode mode;
  final double size;
  final GemSkinId skin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ModePortalMedallionPainter(mode: mode, skin: skin),
      ),
    );
  }
}

class _ModePortalMedallionPainter extends CustomPainter {
  _ModePortalMedallionPainter({required this.mode, required this.skin})
      : super(repaint: VisualAssets.instance.readyNotifier);

  final GameMode mode;
  final GemSkinId skin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) * 0.48;
    final accent = switch (mode) {
      GameMode.classic => const Color(0xFF40E0FF),
      GameMode.blitz => const Color(0xFFFF9100),
      GameMode.zen => const Color(0xFF64FFDA),
      GameMode.excavation => const Color(0xFFFFD54F),
      GameMode.iceDefense => const Color(0xFF80D8FF),
      GameMode.cardMatch => const Color(0xFFEA80FC),
    };

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.44),
            const Color(0xFF131D42),
            const Color(0xFF070C1E),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Engraved Kenney runic pedestal watermark inside portal ring
    final runeImg = VisualAssets.instance.runeSprite((mode.index % 6) + 1);
    if (runeImg != null) {
      canvas.drawImageRect(
        runeImg,
        Rect.fromLTWH(0, 0, runeImg.width.toDouble(), runeImg.height.toDouble()),
        Rect.fromCircle(center: c, radius: r * 0.72),
        Paint()
          ..color = accent.withValues(alpha: 0.28)
          ..colorFilter = ColorFilter.mode(
            accent.withValues(alpha: 0.45),
            BlendMode.srcATop,
          ),
      );
    }

    canvas.drawCircle(
      c,
      r * 0.96,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.8, r * 0.11)
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.88),
    );
    canvas.drawCircle(
      c,
      r * 0.82,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.withValues(alpha: 0.90),
    );

    final (gemColor, special) = switch (mode) {
      GameMode.classic => (GemColor.sapphire, SpecialType.crossNova),
      GameMode.blitz => (GemColor.topaz, SpecialType.powerBlaster),
      GameMode.zen => (GemColor.diamond, SpecialType.prismaticOrb),
      GameMode.excavation => (GemColor.citrine, SpecialType.none),
      GameMode.iceDefense => (GemColor.sapphire, SpecialType.none),
      GameMode.cardMatch => (GemColor.amethyst, SpecialType.superNova),
    };

    GemRenderer.drawTile(
      canvas,
      tile: Tile(id: 0, kind: CellKind.gem, color: gemColor, special: special),
      center: c,
      cellSize: r * 1.32,
      timeSec: 0.6,
      skin: skin,
      lowFx: true,
    );
  }

  @override
  bool shouldRepaint(covariant _ModePortalMedallionPainter oldDelegate) =>
      oldDelegate.mode != mode || oldDelegate.skin != skin;
}

/// Sculpted custom vector glyphs replacing stock Material/Lucide icons across Gleam.
enum GleamGlyph {
  menuSliders,
  sparkles,
  dice,
  hammer,
  wand,
  shuffle,
  volumeOn,
  volumeOff,
  musicNote,
  haptics,
  eyeRune,
  shield,
  trophy,
  starFilled,
  starEmpty,
  skull,
  flame,
  snowflake,
  pickaxe,
  cards,
  backup,
  bugShield,
  playArrow,
  gift,
  crown,
  compass,
  plus,
  lock,
  globe,
  refresh,
}

class GleamVectorIcon extends StatelessWidget {
  const GleamVectorIcon(
    this.glyph, {
    super.key,
    this.size = 18,
    this.color = Colors.white,
    this.accentColor,
  });

  final GleamGlyph glyph;
  final double size;
  final Color color;
  final Color? accentColor;

  static ui.Image? _spriteForGlyph(GleamGlyph g) {
    final va = VisualAssets.instance;
    return switch (g) {
      GleamGlyph.menuSliders => va.uiIcon('gear'),
      GleamGlyph.sparkles => va.uiIcon('shard'),
      GleamGlyph.dice => va.propSprite('dice') ?? va.boardTile('tile_dice'),
      GleamGlyph.hammer => va.uiIcon('hammer'),
      GleamGlyph.wand => va.uiIcon('wand'),
      GleamGlyph.shuffle => va.uiIcon('shuffle'),
      GleamGlyph.shield || GleamGlyph.bugShield => va.propSprite('shield'),
      GleamGlyph.trophy => va.uiIcon('trophy'),
      GleamGlyph.starFilled => va.uiIcon('star'),
      GleamGlyph.flame => va.uiIcon('flame'),
      GleamGlyph.gift => va.propSprite('chest'),
      GleamGlyph.crown => va.uiIcon('crown'),
      GleamGlyph.compass => va.uiIcon('compass'),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ValueListenableBuilder<int>(
        valueListenable: VisualAssets.instance.readyNotifier,
        builder: (_, _, _) {
          final sprite = _spriteForGlyph(glyph);
          if (sprite != null) {
            return RawImage(
              image: sprite,
              width: size,
              height: size,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            );
          }
          return CustomPaint(
            painter: _GleamVectorIconPainter(
              glyph: glyph,
              color: color,
              accentColor: accentColor,
            ),
          );
        },
      ),
    );
  }
}

class _GleamVectorIconPainter extends CustomPainter {
  const _GleamVectorIconPainter({
    required this.glyph,
    required this.color,
    this.accentColor,
  });

  final GleamGlyph glyph;
  final Color color;
  final Color? accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.5, h * 0.5);
    final s = min(w, h);
    final accent = accentColor ?? color;

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.6, s * 0.14)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.3, s * 0.11)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(color, Colors.white, 0.35) ?? color,
          accent,
        ],
      ).createShader(Offset.zero & size);

    void strokeDual(Path p) {
      canvas.drawPath(p.shift(const Offset(0, 0.8)), shadow);
      canvas.drawPath(p, stroke);
    }

    switch (glyph) {
      case GleamGlyph.menuSliders:
        for (var i = 0; i < 3; i++) {
          final y = h * (0.26 + i * 0.24);
          final kx = w * (i == 1 ? 0.68 : (i == 0 ? 0.34 : 0.52));
          final line = Path()
            ..moveTo(w * 0.16, y)
            ..lineTo(w * 0.84, y);
          strokeDual(line);
          canvas.drawCircle(Offset(kx, y), s * 0.11, fill);
          canvas.drawCircle(Offset(kx, y), s * 0.11, stroke);
        }
      case GleamGlyph.sparkles:
        final p = Path()
          ..moveTo(c.dx, h * 0.10)
          ..quadraticBezierTo(c.dx, c.dy, w * 0.88, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, h * 0.90)
          ..quadraticBezierTo(c.dx, c.dy, w * 0.12, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, h * 0.10)
          ..close();
        canvas.drawPath(p.shift(const Offset(0, 0.9)), shadow..style = PaintingStyle.fill);
        canvas.drawPath(p, fill);
        canvas.drawCircle(Offset(w * 0.80, h * 0.22), s * 0.08, fill);
        canvas.drawCircle(Offset(w * 0.22, h * 0.78), s * 0.06, fill);
      case GleamGlyph.dice:
        final rr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: s * 0.76, height: s * 0.76),
          Radius.circular(s * 0.18),
        );
        canvas.drawRRect(rr.shift(const Offset(0, 1)), Paint()..color = Colors.black45);
        canvas.drawRRect(rr, fill);
        canvas.drawRRect(rr, stroke);
        final pip = Paint()..color = const Color(0xFF101830);
        for (final pt in [
          Offset(w * 0.34, h * 0.34),
          Offset(w * 0.66, h * 0.34),
          c,
          Offset(w * 0.34, h * 0.66),
          Offset(w * 0.66, h * 0.66),
        ]) {
          canvas.drawCircle(pt, s * 0.065, pip);
        }
      case GleamGlyph.hammer:
        final handle = Path()
          ..moveTo(w * 0.22, h * 0.82)
          ..lineTo(w * 0.62, h * 0.42);
        strokeDual(handle);
        final head = Path()
          ..moveTo(w * 0.42, h * 0.22)
          ..lineTo(w * 0.78, h * 0.54)
          ..lineTo(w * 0.68, h * 0.66)
          ..lineTo(w * 0.32, h * 0.34)
          ..close();
        canvas.drawPath(head, fill);
        canvas.drawPath(head, stroke);
      case GleamGlyph.wand:
        final shaft = Path()
          ..moveTo(w * 0.18, h * 0.84)
          ..lineTo(w * 0.66, h * 0.36);
        strokeDual(shaft);
        final star = Path()
          ..moveTo(w * 0.74, h * 0.12)
          ..lineTo(w * 0.79, h * 0.24)
          ..lineTo(w * 0.92, h * 0.28)
          ..lineTo(w * 0.79, h * 0.33)
          ..lineTo(w * 0.74, h * 0.45)
          ..lineTo(w * 0.69, h * 0.33)
          ..lineTo(w * 0.56, h * 0.28)
          ..lineTo(w * 0.69, h * 0.24)
          ..close();
        canvas.drawPath(star, fill);
      case GleamGlyph.shuffle:
        final p1 = Path()
          ..moveTo(w * 0.16, h * 0.30)
          ..lineTo(w * 0.42, h * 0.30)
          ..lineTo(w * 0.62, h * 0.70)
          ..lineTo(w * 0.84, h * 0.70);
        final p2 = Path()
          ..moveTo(w * 0.16, h * 0.70)
          ..lineTo(w * 0.42, h * 0.70)
          ..lineTo(w * 0.62, h * 0.30)
          ..lineTo(w * 0.84, h * 0.30);
        strokeDual(p1);
        strokeDual(p2);
        final tips = Path()
          ..moveTo(w * 0.74, h * 0.20)
          ..lineTo(w * 0.86, h * 0.30)
          ..lineTo(w * 0.74, h * 0.40)
          ..moveTo(w * 0.74, h * 0.60)
          ..lineTo(w * 0.86, h * 0.70)
          ..lineTo(w * 0.74, h * 0.80);
        strokeDual(tips);
      case GleamGlyph.volumeOn:
      case GleamGlyph.volumeOff:
        final horn = Path()
          ..moveTo(w * 0.16, h * 0.40)
          ..lineTo(w * 0.34, h * 0.40)
          ..lineTo(w * 0.56, h * 0.22)
          ..lineTo(w * 0.56, h * 0.78)
          ..lineTo(w * 0.34, h * 0.60)
          ..lineTo(w * 0.16, h * 0.60)
          ..close();
        canvas.drawPath(horn, fill);
        canvas.drawPath(horn, stroke);
        if (glyph == GleamGlyph.volumeOn) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(w * 0.54, c.dy), radius: s * 0.22),
            -pi * 0.35,
            pi * 0.70,
            false,
            stroke,
          );
          canvas.drawArc(
            Rect.fromCircle(center: Offset(w * 0.54, c.dy), radius: s * 0.36),
            -pi * 0.35,
            pi * 0.70,
            false,
            stroke,
          );
        } else {
          strokeDual(
            Path()
              ..moveTo(w * 0.68, h * 0.35)
              ..lineTo(w * 0.88, h * 0.65)
              ..moveTo(w * 0.88, h * 0.35)
              ..lineTo(w * 0.68, h * 0.65),
          );
        }
      case GleamGlyph.musicNote:
        final stem = Path()
          ..moveTo(w * 0.38, h * 0.70)
          ..lineTo(w * 0.38, h * 0.24)
          ..lineTo(w * 0.78, h * 0.16)
          ..lineTo(w * 0.78, h * 0.62);
        strokeDual(stem);
        canvas.drawCircle(Offset(w * 0.30, h * 0.72), s * 0.13, fill);
        canvas.drawCircle(Offset(w * 0.70, h * 0.64), s * 0.13, fill);
      case GleamGlyph.haptics:
        final phone = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: s * 0.40, height: s * 0.68),
          Radius.circular(s * 0.09),
        );
        canvas.drawRRect(phone, fill);
        canvas.drawRRect(phone, stroke);
        strokeDual(
          Path()
            ..moveTo(w * 0.16, h * 0.34)
            ..quadraticBezierTo(w * 0.08, c.dy, w * 0.16, h * 0.66)
            ..moveTo(w * 0.84, h * 0.34)
            ..quadraticBezierTo(w * 0.92, c.dy, w * 0.84, h * 0.66),
        );
      case GleamGlyph.eyeRune:
        final eye = Path()
          ..moveTo(w * 0.12, c.dy)
          ..quadraticBezierTo(c.dx, h * 0.18, w * 0.88, c.dy)
          ..quadraticBezierTo(c.dx, h * 0.82, w * 0.12, c.dy)
          ..close();
        strokeDual(eye);
        final diamond = Path()
          ..moveTo(c.dx, h * 0.34)
          ..lineTo(w * 0.64, c.dy)
          ..lineTo(c.dx, h * 0.66)
          ..lineTo(w * 0.36, c.dy)
          ..close();
        canvas.drawPath(diamond, fill);
      case GleamGlyph.shield:
      case GleamGlyph.bugShield:
        final sh = Path()
          ..moveTo(c.dx, h * 0.14)
          ..lineTo(w * 0.84, h * 0.28)
          ..quadraticBezierTo(w * 0.82, h * 0.68, c.dx, h * 0.88)
          ..quadraticBezierTo(w * 0.18, h * 0.68, w * 0.16, h * 0.28)
          ..close();
        canvas.drawPath(sh, fill);
        canvas.drawPath(sh, stroke);
        if (glyph == GleamGlyph.bugShield) {
          final check = Path()
            ..moveTo(w * 0.36, h * 0.50)
            ..lineTo(w * 0.48, h * 0.62)
            ..lineTo(w * 0.66, h * 0.38);
          canvas.drawPath(
            check,
            Paint()
              ..color = const Color(0xFF0A1228)
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(1.6, s * 0.12)
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      case GleamGlyph.trophy:
        final cup = Path()
          ..moveTo(w * 0.26, h * 0.18)
          ..lineTo(w * 0.74, h * 0.18)
          ..lineTo(w * 0.66, h * 0.52)
          ..quadraticBezierTo(c.dx, h * 0.66, w * 0.34, h * 0.52)
          ..close();
        canvas.drawPath(cup, fill);
        canvas.drawPath(cup, stroke);
        strokeDual(
          Path()
            ..moveTo(c.dx, h * 0.58)
            ..lineTo(c.dx, h * 0.80)
            ..moveTo(w * 0.30, h * 0.82)
            ..lineTo(w * 0.70, h * 0.82),
        );
      case GleamGlyph.starFilled:
      case GleamGlyph.starEmpty:
        final p = Path();
        for (var i = 0; i < 10; i++) {
          final rad = i.isEven ? s * 0.42 : s * 0.19;
          final a = -pi / 2 + i * pi / 5;
          final pt = Offset(c.dx + cos(a) * rad, c.dy + sin(a) * rad);
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        p.close();
        if (glyph == GleamGlyph.starFilled) {
          canvas.drawPath(p, fill);
        }
        canvas.drawPath(p, stroke);
      case GleamGlyph.skull:
        final dome = Path()
          ..addArc(
            Rect.fromCenter(center: Offset(c.dx, h * 0.42), width: s * 0.64, height: s * 0.56),
            pi,
            pi,
          )
          ..lineTo(w * 0.72, h * 0.64)
          ..lineTo(w * 0.66, h * 0.82)
          ..lineTo(w * 0.34, h * 0.82)
          ..lineTo(w * 0.28, h * 0.64)
          ..close();
        canvas.drawPath(dome, fill);
        canvas.drawPath(dome, stroke);
        final eyeP = Paint()..color = const Color(0xFF0A1020);
        canvas.drawCircle(Offset(w * 0.40, h * 0.48), s * 0.08, eyeP);
        canvas.drawCircle(Offset(w * 0.60, h * 0.48), s * 0.08, eyeP);
      case GleamGlyph.flame:
        final fl = Path()
          ..moveTo(c.dx, h * 0.12)
          ..quadraticBezierTo(w * 0.84, h * 0.40, w * 0.74, h * 0.72)
          ..quadraticBezierTo(c.dx, h * 0.92, w * 0.26, h * 0.72)
          ..quadraticBezierTo(w * 0.16, h * 0.44, c.dx, h * 0.12)
          ..close();
        canvas.drawPath(fl, fill);
        canvas.drawPath(fl, stroke);
      case GleamGlyph.snowflake:
        for (var i = 0; i < 3; i++) {
          final a = i * pi / 3;
          final dx = cos(a) * s * 0.38;
          final dy = sin(a) * s * 0.38;
          strokeDual(
            Path()
              ..moveTo(c.dx - dx, c.dy - dy)
              ..lineTo(c.dx + dx, c.dy + dy),
          );
        }
        canvas.drawCircle(c, s * 0.10, fill);
      case GleamGlyph.pickaxe:
        strokeDual(
          Path()
            ..moveTo(w * 0.20, h * 0.84)
            ..lineTo(w * 0.68, h * 0.36),
        );
        final arc = Path()
          ..moveTo(w * 0.26, h * 0.22)
          ..quadraticBezierTo(w * 0.62, h * 0.22, w * 0.82, h * 0.62);
        strokeDual(arc);
      case GleamGlyph.cards:
        final back = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.18, h * 0.18, w * 0.44, h * 0.58),
          Radius.circular(s * 0.08),
        );
        final front = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.38, h * 0.26, w * 0.44, h * 0.58),
          Radius.circular(s * 0.08),
        );
        canvas.drawRRect(back, stroke);
        canvas.drawRRect(front, fill);
        canvas.drawRRect(front, stroke);
      case GleamGlyph.backup:
        final vault = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: s * 0.72, height: s * 0.64),
          Radius.circular(s * 0.14),
        );
        canvas.drawRRect(vault, fill);
        canvas.drawRRect(vault, stroke);
        strokeDual(
          Path()
            ..moveTo(c.dx, h * 0.34)
            ..lineTo(c.dx, h * 0.66)
            ..moveTo(w * 0.36, h * 0.54)
            ..lineTo(c.dx, h * 0.66)
            ..lineTo(w * 0.64, h * 0.54),
        );
      case GleamGlyph.playArrow:
        final tri = Path()
          ..moveTo(w * 0.28, h * 0.20)
          ..lineTo(w * 0.82, c.dy)
          ..lineTo(w * 0.28, h * 0.80)
          ..close();
        canvas.drawPath(tri, fill);
        canvas.drawPath(tri, stroke);
      case GleamGlyph.gift:
        final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.18, h * 0.34, w * 0.64, h * 0.50),
          Radius.circular(s * 0.08),
        );
        canvas.drawRRect(box, fill);
        canvas.drawRRect(box, stroke);
        strokeDual(
          Path()
            ..moveTo(c.dx, h * 0.34)
            ..lineTo(c.dx, h * 0.84)
            ..moveTo(w * 0.16, h * 0.44)
            ..lineTo(w * 0.84, h * 0.44),
        );
      case GleamGlyph.crown:
        final cr = Path()
          ..moveTo(w * 0.14, h * 0.76)
          ..lineTo(w * 0.18, h * 0.30)
          ..lineTo(w * 0.38, h * 0.50)
          ..lineTo(c.dx, h * 0.20)
          ..lineTo(w * 0.62, h * 0.50)
          ..lineTo(w * 0.82, h * 0.30)
          ..lineTo(w * 0.86, h * 0.76)
          ..close();
        canvas.drawPath(cr, fill);
        canvas.drawPath(cr, stroke);
      case GleamGlyph.compass:
        canvas.drawCircle(c, s * 0.38, stroke);
        final needle = Path()
          ..moveTo(w * 0.66, h * 0.30)
          ..lineTo(w * 0.56, w * 0.56)
          ..lineTo(w * 0.34, h * 0.70)
          ..lineTo(w * 0.44, h * 0.44)
          ..close();
        canvas.drawPath(needle, fill);
      case GleamGlyph.plus:
        strokeDual(
          Path()
            ..moveTo(c.dx, h * 0.22)
            ..lineTo(c.dx, h * 0.78)
            ..moveTo(w * 0.22, c.dy)
            ..lineTo(w * 0.78, c.dy),
        );
      case GleamGlyph.lock:
        final shackle = Path()
          ..addArc(
            Rect.fromCenter(center: Offset(c.dx, h * 0.38), width: s * 0.42, height: s * 0.42),
            pi,
            pi,
          );
        strokeDual(shackle);
        final body = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.22, h * 0.42, w * 0.56, h * 0.42),
          Radius.circular(s * 0.10),
        );
        canvas.drawRRect(body, fill);
        canvas.drawRRect(body, stroke);
      case GleamGlyph.globe:
        canvas.drawCircle(c, s * 0.38, stroke);
        canvas.drawOval(
          Rect.fromCenter(center: c, width: s * 0.38, height: s * 0.76),
          stroke,
        );
        strokeDual(
          Path()
            ..moveTo(w * 0.14, c.dy)
            ..lineTo(w * 0.86, c.dy),
        );
      case GleamGlyph.refresh:
        final arc = Path()
          ..addArc(Rect.fromCircle(center: c, radius: s * 0.32), -pi * 0.7, pi * 1.45);
        strokeDual(arc);
        strokeDual(
          Path()
            ..moveTo(w * 0.64, h * 0.18)
            ..lineTo(w * 0.82, h * 0.24)
            ..lineTo(w * 0.74, h * 0.42),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _GleamVectorIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.accentColor != accentColor;
}
