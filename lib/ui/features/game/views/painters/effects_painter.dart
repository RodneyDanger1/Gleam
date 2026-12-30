import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/grid_coord.dart';
import '../../../../core/visual_assets.dart';
import '../../view_models/game_view_model.dart';

class CrystalShardParticle {
  CrystalShardParticle({
    required this.xCells,
    required this.yCells,
    required this.vxCells,
    required this.vyCells,
    required this.sizeCellFrac,
    required this.rotation,
    required this.vRot,
    required this.color,
    required this.maxLife,
  });

  double xCells;
  double yCells;
  double vxCells;
  double vyCells;
  final double sizeCellFrac;
  double rotation;
  final double vRot;
  final Color color;
  final double maxLife;
  double life = 0.0;

  bool get isAlive => life < maxLife;
}

class ShockwaveRing {
  ShockwaveRing({
    required this.centerCell,
    required this.maxRadiusCells,
    required this.color,
    this.duration = 0.42,
  });

  final Offset centerCell;
  final double maxRadiusCells;
  final Color color;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

class BeamFlash {
  BeamFlash({
    required this.centerCell,
    required this.rowSpan,
    required this.colSpan,
    required this.color,
    this.duration = 0.34,
  });

  final Offset centerCell; // in grid coords (col+0.5, row+0.5)
  final int rowSpan;
  final int colSpan;
  final Color color;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

class LightningFlash {
  LightningFlash({
    required this.originCell,
    required this.targetCells,
    required this.color,
    this.duration = 0.38,
  });

  final Offset originCell;
  final List<Offset> targetCells;
  final Color color;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

class ShaderRippleEffect {
  ShaderRippleEffect({
    required this.centerNorm,
    required this.color,
    this.strength = 0.75,
    this.duration = 0.48,
  });

  final Offset centerNorm;
  final Color color;
  final double strength;
  final double duration;
  double age = 0.0;

  double get progress => (age / duration).clamp(0.0, 1.0);
  bool get isAlive => age < duration;
}

class ForgeWisp {
  ForgeWisp({
    required this.startCell,
    required this.endCell,
    required this.color,
    this.duration = 0.28,
  });

  final Offset startCell;
  final Offset endCell;
  final Color color;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

class ActiveSeekerFlight {
  ActiveSeekerFlight({
    required this.startCell,
    required this.endCell,
    required this.color,
    this.duration = 0.36,
  });

  final Offset startCell;
  final Offset endCell;
  final Color color;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

enum ParticleSpriteKind {
  crystal,
  flare,
  star,
  starBurst,
  magic,
  spark,
  trace,
  smoke,
}

/// Zero-allocation 280-slot particle pool supporting Kenney additive sprites
/// and VfxThemeId styles without per-frame GC allocation.
class ParticlePool {
  static const int capacity = 280;

  final List<bool> active = List<bool>.filled(capacity, false);
  final List<double> x = List<double>.filled(capacity, 0.0);
  final List<double> y = List<double>.filled(capacity, 0.0);
  final List<double> vx = List<double>.filled(capacity, 0.0);
  final List<double> vy = List<double>.filled(capacity, 0.0);
  final List<double> sizeFrac = List<double>.filled(capacity, 0.12);
  final List<double> rotation = List<double>.filled(capacity, 0.0);
  final List<double> vRot = List<double>.filled(capacity, 0.0);
  final List<double> life = List<double>.filled(capacity, 0.0);
  final List<double> maxLife = List<double>.filled(capacity, 0.45);
  final List<double> gravity = List<double>.filled(capacity, 11.0);
  final List<Color> color =
      List<Color>.filled(capacity, const Color(0xFFFFFFFF));
  final List<ParticleSpriteKind> kind =
      List<ParticleSpriteKind>.filled(capacity, ParticleSpriteKind.crystal);
  final List<bool> additive = List<bool>.filled(capacity, false);

  int _cursor = 0;

  void clear() {
    active.fillRange(0, capacity, false);
  }

  void spawn({
    required double xCells,
    required double yCells,
    required double vxCells,
    required double vyCells,
    required double sizeCellFrac,
    required double rotationRad,
    required double vRotRad,
    required Color tint,
    required double lifeSec,
    double gravityCells = 10.0,
    ParticleSpriteKind spriteKind = ParticleSpriteKind.flare,
    bool isAdditive = true,
  }) {
    final idx = _cursor;
    _cursor = (_cursor + 1) % capacity;
    active[idx] = true;
    x[idx] = xCells;
    y[idx] = yCells;
    vx[idx] = vxCells;
    vy[idx] = vyCells;
    sizeFrac[idx] = sizeCellFrac;
    rotation[idx] = rotationRad;
    vRot[idx] = vRotRad;
    color[idx] = tint;
    life[idx] = 0.0;
    maxLife[idx] = lifeSec > 0.05 ? lifeSec : 0.05;
    gravity[idx] = gravityCells;
    kind[idx] = spriteKind;
    additive[idx] = isAdditive;
  }

  void tick(double dt) {
    for (var i = 0; i < capacity; i++) {
      if (!active[i]) continue;
      final nextLife = life[i] + dt;
      if (nextLife >= maxLife[i]) {
        active[i] = false;
        continue;
      }
      life[i] = nextLife;
      vy[i] += gravity[i] * dt;
      x[i] += vx[i] * dt;
      y[i] += vy[i] * dt;
      rotation[i] += vRot[i] * dt;
    }
  }
}

class FloatingScorePopup {
  FloatingScorePopup({
    required this.posCell,
    required this.text,
    required this.color,
    required this.isBig,
    this.dxJitterCells = 0.0,
    this.duration = 0.95,
  });

  final Offset posCell;
  final String text;
  final Color color;
  final bool isBig;
  final double dxJitterCells;
  final double duration;
  double age = 0.0;

  bool get isAlive => age < duration;
}

class _PopupPainterPair {
  _PopupPainterPair({required this.outline, required this.fill});
  final TextPainter outline;
  final TextPainter fill;
}

class EffectsPainter extends CustomPainter {
  EffectsPainter({
    required this.vm,
  }) : super(repaint: vm.boardRepaintNotifier);

  final GameViewModel vm;

  static final Map<String, _PopupPainterPair> _popupCache = {};
  static const MaskFilter _blur9 = MaskFilter.blur(BlurStyle.normal, 9);
  static const MaskFilter _blur5 = MaskFilter.blur(BlurStyle.normal, 5);
  static const MaskFilter _blur4 = MaskFilter.blur(BlurStyle.normal, 4);

  // Pre-allocated paints & paths to eliminate inner-loop GC allocations
  final Paint _beamPaint = Paint()..blendMode = BlendMode.plus;
  final Paint _corePaint = Paint()..blendMode = BlendMode.plus;
  final Paint _waveBlurPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke;
  final Paint _waveInnerPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _waveOuterPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final Paint _arcGlowPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0;
  final Paint _arcBoltPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.1;
  final Paint _arcForkPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final Paint _arcStarPaint = Paint()..blendMode = BlendMode.plus;
  final Paint _shardFillPaint = Paint();
  final Paint _shardDarkPaint = Paint();
  final Paint _shardStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.85;
  final Paint _handLinePaint = Paint()
    ..strokeWidth = 6.0
    ..strokeCap = StrokeCap.round;
  final Paint _handGlowPaint = Paint();
  final Paint _handRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Paint _spriteBurstPaint = Paint()
    ..blendMode = BlendMode.plus
    ..filterQuality = FilterQuality.medium;
  final Paint _spriteAlphaPaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _wispPaint = Paint()
    ..blendMode = BlendMode.plus
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _wispHeadPaint = Paint()..blendMode = BlendMode.plus;
  final Path _arcPath = Path();
  final Path _shardLitPath = Path();
  final Path _shardShadePath = Path();
  final Path _shardOutlinePath = Path();
  final Path _wispPath = Path();
  final Path _gauntletPath = Path();

  static String _particleSpriteKeyFor(ParticleSpriteKind kind) =>
      switch (kind) {
        ParticleSpriteKind.crystal => 'light_01',
        ParticleSpriteKind.flare => 'flare_01',
        ParticleSpriteKind.star => 'star_04',
        ParticleSpriteKind.starBurst => 'star_08',
        ParticleSpriteKind.magic => 'magic_02',
        ParticleSpriteKind.spark => 'spark_03',
        ParticleSpriteKind.trace => 'trace_01',
        ParticleSpriteKind.smoke => 'smoke_04',
      };

  static Offset _quadBezier(Offset a, Offset ctrl, Offset b, double t) {
    final inv = 1.0 - t;
    return Offset(
      inv * inv * a.dx + 2.0 * inv * t * ctrl.dx + t * t * b.dx,
      inv * inv * a.dy + 2.0 * inv * t * ctrl.dy + t * t * b.dy,
    );
  }

  static void clearCache() {
    for (final pair in _popupCache.values) {
      pair.outline.dispose();
      pair.fill.dispose();
    }
    _popupCache.clear();
  }

  static _PopupPainterPair _getCachedPopupPainters(
    String text,
    double fontSize,
    Color color,
    double alpha,
  ) {
    final quantizedSize = (fontSize * 2).round() / 2.0;
    final alphaBucket = (alpha.clamp(0.125, 1.0) * 8).round();
    final quantizedAlpha = alphaBucket / 8.0;
    final key = '$text|$quantizedSize|${color.toARGB32()}|$alphaBucket';
    final cached = _popupCache.remove(key);
    if (cached != null) {
      _popupCache[key] = cached;
      return cached;
    }

    if (_popupCache.length >= 128) {
      final evicted = _popupCache.remove(_popupCache.keys.first);
      evicted?.outline.dispose();
      evicted?.fill.dispose();
    }

    final outline = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: quantizedSize,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..color = Colors.black.withValues(alpha: 0.88 * quantizedAlpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final fill = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: quantizedSize,
          fontWeight: FontWeight.w900,
          color: color.withValues(alpha: quantizedAlpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final pair = _PopupPainterPair(outline: outline, fill: fill);
    _popupCache[key] = pair;
    return pair;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;
    final cs = size.width / 8.0;
    if (!cs.isFinite || cs <= 0.5) return;

    final lowFx = vm.isLowFxActive;
    final beams = vm.beams;
    final shockwaves = vm.shockwaves;
    final lightnings = vm.lightnings;
    final shards = vm.shards;
    final pool = vm.particlePool;
    final wisps = vm.forgeWisps;
    final popups = vm.popups;
    final timeSec = vm.timeSec;
    final flareImg = VisualAssets.instance.particleSprite('flare_01');

    ({Offset aPx, Offset bPx})? onboardingPair;
    final MovePair? m = vm.onboardingMove;
    if (m != null) {
      onboardingPair = (
        aPx: Offset((m.a.col + 0.5) * cs, (m.a.row + 0.5) * cs),
        bPx: Offset((m.b.col + 0.5) * cs, (m.b.row + 0.5) * cs),
      );
    }

    // 1. Cross-Nova / Super-Nova energy beams with additive luminance + origin flash
    for (final beam in beams) {
      final dur = beam.duration > 0 ? beam.duration : 0.01;
      final t = (beam.age / dur).clamp(0.0, 1.0);
      final alpha = 1.0 - Curves.easeIn.transform(t);
      final thickness = cs * (0.72 * (1.0 - 0.5 * t));
      final cx = beam.centerCell.dx * cs;
      final cy = beam.centerCell.dy * cs;

      _beamPaint
        ..color = beam.color.withValues(alpha: 0.76 * alpha)
        ..maskFilter = lowFx ? null : _blur9;
      _corePaint.color = Colors.white.withValues(alpha: 0.94 * alpha);

      final hHeight = beam.rowSpan * thickness;
      final vWidth = beam.colSpan * thickness;

      canvas.drawRect(
        Rect.fromLTWH(0, cy - hHeight / 2, size.width, hHeight),
        _beamPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, cy - hHeight * 0.22, size.width, hHeight * 0.44),
        _corePaint,
      );

      canvas.drawRect(
        Rect.fromLTWH(cx - vWidth / 2, 0, vWidth, size.height),
        _beamPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - vWidth * 0.22, 0, vWidth * 0.44, size.height),
        _corePaint,
      );

      if (t < 0.4) {
        final burstAlpha = (1.0 - t / 0.4) * 0.85;
        _corePaint.color = Colors.white.withValues(alpha: burstAlpha);
        canvas.drawCircle(
          Offset(cx, cy),
          cs * (0.65 + t * 0.8),
          _corePaint,
        );
      }
    }

    // 1.5. Forge convergence Bezier wisps toward newly spawned Special tiles
    for (final wisp in wisps) {
      final dur = wisp.duration > 0 ? wisp.duration : 0.01;
      final t = (wisp.age / dur).clamp(0.0, 1.0);
      final u = Curves.easeInOutCubic.transform(t);
      final uTail = max(0.0, u - 0.34);
      final start = wisp.startCell * cs;
      final end = wisp.endCell * cs;
      final dx = end.dx - start.dx;
      final dy = end.dy - start.dy;
      final ctrl = Offset(
        (start.dx + end.dx) * 0.5 - dy * 0.28,
        (start.dy + end.dy) * 0.5 + dx * 0.28 - cs * 0.35,
      );

      _wispPath.reset();
      const segs = 6;
      for (var i = 0; i <= segs; i++) {
        final p = _quadBezier(start, ctrl, end, uTail + (u - uTail) * (i / segs));
        if (i == 0) {
          _wispPath.moveTo(p.dx, p.dy);
        } else {
          _wispPath.lineTo(p.dx, p.dy);
        }
      }
      final alpha = (sin(t * pi)).clamp(0.15, 1.0);
      _wispPaint
        ..color = wisp.color.withValues(alpha: 0.78 * alpha)
        ..strokeWidth = cs * 0.11 * (1.0 - 0.45 * t)
        ..maskFilter = lowFx ? null : _blur4;
      canvas.drawPath(_wispPath, _wispPaint);

      final head = _quadBezier(start, ctrl, end, u);
      _wispHeadPaint.color = Colors.white.withValues(alpha: 0.92 * alpha);
      canvas.drawCircle(head, cs * 0.09, _wispHeadPaint);
    }

    // 1.6. Homing Prism Seeker & Overdrive Curved Bezier Projectiles
    final seekerSprite = VisualAssets.instance.prismSeekerSprite;
    for (final flight in vm.seekerFlights) {
      final dur = flight.duration > 0 ? flight.duration : 0.01;
      final t = (flight.age / dur).clamp(0.0, 1.0);
      final u = Curves.easeInOutCubic.transform(t);
      final uTail = max(0.0, u - 0.42);
      final start = flight.startCell * cs;
      final end = flight.endCell * cs;
      final dx = end.dx - start.dx;
      final dy = end.dy - start.dy;
      final ctrl = Offset(
        (start.dx + end.dx) * 0.5 - dy * 0.34,
        (start.dy + end.dy) * 0.5 + dx * 0.34 - cs * 0.55,
      );

      _wispPath.reset();
      const segs = 8;
      for (var i = 0; i <= segs; i++) {
        final p =
            _quadBezier(start, ctrl, end, uTail + (u - uTail) * (i / segs));
        if (i == 0) {
          _wispPath.moveTo(p.dx, p.dy);
        } else {
          _wispPath.lineTo(p.dx, p.dy);
        }
      }
      final alpha = (1.0 - max(0.0, t - 0.82) / 0.18).clamp(0.1, 1.0);
      _wispPaint
        ..color = flight.color.withValues(alpha: 0.88 * alpha)
        ..strokeWidth = cs * 0.22 * (1.0 - 0.3 * t)
        ..maskFilter = lowFx ? null : _blur4;
      canvas.drawPath(_wispPath, _wispPaint);

      _wispPaint
        ..color = Colors.white.withValues(alpha: 0.94 * alpha)
        ..strokeWidth = cs * 0.09
        ..maskFilter = null;
      canvas.drawPath(_wispPath, _wispPaint);

      final head = _quadBezier(start, ctrl, end, u);
      final prevHead = _quadBezier(start, ctrl, end, max(0.0, u - 0.04));
      final heading = atan2(head.dy - prevHead.dy, head.dx - prevHead.dx) + pi / 2;

      canvas.save();
      canvas.translate(head.dx, head.dy);
      canvas.rotate(heading);
      if (seekerSprite != null) {
        final sz = cs * 0.82;
        _spriteAlphaPaint.colorFilter = ColorFilter.mode(
          Colors.white.withValues(alpha: alpha),
          BlendMode.modulate,
        );
        canvas.drawImageRect(
          seekerSprite,
          Rect.fromLTWH(
            0,
            0,
            seekerSprite.width.toDouble(),
            seekerSprite.height.toDouble(),
          ),
          Rect.fromCenter(center: Offset.zero, width: sz, height: sz),
          _spriteAlphaPaint,
        );
      } else {
        _wispHeadPaint.color = const Color(0xFFFFE082).withValues(alpha: alpha);
        canvas.drawCircle(Offset.zero, cs * 0.20, _wispHeadPaint);
        _wispHeadPaint.color = Colors.white.withValues(alpha: alpha);
        canvas.drawCircle(Offset.zero, cs * 0.11, _wispHeadPaint);
      }
      canvas.restore();
    }

    // 2. Shockwave ripples
    for (final wave in shockwaves) {
      final dur = wave.duration > 0 ? wave.duration : 0.01;
      final t = (wave.age / dur).clamp(0.0, 1.0);
      final center = Offset(wave.centerCell.dx * cs, wave.centerCell.dy * cs);
      final radius =
          max(0.5, wave.maxRadiusCells * cs * Curves.easeOut.transform(t));
      final alpha = 1.0 - t;
      _waveBlurPaint
        ..strokeWidth = 6.5 * (1.0 - 0.6 * t)
        ..color = wave.color.withValues(alpha: 0.85 * alpha)
        ..maskFilter = lowFx ? null : _blur5;
      _waveInnerPaint.color = Colors.white.withValues(alpha: 0.84 * alpha);
      _waveOuterPaint.color = wave.color.withValues(alpha: 0.36 * alpha);

      canvas.drawCircle(center, radius, _waveBlurPaint);
      canvas.drawCircle(center, radius * 0.86, _waveInnerPaint);
      if (!lowFx) {
        canvas.drawCircle(center, radius * 1.12, _waveOuterPaint);
      }
    }

    // 3. Prismatic Orb crackling quadratic-Bezier lightning arcs + flare_01 impact bursts
    final rng = Random((timeSec * 28).floor());
    for (final arc in lightnings) {
      final dur = arc.duration > 0 ? arc.duration : 0.01;
      final t = (arc.age / dur).clamp(0.0, 1.0);
      final alpha = 1.0 - t;
      final origin = Offset(arc.originCell.dx * cs, arc.originCell.dy * cs);
      _arcGlowPaint
        ..color = arc.color.withValues(alpha: 0.80 * alpha)
        ..maskFilter = lowFx ? null : _blur5;
      _arcBoltPaint.color = Colors.white.withValues(alpha: 0.96 * alpha);
      _arcForkPaint.color = Colors.white.withValues(alpha: 0.68 * alpha);
      _arcStarPaint.color = Colors.white.withValues(alpha: 0.85 * alpha);

      if (flareImg != null) {
        _spriteBurstPaint.colorFilter = ColorFilter.mode(
          arc.color.withValues(alpha: 0.88 * alpha),
          BlendMode.modulate,
        );
        final flareSz = cs * (0.95 + 0.35 * sin(t * pi));
        canvas.drawImageRect(
          flareImg,
          Rect.fromLTWH(
            0,
            0,
            flareImg.width.toDouble(),
            flareImg.height.toDouble(),
          ),
          Rect.fromCenter(center: origin, width: flareSz, height: flareSz),
          _spriteBurstPaint,
        );
      }

      for (final targetCell in arc.targetCells) {
        final target = Offset(targetCell.dx * cs, targetCell.dy * cs);
        _arcPath
          ..reset()
          ..moveTo(origin.dx, origin.dy);
        const steps = 4;
        Offset prev = origin;
        Offset? forkStart;
        for (var i = 1; i < steps; i++) {
          final frac = i / steps;
          final base = Offset.lerp(origin, target, frac)!;
          final jitter = Offset(
            (rng.nextDouble() - 0.5) * cs * 0.38,
            (rng.nextDouble() - 0.5) * cs * 0.38,
          );
          final pt = base + jitter;
          final ctrl = Offset.lerp(prev, pt, 0.5)! +
              Offset(
                (rng.nextDouble() - 0.5) * cs * 0.18,
                (rng.nextDouble() - 0.5) * cs * 0.18,
              );
          _arcPath.quadraticBezierTo(ctrl.dx, ctrl.dy, pt.dx, pt.dy);
          prev = pt;
          if (i == 2) forkStart = pt;
        }
        final endCtrl = Offset.lerp(prev, target, 0.5)! +
            Offset(
              (rng.nextDouble() - 0.5) * cs * 0.14,
              (rng.nextDouble() - 0.5) * cs * 0.14,
            );
        _arcPath.quadraticBezierTo(endCtrl.dx, endCtrl.dy, target.dx, target.dy);
        canvas.drawPath(_arcPath, _arcGlowPaint);
        canvas.drawPath(_arcPath, _arcBoltPaint);

        if (flareImg != null) {
          _spriteBurstPaint.colorFilter = ColorFilter.mode(
            Colors.white.withValues(alpha: 0.90 * alpha),
            BlendMode.modulate,
          );
          final impactSz = cs * (0.58 * (1.0 - t * 0.4));
          canvas.drawImageRect(
            flareImg,
            Rect.fromLTWH(
              0,
              0,
              flareImg.width.toDouble(),
              flareImg.height.toDouble(),
            ),
            Rect.fromCenter(center: target, width: impactSz, height: impactSz),
            _spriteBurstPaint,
          );
        } else {
          canvas.drawCircle(
              target, cs * 0.14 * (1.0 - t * 0.5), _arcStarPaint);
        }

        if (forkStart != null && !lowFx) {
          final forkEnd = forkStart +
              Offset(
                (rng.nextDouble() - 0.5) * cs * 0.65,
                (rng.nextDouble() - 0.5) * cs * 0.65,
              );
          canvas.drawLine(forkStart, forkEnd, _arcForkPaint);
        }
      }
    }

    // 4. Dual-tone faceted shattering crystal fragments (zero per-shard allocations)
    for (final s in shards) {
      final maxL = s.maxLife > 0 ? s.maxLife : 0.01;
      final t = (s.life / maxL).clamp(0.0, 1.0);
      final alpha = 1.0 - Curves.easeIn.transform(t);
      final sz = max(2.2, s.sizeCellFrac * cs);
      canvas.save();
      canvas.translate(s.xCells * cs, s.yCells * cs);
      canvas.rotate(s.rotation);

      // Lit crown half
      _shardLitPath
        ..reset()
        ..moveTo(0, -sz)
        ..lineTo(sz * 0.85, 0)
        ..lineTo(0, sz * 0.92)
        ..close();
      _shardFillPaint.color =
          Color.lerp(s.color, Colors.white, 0.32)!.withValues(alpha: alpha);
      canvas.drawPath(_shardLitPath, _shardFillPaint);

      // Shaded pavilion half
      _shardShadePath
        ..reset()
        ..moveTo(0, -sz)
        ..lineTo(0, sz * 0.92)
        ..lineTo(-sz * 0.78, sz * 0.25)
        ..close();
      _shardDarkPaint.color =
          Color.lerp(s.color, Colors.black, 0.25)!.withValues(alpha: alpha);
      canvas.drawPath(_shardShadePath, _shardDarkPaint);

      if (!lowFx) {
        _shardOutlinePath
          ..reset()
          ..moveTo(0, -sz)
          ..lineTo(sz * 0.85, 0)
          ..lineTo(0, sz * 0.92)
          ..lineTo(-sz * 0.78, sz * 0.25)
          ..close();
        _shardStrokePaint.color =
            Colors.white.withValues(alpha: 0.78 * alpha);
        canvas.drawPath(_shardOutlinePath, _shardStrokePaint);
      }
      canvas.restore();
    }

    // 4.5. Zero-GC 280-slot ParticlePool (Kenney additive sprites + crisp vector fallback)
    for (var i = 0; i < ParticlePool.capacity; i++) {
      if (!pool.active[i]) continue;
      final maxL = pool.maxLife[i] > 0 ? pool.maxLife[i] : 0.01;
      final t = (pool.life[i] / maxL).clamp(0.0, 1.0);
      final alpha = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;

      final pKind = pool.kind[i];
      if (lowFx &&
          (pKind == ParticleSpriteKind.smoke ||
              pKind == ParticleSpriteKind.trace)) {
        continue;
      }

      final sz = max(3.0, pool.sizeFrac[i] * cs * (1.0 - 0.22 * t));
      final px = pool.x[i] * cs;
      final py = pool.y[i] * cs;
      final sprite =
          VisualAssets.instance.particleSprite(_particleSpriteKeyFor(pKind));

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(pool.rotation[i]);
      if (sprite != null) {
        final dstSz = sz * 2.15;
        final dst = Rect.fromCenter(
          center: Offset.zero,
          width: dstSz,
          height: dstSz,
        );
        final src = Rect.fromLTWH(
          0,
          0,
          sprite.width.toDouble(),
          sprite.height.toDouble(),
        );
        final pPaint = pool.additive[i] ? _spriteBurstPaint : _spriteAlphaPaint;
        pPaint.colorFilter = ColorFilter.mode(
          pool.color[i].withValues(alpha: alpha),
          BlendMode.modulate,
        );
        canvas.drawImageRect(sprite, src, dst, pPaint);
      } else {
        if (pool.additive[i]) {
          _corePaint.color = pool.color[i].withValues(alpha: 0.90 * alpha);
          canvas.drawCircle(Offset.zero, sz * 0.62, _corePaint);
        } else {
          _shardFillPaint.color = pool.color[i].withValues(alpha: alpha);
          _shardLitPath
            ..reset()
            ..moveTo(0, -sz)
            ..lineTo(sz * 0.72, 0)
            ..lineTo(0, sz)
            ..lineTo(-sz * 0.72, 0)
            ..close();
          canvas.drawPath(_shardLitPath, _shardFillPaint);
        }
      }
      canvas.restore();
    }

    // 5. Floating Score Popups (easeOutBack jump + dxJitterCells + quantized TextPainter cache)
    for (final p in popups) {
      final dur = p.duration > 0 ? p.duration : 0.01;
      final t = (p.age / dur).clamp(0.0, 1.0);
      final alpha = t < 0.7 ? 1.0 : (1.0 - (t - 0.7) / 0.3);
      if (alpha <= 0.05) continue;
      final popCurve = Curves.easeOutBack.transform(min(1.0, t * 2.8));
      final scale = 0.62 + 0.38 * popCurve;
      final dy = -Curves.easeOut.transform(t) * cs * 1.25;
      final dx = p.dxJitterCells * cs * Curves.easeOut.transform(t);
      final fontSize = p.isBig ? max(18.0, cs * 0.48) : max(14.0, cs * 0.36);

      final cached = _getCachedPopupPainters(p.text, fontSize, p.color, alpha);
      final cx = p.posCell.dx * cs + dx;
      final cy = p.posCell.dy * cs + dy;

      canvas.save();
      canvas.translate(cx, cy);
      if ((scale - 1.0).abs() > 0.01) {
        canvas.scale(scale, scale);
      }
      final offset = Offset(-cached.fill.width / 2, -cached.fill.height / 2);
      cached.outline.paint(canvas, offset);
      cached.fill.paint(canvas, offset);
      canvas.restore();
    }

    // 6. Onboarding animated pointer (Kenney cursor_hand / crisp vector gauntlet fallback)
    if (onboardingPair != null) {
      final t = (timeSec * 0.9) % 1.0;
      final slide = Curves.easeInOut.transform(t < 0.7 ? t / 0.7 : 1.0);
      final handPos = Offset.lerp(
        onboardingPair.aPx,
        onboardingPair.bPx,
        slide,
      )!;
      final handAlpha =
          (t < 0.8 ? 0.92 : (1.0 - (t - 0.8) / 0.2) * 0.92).clamp(0.1, 1.0);

      _handLinePaint.color =
          const Color(0xFFFFD54F).withValues(alpha: 0.48 * handAlpha);
      canvas.drawLine(onboardingPair.aPx, onboardingPair.bPx, _handLinePaint);

      _handGlowPaint
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.35 * handAlpha)
        ..maskFilter = lowFx ? null : _blur4;
      canvas.drawCircle(handPos, cs * 0.28, _handGlowPaint);

      _handRingPaint.color = Colors.white.withValues(alpha: handAlpha);
      canvas.drawCircle(handPos, cs * 0.16, _handRingPaint);

      final handSprite = VisualAssets.instance.kenneySprite('cursor_hand');
      if (handSprite != null) {
        final hs = max(22.0, cs * 0.62);
        _spriteAlphaPaint.colorFilter = ColorFilter.mode(
          Colors.white.withValues(alpha: handAlpha),
          BlendMode.modulate,
        );
        canvas.drawImageRect(
          handSprite,
          Rect.fromLTWH(
            0,
            0,
            handSprite.width.toDouble(),
            handSprite.height.toDouble(),
          ),
          Rect.fromLTWH(handPos.dx - hs * 0.22, handPos.dy - hs * 0.12, hs, hs),
          _spriteAlphaPaint,
        );
      } else {
        final gs = max(14.0, cs * 0.38);
        _gauntletPath
          ..reset()
          ..moveTo(handPos.dx, handPos.dy)
          ..lineTo(handPos.dx + gs * 0.18, handPos.dy + gs * 0.95)
          ..lineTo(handPos.dx + gs * 0.42, handPos.dy + gs * 0.72)
          ..lineTo(handPos.dx + gs * 0.72, handPos.dy + gs * 0.98)
          ..lineTo(handPos.dx + gs * 0.88, handPos.dy + gs * 0.82)
          ..lineTo(handPos.dx + gs * 0.56, handPos.dy + gs * 0.56)
          ..lineTo(handPos.dx + gs * 0.86, handPos.dy + gs * 0.44)
          ..close();
        _shardDarkPaint.color =
            const Color(0xFF0A0F1F).withValues(alpha: 0.85 * handAlpha);
        canvas.drawPath(_gauntletPath.shift(const Offset(1.5, 2.0)), _shardDarkPaint);
        _shardFillPaint.color =
            const Color(0xFFFFF8E1).withValues(alpha: handAlpha);
        canvas.drawPath(_gauntletPath, _shardFillPaint);
        _shardStrokePaint.color =
            const Color(0xFFFFB300).withValues(alpha: handAlpha);
        canvas.drawPath(_gauntletPath, _shardStrokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant EffectsPainter oldDelegate) =>
      oldDelegate.vm != vm;
}
