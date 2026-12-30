import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/game_mode.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../core/visual_assets.dart';
import '../../view_models/game_view_model.dart';

class _BackdropLayerCache {
  static final Map<String, ui.Picture> _cache = {};

  static void clear() {
    for (final p in _cache.values) {
      p.dispose();
    }
    _cache.clear();
  }

  static ui.Picture getOrRecord({
    required Size size,
    required GameMode mode,
    required BoardThemeId theme,
    required SanctuaryBackdropId backdrop,
    required bool lowFx,
  }) {
    final w = size.width.round();
    final h = size.height.round();
    final backdropImg =
        VisualAssets.instance.backdropSprite(backdrop.assetKey) ??
            VisualAssets.instance.twilightBackdrop;
    final key =
        '$w|$h|${mode.index}|${theme.index}|${backdrop.index}|$lowFx|${identityHashCode(backdropImg)}';
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return hit;
    }

    if (_cache.length >= 16) {
      final oldest = _cache.keys.first;
      _cache.remove(oldest)?.dispose();
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Offset.zero & size);
    _recordStaticBackdrop(
      canvas,
      size,
      mode,
      theme,
      lowFx,
      twilightImg: backdropImg,
    );
    final pic = recorder.endRecording();
    _cache[key] = pic;
    return pic;
  }

  static void _recordStaticBackdrop(
    Canvas canvas,
    Size size,
    GameMode mode,
    BoardThemeId theme,
    bool lowFx, {
    ui.Image? twilightImg,
  }) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    final skyColors = switch (mode) {
      GameMode.classic => const [
          Color(0xFF050A1B),
          Color(0xFF0F2552),
          Color(0xFF1A4375),
          Color(0xFF060C1D),
        ],
      GameMode.blitz => const [
          Color(0xFF150620),
          Color(0xFF47153B),
          Color(0xFF943628),
          Color(0xFF170B14),
        ],
      GameMode.zen => const [
          Color(0xFF082231),
          Color(0xFF154E68),
          Color(0xFF3E8CA4),
          Color(0xFF0B2738),
        ],
      GameMode.excavation => const [
          Color(0xFF0E0819),
          Color(0xFF261638),
          Color(0xFF42222A),
          Color(0xFF0E090E),
        ],
      GameMode.iceDefense => const [
          Color(0xFF050F28),
          Color(0xFF112C62),
          Color(0xFF245292),
          Color(0xFF061129),
        ],
      GameMode.cardMatch => const [
          Color(0xFF130620),
          Color(0xFF2D1048),
          Color(0xFF49175E),
          Color(0xFF0B0414),
        ],
    };

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors,
          stops: const [0.0, 0.34, 0.72, 1.0],
        ).createShader(rect),
    );

    if (twilightImg != null) {
      final srcW = twilightImg.width.toDouble();
      final srcH = twilightImg.height.toDouble();
      final scale = max(w / srcW, h / srcH);
      final drawW = srcW * scale;
      final drawH = srcH * scale;
      final dst = Rect.fromLTWH(
        (w - drawW) * 0.5,
        (h - drawH) * 0.5,
        drawW,
        drawH,
      );
      canvas.drawImageRect(
        twilightImg,
        Rect.fromLTWH(0, 0, srcW, srcH),
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: lowFx ? 0.24 : 0.38),
      );
      // Softly tint with current mode palette without crushing painted sky luminance
      canvas.drawRect(
        rect,
        Paint()..color = skyColors[1].withValues(alpha: 0.16),
      );
    }

    // Subtle cosmic nebula bloom synchronized with equipped BoardThemeId
    final themeAccent = theme.filigreeColor;
    final cloudR = max(16.0, min(w, h) * 0.64);
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.46),
      cloudR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            themeAccent.withValues(alpha: 0.18),
            theme.frameGradient.first.withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(w * 0.5, h * 0.46),
            radius: cloudR,
          ),
        ),
    );

    // Diagonal volumetric god-ray veil (cached once!)
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.12, 0)
        ..lineTo(w * 0.38, 0)
        ..lineTo(w * 0.78, h)
        ..lineTo(w * 0.32, h)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.045),
            Colors.transparent,
          ],
        ).createShader(rect),
    );

    if (mode == GameMode.classic || mode == GameMode.iceDefense) {
      final planetCenter = Offset(w * 0.14, h * 0.60);
      final planetR = max(16.0, w * 0.48);
      canvas.drawCircle(
        planetCenter,
        planetR,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.4, -0.4),
            colors: [
              const Color(0xFF40C4FF).withValues(alpha: 0.12),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: planetCenter, radius: planetR)),
      );
      canvas.drawCircle(
        planetCenter,
        planetR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = const Color(0xFF80D8FF).withValues(alpha: 0.28)
          ..maskFilter =
              lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 5),
      );

      // Astrolabe constellation arcs
      final orbitPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = themeAccent.withValues(alpha: 0.15);
      canvas.drawCircle(
        Offset(w * 0.5, h * 0.48),
        min(w, h) * 0.44,
        orbitPaint,
      );

      if (mode == GameMode.iceDefense) {
        final spirePaint = Paint()
          ..color = const Color(0xFF80D8FF).withValues(alpha: 0.14);
        final spireRimPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = const Color(0xFFE1F5FE).withValues(alpha: 0.22);
        for (var i = 0; i < 6; i++) {
          final sx = w * (0.06 + i * 0.175);
          final spire = Path()
            ..moveTo(sx - 20, h)
            ..lineTo(sx, h * (0.62 + (i % 2) * 0.08))
            ..lineTo(sx + 20, h)
            ..close();
          canvas.drawPath(spire, spirePaint);
          canvas.drawPath(spire, spireRimPaint);
        }
      }
    } else if (mode == GameMode.blitz) {
      final orbR = max(14.0, w * 0.30);
      canvas.drawCircle(
        Offset(w * 0.18, h * 0.55),
        orbR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD180).withValues(alpha: 0.26),
              const Color(0xFFFF6D00).withValues(alpha: 0.08),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: Offset(w * 0.18, h * 0.55), radius: orbR),
          ),
      );
      final river = Path()
        ..moveTo(w * 0.04, h)
        ..quadraticBezierTo(w * 0.24, h * 0.85, w * 0.46, h * 0.78)
        ..lineTo(w * 0.54, h * 0.78)
        ..quadraticBezierTo(w * 0.35, h * 0.88, w * 0.22, h)
        ..close();
      canvas.drawPath(
        river,
        Paint()..color = const Color(0xFFFFAB40).withValues(alpha: 0.22),
      );
    } else if (mode == GameMode.zen) {
      final arcRect = Rect.fromCircle(
        center: Offset(w * 0.22, h * 0.48),
        radius: max(12.0, w * 0.42),
      );
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..maskFilter =
            lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 4);
      const colors = [
        Color(0x36FF8A80),
        Color(0x36FFD180),
        Color(0x36B9F6CA),
        Color(0x3680D8FF),
      ];
      for (var i = 0; i < 4; i++) {
        arcPaint.color = colors[i];
        canvas.drawArc(
            arcRect.deflate(i * 5.2), pi, pi * 0.78, false, arcPaint);
      }
      final templePaint =
          Paint()..color = const Color(0xFF081F2D).withValues(alpha: 0.62);
      canvas.drawRect(
          Rect.fromLTWH(w * 0.04, h * 0.56, w * 0.16, h * 0.24), templePaint);
      canvas.drawRect(
          Rect.fromLTWH(w * 0.06, h * 0.48, w * 0.12, h * 0.08), templePaint);
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.03, h * 0.48)
          ..lineTo(w * 0.12, h * 0.42)
          ..lineTo(w * 0.21, h * 0.48)
          ..close(),
        templePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(w * 0.09, h * 0.58, w * 0.03, h * 0.30),
        Paint()..color = const Color(0xFFB2EBF2).withValues(alpha: 0.26),
      );
    } else if (mode == GameMode.excavation) {
      final stalPaint = Paint()..color = Colors.black.withValues(alpha: 0.48);
      final veinPaint = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.24)
        ..strokeWidth = 1.4;
      for (var i = 0; i < 7; i++) {
        final sx = w * (0.06 + i * 0.145);
        final sh = h * (0.07 + (i % 3) * 0.035);
        canvas.drawPath(
          Path()
            ..moveTo(sx - 15, 0)
            ..lineTo(sx, sh)
            ..lineTo(sx + 15, 0)
            ..close(),
          stalPaint,
        );
        if (i.isEven) {
          canvas.drawLine(Offset(sx - 2, 0), Offset(sx, sh * 0.8), veinPaint);
        }
      }
    } else if (mode == GameMode.cardMatch) {
      final linePaint = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.20)
        ..strokeWidth = 1.2;
      final pts = [
        Offset(w * 0.08, h * 0.18),
        Offset(w * 0.18, h * 0.26),
        Offset(w * 0.12, h * 0.38),
        Offset(w * 0.88, h * 0.22),
        Offset(w * 0.92, h * 0.35),
      ];
      canvas.drawLine(pts[0], pts[1], linePaint);
      canvas.drawLine(pts[1], pts[2], linePaint);
      canvas.drawLine(pts[3], pts[4], linePaint);
      for (final p in pts) {
        canvas.drawCircle(
          p,
          2.2,
          Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.45),
        );
      }
    }

    // Layered depth silhouette ridge: far soft mist mountain + near dark peak ridge
    final farPeaks = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.72)
      ..lineTo(w * 0.20, h * 0.63)
      ..lineTo(w * 0.45, h * 0.74)
      ..lineTo(w * 0.68, h * 0.65)
      ..lineTo(w * 0.90, h * 0.75)
      ..lineTo(w, h * 0.68)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      farPeaks,
      Paint()..color = Colors.black.withValues(alpha: 0.20),
    );

    final nearPeaks = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.79)
      ..lineTo(w * 0.16, h * 0.69)
      ..lineTo(w * 0.31, h * 0.80)
      ..lineTo(w * 0.52, h * 0.73)
      ..lineTo(w * 0.74, h * 0.81)
      ..lineTo(w * 0.89, h * 0.67)
      ..lineTo(w, h * 0.76)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      nearPeaks,
      Paint()..color = Colors.black.withValues(alpha: 0.38),
    );
    canvas.drawPath(
      nearPeaks,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = themeAccent.withValues(alpha: 0.18),
    );
  }
}

class BackdropPainter extends CustomPainter {
  BackdropPainter({required this.vm}) : super(repaint: vm.boardRepaintNotifier);

  static void clearCache() => _BackdropLayerCache.clear();

  final GameViewModel vm;

  static const MaskFilter _blur18 = MaskFilter.blur(BlurStyle.normal, 18);
  static const MaskFilter _blur14 = MaskFilter.blur(BlurStyle.normal, 14);

  final Paint _starPaint = Paint();
  final Paint _auroraPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 24;
  final Paint _zenRingPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _shootingPaint = Paint()
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;
  final Path _auroraPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;

    final mode = vm.engine.mode;
    final lowFx = vm.isLowFxActive;
    final timeSec = vm.settings.reducedMotion ? 0.0 : vm.timeSec;
    final blitzFlameIntensity = mode == GameMode.blitz
        ? ((vm.engine.speedMultiplier - 1) / 9.0).clamp(0.0, 1.0)
        : 0.0;
    final rect = Offset.zero & size;

    // 1. Static cached diorama backdrop (uses preview/active theme & selectable sanctuary backdrop)
    final staticPic = _BackdropLayerCache.getOrRecord(
      size: size,
      mode: mode,
      theme: vm.activeTheme,
      backdrop: vm.activeBackdrop,
      lowFx: lowFx,
    );
    canvas.drawPicture(staticPic);

    // 1a. Hardware GLSL celestial mesh nebula veil (strictly !lowFx on full viewport)
    if (!lowFx) {
      final meshProg = VisualAssets.instance.meshGradientProgram;
      if (meshProg != null) {
        final accent = vm.activeTheme.filigreeColor;
        final frame0 = vm.activeTheme.frameGradient.first;
        final secondary = mode == GameMode.blitz
            ? const Color(0xFFFF6D00)
            : (mode == GameMode.iceDefense
                ? const Color(0xFF40C4FF)
                : const Color(0xFF7C4DFF));
        final deep = mode == GameMode.excavation
            ? const Color(0xFF4E342E)
            : const Color(0xFF0A142E);
        final shader = meshProg.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, timeSec);
        shader.setFloat(3, accent.r);
        shader.setFloat(4, accent.g);
        shader.setFloat(5, accent.b);
        shader.setFloat(6, 0.16);
        shader.setFloat(7, secondary.r);
        shader.setFloat(8, secondary.g);
        shader.setFloat(9, secondary.b);
        shader.setFloat(10, 0.14);
        shader.setFloat(11, frame0.r);
        shader.setFloat(12, frame0.g);
        shader.setFloat(13, frame0.b);
        shader.setFloat(14, 0.10);
        shader.setFloat(15, deep.r);
        shader.setFloat(16, deep.g);
        shader.setFloat(17, deep.b);
        shader.setFloat(18, 0.12);
        shader.setFloat(19, 0.72);
        shader.setFloat(20, 0.03);
        shader.setFloat(21, 1.0);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = shader
            ..blendMode = ui.BlendMode.plus,
        );
      }

      // 1b. Hardware GLSL crystal caustic shimmer overlay (skipped gracefully in lowFx/tests)
      final prog = VisualAssets.instance.causticProgram;
      if (prog != null) {
        final shader = prog.fragmentShader();
        final accent = vm.activeTheme.filigreeColor;
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, timeSec);
        shader.setFloat(
          3,
          vm.engine.feverActiveRemaining > 0 ? 0.85 : 0.42,
        );
        shader.setFloat(4, accent.r);
        shader.setFloat(5, accent.g);
        shader.setFloat(6, accent.b);
        shader.setFloat(7, 1.0);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = shader
            ..blendMode = ui.BlendMode.plus,
        );
      }
    }

    // 2. Dynamic Aurora wave for Classic / Ice (GLSL shader when ready, clean vector fallback)
    if ((mode == GameMode.classic || mode == GameMode.iceDefense) && !lowFx) {
      final auroraProg = VisualAssets.instance.auroraProgram;
      if (auroraProg != null) {
        final shader = auroraProg.fragmentShader();
        final c1 = mode == GameMode.iceDefense
            ? const Color(0xFF40C4FF)
            : const Color(0xFF64FFDA);
        final c2 = mode == GameMode.iceDefense
            ? const Color(0xFF7C4DFF)
            : const Color(0xFF448AFF);
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, timeSec);
        shader.setFloat(3, 0.45);
        shader.setFloat(4, 0.55);
        shader.setFloat(5, c1.r);
        shader.setFloat(6, c1.g);
        shader.setFloat(7, c1.b);
        shader.setFloat(8, c2.r);
        shader.setFloat(9, c2.g);
        shader.setFloat(10, c2.b);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = shader
            ..blendMode = ui.BlendMode.plus,
        );
      } else {
        final w = size.width;
        final h = size.height;
        _auroraPath
          ..reset()
          ..moveTo(0, h * 0.22)
          ..quadraticBezierTo(
            w * 0.35,
            h * (0.12 + 0.03 * sin(timeSec * 0.35)),
            w * 0.72,
            h * 0.25,
          )
          ..quadraticBezierTo(w * 0.9, h * 0.30, w, h * 0.18);
        _auroraPaint
          ..color = (mode == GameMode.iceDefense
                  ? const Color(0xFF40C4FF)
                  : const Color(0xFF64FFDA))
              .withValues(alpha: 0.12)
          ..maskFilter = _blur18;
        canvas.drawPath(_auroraPath, _auroraPaint);
      }
    }

    // 2b. Ice Defense falling frost crystal shader
    if (mode == GameMode.iceDefense && !lowFx) {
      final snowProg = VisualAssets.instance.snowProgram;
      if (snowProg != null) {
        final shader = snowProg.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, timeSec);
        shader.setFloat(3, 0.62);
        shader.setFloat(4, 0.85);
        shader.setFloat(5, 0.52);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = shader
            ..blendMode = ui.BlendMode.screen,
        );
      }
    }

    // 3. Multi-plane parallax stars, bokeh dust, embers, snow, & shooting stars
    _drawParallaxParticles(
      canvas,
      size,
      mode,
      timeSec,
      blitzFlameIntensity,
      lowFx: lowFx,
    );

    // 4. Zen breathing aura ring centered behind board
    if (mode == GameMode.zen) {
      final breath = 0.5 + 0.5 * sin(timeSec * 0.9);
      final ringR =
          max(8.0, min(size.width, size.height) * (0.43 + 0.045 * breath));
      _zenRingPaint
        ..strokeWidth = 6.0 + 4.0 * breath
        ..color = const Color(0xFF80DEEA).withValues(alpha: 0.15 + 0.17 * breath)
        ..maskFilter = lowFx ? null : _blur14;
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        ringR,
        _zenRingPaint,
      );
    }

    // 4b. Fever Surge backdrop radial aura
    if (vm.engine.feverActiveRemaining > 0) {
      final feverR = max(8.0, min(size.width, size.height) * 0.54);
      canvas.drawCircle(
        Offset(size.width * 0.5, size.height * 0.5),
        feverR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD54F).withValues(alpha: 0.24),
              const Color(0xFFEA80FC).withValues(alpha: 0.10),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.5, size.height * 0.5),
              radius: feverR,
            ),
          ),
      );
    }

    // 5. Blitz speed flames GPU fire shader + radial edge vignette
    if (mode == GameMode.blitz && blitzFlameIntensity > 0.01) {
      if (!lowFx && blitzFlameIntensity > 0.05) {
        final fireProg = VisualAssets.instance.fireProgram;
        if (fireProg != null) {
          final shader = fireProg.fragmentShader();
          shader.setFloat(0, size.width);
          shader.setFloat(1, size.height);
          shader.setFloat(2, timeSec);
          shader.setFloat(3, (0.28 + 0.55 * blitzFlameIntensity).clamp(0.0, 1.0));
          shader.setFloat(4, 1.15);
          shader.setFloat(5, 1.0);
          shader.setFloat(6, 0.78);
          shader.setFloat(7, 0.25);
          shader.setFloat(8, 1.0);
          shader.setFloat(9, 0.22);
          shader.setFloat(10, 0.08);
          canvas.drawRect(
            rect,
            Paint()
              ..shader = shader
              ..blendMode = ui.BlendMode.plus,
          );
        }
      }
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: [
              Colors.transparent,
              const Color(0xFFFF6D00)
                  .withValues(alpha: 0.26 * blitzFlameIntensity),
              const Color(0xFFFF1744)
                  .withValues(alpha: 0.36 * blitzFlameIntensity),
            ],
            stops: const [0.55, 0.85, 1.0],
          ).createShader(rect),
      );
    }
  }

  void _drawParallaxParticles(
    Canvas canvas,
    Size size,
    GameMode mode,
    double timeSec,
    double blitzFlameIntensity, {
    required bool lowFx,
  }) {
    final fallDown = mode == GameMode.iceDefense;
    final count = lowFx ? 22 : 46;
    for (var i = 0; i < count; i++) {
      final isBokeh = !lowFx && i >= 38;
      final seedX = ((i * 73 + 19) % 100) / 100.0;
      final seedY = ((i * 41 + 7) % 100) / 100.0;
      final depthScale = isBokeh ? 1.65 : 1.0;
      final speed = (0.012 + (i % 4) * 0.008) *
          depthScale *
          (mode == GameMode.blitz ? (1.0 + blitzFlameIntensity * 1.8) : 1.0);
      final y = fallDown
          ? (seedY + timeSec * speed) % 1.0
          : ((seedY - timeSec * speed) % 1.0 + 1.0) % 1.0;
      final x = (seedX + 0.020 * sin(timeSec * 0.8 + i)) % 1.0;
      final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * sin(timeSec * 2.2 + i * 1.3));
      final r = isBokeh
          ? 3.8 + (i % 3) * 1.4
          : (1.0 + (i % 3) * 0.8) * (mode == GameMode.zen ? 1.25 : 1.0);

      final color = mode == GameMode.blitz
          ? const Color(0xFFFFAB40)
          : (mode == GameMode.cardMatch
              ? const Color(0xFFFFD54F)
              : (mode == GameMode.zen
                  ? const Color(0xFFB2EBF2)
                  : Colors.white));
      _starPaint.color = color.withValues(alpha: isBokeh ? twinkle * 0.18 : twinkle);
      canvas.drawCircle(Offset(x * size.width, y * size.height), r, _starPaint);
    }

    // Occasional shooting star in Classic / Card-Match cosmic skies
    if (!lowFx && (mode == GameMode.classic || mode == GameMode.cardMatch)) {
      final shootCycle = timeSec % 6.5;
      if (shootCycle < 0.75) {
        final t = shootCycle / 0.75;
        final start = Offset(size.width * 0.15, size.height * 0.12);
        final end = Offset(size.width * 0.88, size.height * 0.34);
        final head = Offset.lerp(start, end, t)!;
        final tail = Offset.lerp(start, end, max(0.0, t - 0.18))!;
        if ((head - tail).distanceSquared > 1.0) {
          final alpha = sin(t * pi);
          _shootingPaint.shader = LinearGradient(
            colors: [
              Colors.transparent,
              Colors.white.withValues(alpha: 0.85 * alpha),
            ],
          ).createShader(Rect.fromPoints(tail, head));
          canvas.drawLine(tail, head, _shootingPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BackdropPainter oldDelegate) => false;
}
