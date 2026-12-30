import 'dart:math';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

import '../../../../../domain/engine/campaign_blueprint.dart';
import '../../../../../domain/engine/game_controller.dart';
import '../../../../../domain/engine/match_detector.dart';
import '../../../../../domain/models/game_mode.dart';
import '../../../../../domain/models/gem_type.dart';
import '../../../../../domain/models/grid_coord.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../core/visual_assets.dart';
import '../../view_models/game_view_model.dart';

class _BoardFramePictureCache {
  static final Map<String, ui.Picture> _cache = {};

  static void clear() {
    for (final p in _cache.values) {
      p.dispose();
    }
    _cache.clear();
  }

  static ui.Picture getOrRecord(
    Size size,
    GameMode mode,
    BoardThemeId theme,
    void Function(Canvas, Size, GameMode, BoardThemeId) drawFn,
  ) {
    final key = '${size.width.round()}x${size.height.round()}|${mode.index}|${theme.index}';
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return hit;
    }
    if (_cache.length >= 12) {
      _cache.remove(_cache.keys.first)?.dispose();
    }
    final recorder = ui.PictureRecorder();
    final cullRect = Rect.fromLTWH(-28, -28, size.width + 56, size.height + 56);
    final canvas = Canvas(recorder, cullRect);
    drawFn(canvas, size, mode, theme);
    final pic = recorder.endRecording();
    _cache[key] = pic;
    return pic;
  }
}

/// Static beveled frame + checkerboard grid (only repaints when [mode], [theme], or size changes).
class BoardFrameAndGridPainter extends CustomPainter {
  BoardFrameAndGridPainter({
    required this.mode,
    this.theme = BoardThemeId.cosmicObsidian,
  });

  static void clearCache() => _BoardFramePictureCache.clear();

  final GameMode mode;
  final BoardThemeId theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;
    final cellSize = size.width / 8.0;
    if (!cellSize.isFinite || cellSize <= 0.5) return;
    final pic = _BoardFramePictureCache.getOrRecord(
      size,
      mode,
      theme,
      _recordBoard,
    );
    canvas.drawPicture(pic);
  }

  void _recordBoard(
    Canvas canvas,
    Size size,
    GameMode mode,
    BoardThemeId theme,
  ) {
    final cellSize = size.width / 8.0;
    final boardRect = Offset.zero & size;

    // 1. 2026 Anodized Jewel-Box Bevel Frame outside the 8x8 playfield
    _drawOrnateFrame(canvas, boardRect, mode, theme);

    // 2. Dark high-contrast checkerboard cells with recessed concave gem sockets
    final darkPaint = Paint()..color = theme.cellDark;
    final lightPaint = Paint()..color = theme.cellLight;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = Colors.white.withValues(alpha: 0.055);
    final socketRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = theme.filigreeColor.withValues(alpha: 0.10);

    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final isEven = (r + c) % 2 == 0;
        final cellRect = Rect.fromLTWH(
          c * cellSize,
          r * cellSize,
          cellSize,
          cellSize,
        );
        canvas.drawRect(cellRect, isEven ? darkPaint : lightPaint);
        canvas.drawRect(cellRect.deflate(0.5), strokePaint);

        final socketR = cellSize * 0.37;
        final socketRect =
            Rect.fromCircle(center: cellRect.center, radius: socketR);
        canvas.drawCircle(
          cellRect.center,
          socketR,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.2, -0.25),
              colors: [
                Colors.black.withValues(alpha: 0.24),
                Colors.black.withValues(alpha: 0.10),
              ],
            ).createShader(socketRect),
        );
        canvas.drawCircle(cellRect.center, socketR, socketRingPaint);
      }
    }

    // Recessed inner ambient-occlusion lip along top & left edges
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 7),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.60),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, 7)),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 5, size.height),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.black.withValues(alpha: 0.36),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, 5, size.height)),
    );
  }

  void _drawOrnateFrame(
    Canvas canvas,
    Rect boardRect,
    GameMode mode,
    BoardThemeId theme,
  ) {
    final outerRect = boardRect.inflate(11.0);
    final frameRRect =
        RRect.fromRectAndRadius(outerRect, const Radius.circular(16));

    final metalColors = theme != BoardThemeId.cosmicObsidian
        ? theme.frameGradient
        : switch (mode) {
            GameMode.blitz => const [
                Color(0xFFFFCA28),
                Color(0xFF7B4416),
                Color(0xFFFFAB40),
              ],
            GameMode.iceDefense => const [
                Color(0xFFB3E5FC),
                Color(0xFF1F4578),
                Color(0xFF40C4FF),
              ],
            GameMode.excavation => const [
                Color(0xFFE0D2CC),
                Color(0xFF4E342E),
                Color(0xFFFFB300),
              ],
            _ => theme.frameGradient,
          };

    canvas.drawRRect(
      frameRRect.shift(const Offset(0, 9)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.70)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    canvas.drawRRect(
      frameRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: metalColors,
        ).createShader(outerRect),
    );

    // Outer hairline specular top-left rim highlight
    canvas.drawRRect(
      frameRRect.deflate(0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.08),
          ],
        ).createShader(outerRect),
    );

    // Filigree inner rim pinstripe & subtle bezel ticks
    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect.inflate(6.5), const Radius.circular(11)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = theme.filigreeColor.withValues(alpha: 0.65),
    );

    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;
    final cell = boardRect.width / 8.0;
    for (var i = 1; i < 8; i++) {
      final p = boardRect.left + i * cell;
      canvas.drawLine(
          Offset(p, outerRect.top + 2), Offset(p, outerRect.top + 4.5), tickPaint);
      canvas.drawLine(Offset(p, outerRect.bottom - 4.5),
          Offset(p, outerRect.bottom - 2), tickPaint);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect.inflate(2.5), const Radius.circular(6)),
      Paint()..color = const Color(0xFF060912),
    );

    // Chamfered bronze/gold corner brackets hugging the outer bezel
    final bracketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFD54F).withValues(alpha: 0.72);
    const bLen = 16.0;
    final oL = outerRect.left + 1.5;
    final oT = outerRect.top + 1.5;
    final oR = outerRect.right - 1.5;
    final oB = outerRect.bottom - 1.5;
    canvas.drawPath(
      Path()
        ..moveTo(oL, oT + bLen)
        ..lineTo(oL, oT + 4)
        ..lineTo(oL + 4, oT)
        ..lineTo(oL + bLen, oT)
        ..moveTo(oR - bLen, oT)
        ..lineTo(oR - 4, oT)
        ..lineTo(oR, oT + 4)
        ..lineTo(oR, oT + bLen)
        ..moveTo(oL, oB - bLen)
        ..lineTo(oL, oB - 4)
        ..lineTo(oL + 4, oB)
        ..lineTo(oL + bLen, oB)
        ..moveTo(oR - bLen, oB)
        ..lineTo(oR - 4, oB)
        ..lineTo(oR, oB - 4)
        ..lineTo(oR, oB - bLen),
      bracketPaint,
    );

    // Cardinal gold bridge studs on top, bottom, left, and right midpoints
    final midpoints = [
      Offset(outerRect.center.dx, outerRect.top + 4.2),
      Offset(outerRect.center.dx, outerRect.bottom - 4.2),
      Offset(outerRect.left + 4.2, outerRect.center.dy),
      Offset(outerRect.right - 4.2, outerRect.center.dy),
    ];
    for (final m in midpoints) {
      canvas.drawCircle(m, 3.0, Paint()..color = const Color(0xFF0A0F20));
      canvas.drawCircle(m, 2.0, Paint()..color = const Color(0xFFFFD54F));
      canvas.drawCircle(
        m.translate(-0.5, -0.5),
        0.8,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    // Corner ornamental multi-faceted mini-jewel bezels + theme architectural reliefs
    for (var i = 0; i < 4; i++) {
      final cx = i % 2 == 0 ? outerRect.left + 6.5 : outerRect.right - 6.5;
      final cy = i < 2 ? outerRect.top + 6.5 : outerRect.bottom - 6.5;
      final c = Offset(cx, cy);
      canvas.drawCircle(c, 5.8, Paint()..color = const Color(0xFF0E162B));
      if (theme == BoardThemeId.jadeTemple) {
        canvas.drawCircle(
          c,
          7.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFF64FFDA).withValues(alpha: 0.45),
        );
      } else if (theme == BoardThemeId.pharaohSands) {
        final sx = i % 2 == 0 ? 1.0 : -1.0;
        final sy = i < 2 ? 1.0 : -1.0;
        canvas.drawPath(
          Path()
            ..moveTo(cx + sx * 9, cy)
            ..lineTo(cx, cy + sy * 9)
            ..lineTo(cx - sx * 2, cy - sy * 2)
            ..close(),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFFFFD54F).withValues(alpha: 0.85),
        );
      }
      final diamond = Path()
        ..moveTo(c.dx, c.dy - 4.5)
        ..lineTo(c.dx + 4.5, c.dy)
        ..lineTo(c.dx, c.dy + 4.5)
        ..lineTo(c.dx - 4.5, c.dy)
        ..close();
      canvas.drawPath(diamond, Paint()..color = theme.filigreeColor);
      canvas.drawPath(
        diamond,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.78),
      );
      canvas.drawCircle(
        c,
        1.7,
        Paint()..color = Colors.white.withValues(alpha: 0.94),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BoardFrameAndGridPainter oldDelegate) =>
      oldDelegate.mode != mode || oldDelegate.theme != theme;
}

/// Animated board underlays: selection corner reticle, magnetic drag tether, Fever Surge aura, Danger pulse, hints & Blitz flames.
class BoardHighlightsPainter extends CustomPainter {
  BoardHighlightsPainter({required this.vm})
      : super(repaint: vm.boardRepaintNotifier);

  final GameViewModel vm;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;
    final engine = vm.engine;
    final mode = engine.mode;
    final timeSec = vm.timeSec;
    final lowFx = vm.isLowFxActive;
    final cellSize = size.width / 8.0;
    if (!cellSize.isFinite || cellSize <= 0.5) return;
    final blitzFlameIntensity = mode == GameMode.blitz
        ? ((engine.speedMultiplier - 1) / 9.0).clamp(0.0, 1.0)
        : 0.0;

    // 0. Subtle checkerboard socket pulse on tile landing impact
    if (!lowFx && vm.landingBounces.isNotEmpty) {
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final t = engine.grid[r][c];
          if (t == null) continue;
          final bounce = vm.landingBounces[t.id];
          if (bounce == null) continue;
          final pulse = sin(bounce.progress * pi).clamp(0.0, 1.0);
          if (pulse <= 0.02) continue;
          final cellRect = Rect.fromLTWH(
            c * cellSize + 3,
            r * cellSize + 3,
            cellSize - 6,
            cellSize - 6,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(cellRect, const Radius.circular(8)),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = t.color.highlightColor.withValues(alpha: 0.22 * pulse),
          );
        }
      }
    }

    // 1. Selected tile luminous ring + corner reticle brackets
    final selectedCell = vm.selectedCell;
    if (selectedCell != null) {
      final selRect = Rect.fromLTWH(
        selectedCell.col * cellSize + 2,
        selectedCell.row * cellSize + 2,
        cellSize - 4,
        cellSize - 4,
      );
      final pulse = 0.75 + 0.25 * sin(timeSec * 6.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(selRect, const Radius.circular(9)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = const Color(0xFF40E0FF).withValues(alpha: pulse),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(selRect, const Radius.circular(9)),
        Paint()
          ..color = const Color(0xFF40E0FF).withValues(alpha: 0.16 * pulse),
      );

      final arm = cellSize * 0.19;
      final bracketRect = selRect.inflate(1.6 * sin(timeSec * 6.0));
      final bracketPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.90);
      for (final corner in [
        bracketRect.topLeft,
        bracketRect.topRight,
        bracketRect.bottomRight,
        bracketRect.bottomLeft,
      ]) {
        final sx = corner.dx < bracketRect.center.dx ? 1.0 : -1.0;
        final sy = corner.dy < bracketRect.center.dy ? 1.0 : -1.0;
        canvas.drawLine(corner, corner + Offset(sx * arm, 0), bracketPaint);
        canvas.drawLine(corner, corner + Offset(0, sy * arm), bracketPaint);
      }

      // Valid-neighbor compass micro-rims for orthogonal legal swaps
      if (!engine.isGameOver && !vm.isColumnBusy(selectedCell.col)) {
        final compassPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFF64FFDA).withValues(alpha: 0.45 * pulse);
        for (final delta in const [
          (-1, 0),
          (1, 0),
          (0, -1),
          (0, 1),
        ]) {
          final nr = selectedCell.row + delta.$1;
          final nc = selectedCell.col + delta.$2;
          if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) continue;
          final nb = GridCoord(nr, nc);
          if (MatchDetector.isLegalSwap(engine.grid, selectedCell, nb)) {
            final nbRect = Rect.fromLTWH(
              nc * cellSize + 3.5,
              nr * cellSize + 3.5,
              cellSize - 7,
              cellSize - 7,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(nbRect, const Radius.circular(8)),
              compassPaint,
            );
          }
        }
      }
    }

    // 1z. Subtle magnetic swap tether when dragging a tile toward an adjacent cell
    final dragCoord = vm.dragOriginCoord;
    if (dragCoord != null && vm.dragPreviewOffsetCells.distance > 0.08) {
      final originPt = Offset(
        (dragCoord.col + 0.5) * cellSize,
        (dragCoord.row + 0.5) * cellSize,
      );
      final dragPt = originPt + vm.dragPreviewOffsetCells * cellSize;
      canvas.drawLine(
        originPt,
        dragPt,
        Paint()
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF40E0FF).withValues(alpha: 0.42),
      );
      canvas.drawCircle(
        originPt,
        cellSize * 0.14,
        Paint()..color = const Color(0xFF80F8FF).withValues(alpha: 0.52),
      );
    }

    // 1a. Creation-preview magnetic glow + drag ghost match outline
    if (vm.dragGhostMatchCells.isNotEmpty) {
      final ghostStroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = Colors.white.withValues(alpha: 0.45);
      final ghostFill = Paint()
        ..color = const Color(0xFF80F8FF).withValues(alpha: 0.12);
      for (final g in vm.dragGhostMatchCells) {
        final gr = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            g.col * cellSize + 4,
            g.row * cellSize + 4,
            cellSize - 8,
            cellSize - 8,
          ),
          const Radius.circular(7),
        );
        canvas.drawRRect(gr, ghostFill);
        canvas.drawRRect(gr, ghostStroke);
      }
    }
    if (vm.anticipationCells.isNotEmpty) {
      final glowColor = switch (vm.anticipationSpecial) {
        SpecialType.prismaticOrb || SpecialType.superNova => const Color(0xFFEA80FC),
        SpecialType.crossNova => const Color(0xFF40E0FF),
        _ => const Color(0xFFFFD54F),
      };
      final shimmer = 0.58 + 0.35 * sin(timeSec * 11.0);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = glowColor.withValues(alpha: shimmer);
      final fillPaint = Paint()
        ..color = glowColor.withValues(alpha: 0.18 * shimmer);
      for (final c in vm.anticipationCells) {
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            c.col * cellSize + 3,
            c.row * cellSize + 3,
            cellSize - 6,
            cellSize - 6,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(r, fillPaint);
        canvas.drawRRect(r, ringPaint);
      }
      if (vm.anticipationSpecial != SpecialType.none) {
        final focal = vm.anticipationCells.first;
        final pipCenter = Offset(
          (focal.col + 0.82) * cellSize,
          (focal.row + 0.18) * cellSize,
        );
        canvas.drawCircle(
          pipCenter,
          max(5.0, cellSize * 0.14),
          Paint()..color = glowColor,
        );
        canvas.drawCircle(
          pipCenter,
          max(2.5, cellSize * 0.065),
          Paint()..color = Colors.white,
        );
      }
    }

    // 1b. Armed booster board pulse + rotating Kenney crosshair targeting reticle
    if (vm.armedBooster != null) {
      final isHammer = vm.armedBooster == BoosterType.hammer;
      final boosterColor = isHammer
          ? const Color(0xFFFF7043)
          : const Color(0xFFEA80FC);
      final alpha = 0.34 + 0.24 * sin(timeSec * 8.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).inflate(4),
          const Radius.circular(11),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..color = boosterColor.withValues(alpha: alpha),
      );

      final target =
          vm.hoveredBoosterCell ?? vm.selectedCell ?? const GridCoord(3, 3);
      if (target.isValid) {
        final targetCenter = Offset(
          (target.col + 0.5) * cellSize,
          (target.row + 0.5) * cellSize,
        );
        final targetRect = Rect.fromLTWH(
          target.col * cellSize + 2,
          target.row * cellSize + 2,
          cellSize - 4,
          cellSize - 4,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(targetRect, const Radius.circular(9)),
          Paint()..color = boosterColor.withValues(alpha: 0.22),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(targetRect, const Radius.circular(9)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = boosterColor.withValues(alpha: 0.92),
        );

        final crosshair = VisualAssets.instance.scifiCrosshair;
        if (crosshair != null) {
          final reticleSize = cellSize * (1.28 + 0.08 * sin(timeSec * 7.0));
          canvas.save();
          canvas.translate(targetCenter.dx, targetCenter.dy);
          canvas.rotate(timeSec * 1.4);
          canvas.drawImageRect(
            crosshair,
            Rect.fromLTWH(
              0,
              0,
              crosshair.width.toDouble(),
              crosshair.height.toDouble(),
            ),
            Rect.fromCenter(
              center: Offset.zero,
              width: reticleSize,
              height: reticleSize,
            ),
            Paint()
              ..filterQuality = FilterQuality.medium
              ..colorFilter = ColorFilter.mode(
                boosterColor.withValues(alpha: 0.95),
                BlendMode.srcATop,
              ),
          );
          canvas.restore();
        }
      }
    }

    // 2. Idle Assist subtle ambient shimmer
    final hintMove = vm.hintMove;
    final idleHintMove = vm.idleHintMove;
    if (idleHintMove != null && hintMove == null) {
      final shimmer = 0.35 + 0.35 * sin(timeSec * 4.5);
      for (final coord in [idleHintMove.a, idleHintMove.b]) {
        final rRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            coord.col * cellSize + 3,
            coord.row * cellSize + 3,
            cellSize - 6,
            cellSize - 6,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(
          rRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = Colors.white.withValues(alpha: shimmer),
        );
      }
    }

    // 3. Active Hint pulsing rings (cyan when move forges a special)
    if (hintMove != null) {
      _drawHintOverlay(
        canvas,
        hintMove,
        cellSize,
        timeSec,
        createsSpecial: vm.hintCreatesSpecial,
      );
    }

    // 4. Prismatic Resonance Collar, Overdrive Plasma Perimeter & Fever Surge Aura
    final cascadeHeat = ((vm.activeCascadePeak - 1) / 3.0).clamp(0.0, 1.0);
    if (engine.supportsResonanceOverdrive &&
        (engine.resonanceCharge > 0.5 || engine.isOverdriveActive)) {
      final resOuter = RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(7.5),
        const Radius.circular(14),
      );
      if (engine.isOverdriveActive) {
        final hue = (timeSec * 190) % 360;
        final odColorA = HSVColor.fromAHSV(0.92, hue, 0.88, 1.0).toColor();
        final odColorB =
            HSVColor.fromAHSV(0.92, (hue + 115) % 360, 0.90, 1.0).toColor();
        canvas.drawRRect(
          resOuter,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6.2
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [odColorA, const Color(0xFFFFEA00), odColorB],
            ).createShader(resOuter.outerRect)
            ..maskFilter =
                lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawRRect(
          resOuter.deflate(2.0),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = Colors.white.withValues(alpha: 0.88),
        );
      } else {
        final ratio = (engine.resonanceCharge / 100.0).clamp(0.0, 1.0);
        final collarMetric = (Path()..addRRect(resOuter)).computeMetrics();
        for (final m in collarMetric) {
          final filled = m.extractPath(0, m.length * ratio);
          canvas.drawPath(
            filled,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 3.2
              ..color = Color.lerp(
                const Color(0xFF40E0FF),
                const Color(0xFFFFD54F),
                ratio,
              )!
                  .withValues(alpha: 0.86),
          );
          break;
        }
      }
    }

    // 4b. Relic Chute Row-7 Extraction Beacons on Sunken Relic stages
    if (engine.isCampaignStage &&
        engine.campaignObjectiveKind == CampaignObjectiveKind.relicExcavation) {
      final pulse = 0.55 + 0.45 * sin(timeSec * 5.2);
      for (var c = 0; c < 8; c++) {
        var colHasRelic = false;
        for (var r = 0; r < 8; r++) {
          if (engine.grid[r][c]?.kind == CellKind.relic) {
            colHasRelic = true;
            break;
          }
        }
        if (!colHasRelic) continue;
        final cx = (c + 0.5) * cellSize;
        final by = size.height - 4.0;
        final arrow = Path()
          ..moveTo(cx - cellSize * 0.16, by - cellSize * 0.13)
          ..lineTo(cx + cellSize * 0.16, by - cellSize * 0.13)
          ..lineTo(cx, by + 2.0)
          ..close();
        canvas.drawPath(
          arrow,
          Paint()
            ..color = const Color(0xFFFFD54F).withValues(alpha: 0.85 * pulse),
        );
      }
    }

    if (engine.feverActiveRemaining > 0) {
      final hue = (timeSec * 140) % 360;
      final feverColor = HSVColor.fromAHSV(0.82, hue, 0.85, 1.0).toColor();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).inflate(6),
          const Radius.circular(13),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..color = feverColor
          ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 7),
      );
    } else if (cascadeHeat > 0.05 || vm.flowStreak >= 2) {
      final heatLevel = max(
        cascadeHeat,
        ((vm.flowStreak - 1) / 4.0).clamp(0.0, 1.0),
      );
      final heatColor = Color.lerp(
        const Color(0xFF40E0FF),
        const Color(0xFFFFD54F),
        heatLevel,
      )!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).inflate(5.5),
          const Radius.circular(13),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 + 2.0 * heatLevel
          ..color = heatColor.withValues(alpha: 0.45 + 0.35 * heatLevel),
      );
      // Illuminated corner flare brackets during combos/flow
      final arcLen = cellSize * (0.6 + 0.45 * heatLevel);
      final cornerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.52 * heatLevel);
      for (final corner in [
        const Offset(-6, -6),
        Offset(size.width + 6, -6),
        Offset(-6, size.height + 6),
        Offset(size.width + 6, size.height + 6),
      ]) {
        final sx = corner.dx < size.width / 2 ? 1.0 : -1.0;
        final sy = corner.dy < size.height / 2 ? 1.0 : -1.0;
        canvas.drawLine(corner, corner + Offset(sx * arcLen, 0), cornerPaint);
        canvas.drawLine(corner, corner + Offset(0, sy * arcLen), cornerPaint);
      }
    }

    // 5. Blitz Mode border flames
    if (mode == GameMode.blitz && blitzFlameIntensity > 0.05) {
      _drawBorderFlames(canvas, size, blitzFlameIntensity, timeSec,
          lowFx: lowFx);
    }

    // 5b. Stage-Clear Specular Sweep Curtain
    if (vm.stageTransitionPause > 0) {
      final prog = (1.0 - vm.stageTransitionPause / 0.8).clamp(0.0, 1.0);
      final sweepX = -size.width * 0.4 + prog * size.width * 1.8;
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      final sweepRect = Rect.fromLTWH(sweepX, 0, size.width * 0.38, size.height);
      canvas.drawRect(
        sweepRect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            colors: [
              Colors.transparent,
              const Color(0xFFFFD54F).withValues(alpha: 0.35),
              Colors.white.withValues(alpha: 0.48),
              Colors.transparent,
            ],
          ).createShader(sweepRect),
      );
      canvas.restore();
    }

    // 6. Danger State Edge Pulse
    final isTimeCritical =
        (mode == GameMode.blitz || mode == GameMode.excavation) &&
            engine.remainingSeconds > 0 &&
            engine.remainingSeconds < 10.0;
    final isClutch = isTimeCritical && engine.remainingSeconds < 5.0;
    final isIceCritical =
        mode == GameMode.iceDefense && engine.iceWarningCountdown > 0;
    final isLastMove = mode == GameMode.classic &&
        engine.validMovesCached == 1 &&
        !engine.isGameOver;
    if (isTimeCritical || isIceCritical || isLastMove) {
      final pulseSpeed = isClutch ? 12.0 : 7.5;
      final baseAlpha = isClutch ? 0.40 : 0.25;
      final pulse = baseAlpha + 0.30 * (0.5 + 0.5 * sin(timeSec * pulseSpeed));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).inflate(5),
          const Radius.circular(12),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isClutch ? 5.5 : 4.5
          ..color = const Color(0xFFFF1744).withValues(alpha: pulse)
          ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
  }

  void _drawHintOverlay(
    Canvas canvas,
    MovePair move,
    double cellSize,
    double timeSec, {
    bool createsSpecial = false,
  }) {
    final pulse = 0.65 + 0.35 * sin(timeSec * 7.0);
    final ringColor =
        createsSpecial ? const Color(0xFF40E0FF) : const Color(0xFFFFD54F);
    for (final coord in [move.a, move.b]) {
      final rect = Rect.fromLTWH(
        coord.col * cellSize + 2,
        coord.row * cellSize + 2,
        cellSize - 4,
        cellSize - 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = createsSpecial ? 3.6 : 3.2
          ..color = ringColor.withValues(alpha: pulse),
      );
    }

    final centerA = Offset(
      (move.a.col + 0.5) * cellSize,
      (move.a.row + 0.5) * cellSize,
    );
    final centerB = Offset(
      (move.b.col + 0.5) * cellSize,
      (move.b.row + 0.5) * cellSize,
    );
    final mid = (centerA + centerB) * 0.5;
    if (createsSpecial) {
      canvas.save();
      canvas.translate(mid.dx, mid.dy);
      canvas.rotate(timeSec * 1.8);
      final sr = cellSize * 0.36;
      final star = Path()
        ..moveTo(0, -sr)
        ..lineTo(sr * 0.28, -sr * 0.28)
        ..lineTo(sr, 0)
        ..lineTo(sr * 0.28, sr * 0.28)
        ..lineTo(0, sr)
        ..lineTo(-sr * 0.28, sr * 0.28)
        ..lineTo(-sr, 0)
        ..lineTo(-sr * 0.28, -sr * 0.28)
        ..close();
      canvas.drawPath(
        star,
        Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.42 * pulse),
      );
      canvas.restore();
    }
    final dir = centerB - centerA;
    final angle = atan2(dir.dy, dir.dx);
    final wobble = 3.5 * sin(timeSec * 8.0);

    for (final sign in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(mid.dx, mid.dy);
      canvas.rotate(angle + (sign < 0 ? pi : 0));
      canvas.translate(-cellSize * 0.14 + wobble, 0);
      final tri = Path()
        ..moveTo(cellSize * 0.12, 0)
        ..lineTo(-cellSize * 0.08, -cellSize * 0.11)
        ..lineTo(-cellSize * 0.08, cellSize * 0.11)
        ..close();
      canvas.drawPath(
        tri,
        Paint()
          ..color = createsSpecial
              ? const Color(0xFF40E0FF)
              : const Color(0xFFFFEA00),
      );
      canvas.drawPath(
        tri,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white,
      );
      canvas.restore();
    }
  }

  void _drawBorderFlames(
    Canvas canvas,
    Size size,
    double intensity,
    double timeSec, {
    bool lowFx = false,
  }) {
    final borderRect = Offset.zero & size;
    final flicker = 0.65 + 0.35 * sin(timeSec * 16.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(borderRect.inflate(6), const Radius.circular(12)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0 * intensity
        ..color =
            const Color(0xFFFF6D00).withValues(alpha: 0.72 * intensity * flicker)
        ..maskFilter = lowFx ? null : const MaskFilter.blur(BlurStyle.normal, 8),
    );
  }

  @override
  bool shouldRepaint(covariant BoardHighlightsPainter oldDelegate) =>
      oldDelegate.vm != vm;
}

/// Mode-specific board overlays: Excavation Depth Line & continuous Ice-Column sheaths.
class BoardOverlayEffectsPainter extends CustomPainter {
  BoardOverlayEffectsPainter({required this.vm})
      : super(repaint: vm.boardRepaintNotifier);

  final GameViewModel vm;

  static double _cachedDepthCellSize = -1;
  static TextPainter? _cachedDepthTp;
  static double _cachedSkullRadius = -1;
  static TextPainter? _cachedSkullTp;

  static TextPainter _getDepthPainter(double cellSize) {
    if (_cachedDepthTp == null || (_cachedDepthCellSize - cellSize).abs() > 0.5) {
      _cachedDepthCellSize = cellSize;
      _cachedDepthTp = TextPainter(
        text: TextSpan(
          text: 'DEPTH LINE',
          style: TextStyle(
            fontSize: max(9.0, cellSize * 0.23),
            fontWeight: FontWeight.w900,
            letterSpacing: 1.1,
            color: const Color(0xFFE0F7FA),
            shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    return _cachedDepthTp!;
  }

  static TextPainter _getSkullPainter(double radius) {
    if (_cachedSkullTp == null || (_cachedSkullRadius - radius).abs() > 0.5) {
      _cachedSkullRadius = radius;
      _cachedSkullTp = TextPainter(
        text: TextSpan(
          text: '☠',
          style: TextStyle(fontSize: radius * 1.15, color: Colors.white),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    return _cachedSkullTp!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;
    final engine = vm.engine;
    final mode = engine.mode;
    final timeSec = vm.timeSec;
    final cellSize = size.width / 8.0;
    if (!cellSize.isFinite || cellSize <= 0.5) return;

    // 1. Excavation glowing Depth Line
    if (mode == GameMode.excavation) {
      final y = (GameEngine.depthLineRow + 1) * cellSize;
      final glow = 0.72 + 0.28 * sin(timeSec * 4.5);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = const Color(0xFF40E0FF).withValues(alpha: 0.48 * glow)
          ..strokeWidth = 7.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = const Color(0xFFE0F7FA).withValues(alpha: 0.94 * glow)
          ..strokeWidth = 2.0,
      );

      final tp = _getDepthPainter(cellSize);
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width / 2, y),
          width: tp.width + 16,
          height: tp.height + 6,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(badgeRect, Paint()..color = const Color(0xE6081D2E));
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF40E0FF),
      );
      tp.paint(
          canvas, Offset(size.width / 2 - tp.width / 2, y - tp.height / 2));
    }

    // 2. Ice-Column Defense continuous frost sheaths, crystalline veins & skull warning
    if (mode == GameMode.iceDefense) {
      for (var c = 0; c < 8; c++) {
        final hRows = engine.iceHeight[c];
        final progress =
            hRows < 8 ? engine.iceProgress[c].clamp(0.0, 1.0) : 0.0;
        final continuousRows = (hRows + progress).clamp(0.0, 8.0);
        if (continuousRows <= 0.03) continue;

        final totalHeight = continuousRows * cellSize;
        final topY = size.height - totalHeight;
        final colRect = Rect.fromLTWH(
          c * cellSize + 1.5,
          topY,
          cellSize - 3.0,
          totalHeight,
        );

        final isCritical = hRows >= 8;
        final pulse = isCritical ? (0.55 + 0.45 * sin(timeSec * 10.0)) : 1.0;

        canvas.drawRRect(
          RRect.fromRectAndRadius(colRect, const Radius.circular(7)),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFB3E5FC)
                    .withValues(alpha: (hRows == 0 ? 0.30 : 0.50) * pulse),
                const Color(0xFF00B0FF)
                    .withValues(alpha: (hRows == 0 ? 0.22 : 0.38) * pulse),
              ],
            ).createShader(colRect),
        );

        if (hRows > 0) {
          final shimProg =
              vm.isLowFxActive ? null : VisualAssets.instance.shimmerProgram;
          if (shimProg != null && hRows >= 5) {
            final shShader = shimProg.fragmentShader()
              ..setFloat(0, colRect.width)
              ..setFloat(1, colRect.height)
              ..setFloat(2, timeSec * 1.4 + c * 0.4)
              ..setFloat(3, 0.78)
              ..setFloat(4, 1.35)
              ..setFloat(5, 0.72)
              ..setFloat(6, 0.94)
              ..setFloat(7, 1.0)
              ..setFloat(8, 0.42);
            canvas.save();
            canvas.clipRRect(
              RRect.fromRectAndRadius(colRect, const Radius.circular(7)),
            );
            canvas.translate(colRect.left, colRect.top);
            canvas.drawRect(
              Offset.zero & colRect.size,
              Paint()
                ..shader = shShader
                ..blendMode = BlendMode.plus,
            );
            canvas.restore();
          }

          final crackPaint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.15
            ..color = Colors.white.withValues(alpha: 0.48 * pulse);
          for (var k = 0; k < hRows; k++) {
            final cy = size.height - (k + 0.5) * cellSize;
            canvas.drawLine(
              Offset(colRect.left + 4, cy - 6),
              Offset(colRect.center.dx, cy + 2),
              crackPaint,
            );
            canvas.drawLine(
              Offset(colRect.center.dx, cy + 2),
              Offset(colRect.right - 5, cy - 4),
              crackPaint,
            );
          }

          canvas.drawRRect(
            RRect.fromRectAndRadius(colRect, const Radius.circular(7)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0
              ..color = const Color(0xFFE1F5FE).withValues(alpha: 0.82 * pulse),
          );

          final cap = Path()..moveTo(colRect.left, topY + 6);
          const segs = 4;
          final segW = colRect.width / segs;
          for (var i = 0; i < segs; i++) {
            cap.lineTo(colRect.left + segW * (i + 0.5), topY - 5);
            cap.lineTo(colRect.left + segW * (i + 1), topY + 6);
          }
          canvas.drawPath(
            cap,
            Paint()
              ..color = const Color(0xFFB3E5FC).withValues(alpha: 0.88 * pulse)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0,
          );
        }

        if (isCritical && engine.iceWarningCountdown >= 0) {
          final skullCenter =
              Offset((c + 0.5) * cellSize, topY + cellSize * 0.42);
          final r = cellSize * 0.34;
          canvas.drawCircle(
            skullCenter,
            r,
            Paint()..color = const Color(0xE6B71C1C),
          );
          final frac = (engine.iceWarningCountdown / 6.0).clamp(0.0, 1.0);
          canvas.drawArc(
            Rect.fromCircle(center: skullCenter, radius: r),
            -pi / 2,
            2 * pi * frac,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.0
              ..color = const Color(0xFFFFD54F),
          );
          final skullTp = _getSkullPainter(r);
          skullTp.paint(
            canvas,
            Offset(
              skullCenter.dx - skullTp.width / 2,
              skullCenter.dy - skullTp.height / 2,
            ),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BoardOverlayEffectsPainter oldDelegate) =>
      oldDelegate.vm != vm;
}
