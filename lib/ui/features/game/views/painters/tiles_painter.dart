import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../../domain/algorithms/glint_choreographer.dart';
import '../../../../../domain/models/gem_type.dart';
import '../../../../../domain/models/grid_coord.dart';
import '../../view_models/game_view_model.dart';
import 'gem_painter.dart';

class TilesPainter extends CustomPainter {
  TilesPainter({required this.vm}) : super(repaint: vm.boardRepaintNotifier);

  final GameViewModel vm;

  static final List<GridCoord> _coords = List<GridCoord>.generate(
    64,
    (idx) => GridCoord(idx ~/ 8, idx % 8),
    growable: false,
  );

  final Set<GridCoord> _hiddenSwapCells = <GridCoord>{};
  final Set<GridCoord> _flashWhiteCells = <GridCoord>{};
  final Map<GridCoord, Tile> _flashSilhouettes = <GridCoord, Tile>{};
  final Map<GridCoord, Tile> _pendingChainGhosts = <GridCoord, Tile>{};

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width <= 1.0 || size.height <= 1.0) return;
    final cellSize = size.width / 8.0;
    if (!cellSize.isFinite || cellSize <= 0.5) return;

    final grid = vm.engine.grid;
    final timeSec = vm.timeSec;
    final lowFx = vm.isLowFxActive;
    final swaps = vm.activeSwaps;
    final flashes = vm.activeFlashes;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // 1. Gather active swap cells (only when swaps active)
    _hiddenSwapCells.clear();
    if (swaps.isNotEmpty) {
      for (final swap in swaps) {
        _hiddenSwapCells.add(swap.a);
        _hiddenSwapCells.add(swap.b);
      }
    }

    // 2. Gather hit-stop white flashes & pending chain ghosts (only when flashes active)
    _flashWhiteCells.clear();
    _flashSilhouettes.clear();
    _pendingChainGhosts.clear();
    if (flashes.isNotEmpty) {
      for (final f in flashes) {
        if (f.inHitStop) {
          _flashWhiteCells.addAll(f.cells);
          _flashSilhouettes.addAll(f.waves[0].tileSnapshots);
          for (var k = 1; k < f.waves.length; k++) {
            for (final entry in f.waves[k].tileSnapshots.entries) {
              if (!_flashWhiteCells.contains(entry.key)) {
                _pendingChainGhosts[entry.key] = entry.value;
              }
            }
          }
        } else {
          for (var k = f.waveIndex; k < f.waves.length; k++) {
            _pendingChainGhosts.addAll(f.waves[k].tileSnapshots);
          }
        }
      }
    }

    // 3. Draw stationary, falling, bouncing, and flashing grid tiles
    for (var r = 0; r < 8; r++) {
      final rowOffset = r * 8;
      for (var c = 0; c < 8; c++) {
        final coord = _coords[rowOffset + c];
        if (_hiddenSwapCells.isNotEmpty && _hiddenSwapCells.contains(coord)) {
          continue;
        }

        final isFlashWhite =
            _flashWhiteCells.isNotEmpty && _flashWhiteCells.contains(coord);
        final Tile? tile = isFlashWhite
            ? (_flashSilhouettes[coord] ??
                grid[r][c] ??
                _pendingChainGhosts[coord])
            : (grid[r][c] ??
                (_pendingChainGhosts.isNotEmpty
                    ? _pendingChainGhosts[coord]
                    : null));
        if (tile == null) continue;

        final fall = vm.fallingTiles[tile.id];
        final drawRow = fall != null ? fall.currentRow : r.toDouble();

        var dx = (c + 0.5) * cellSize;
        var dy = (drawRow + 0.5) * cellSize;
        var scaleX = 1.0;
        var scaleY = 1.0;

        // Drag preview follow offset + lift
        final isDragTarget = vm.dragOriginCoord == coord && fall == null;
        if (isDragTarget) {
          dx += vm.dragPreviewOffsetCells.dx * cellSize;
          dy += vm.dragPreviewOffsetCells.dy * cellSize;
          scaleX = 1.09;
          scaleY = 1.09;
        } else if (vm.selectedCell == coord && fall == null) {
          scaleX = 1.08;
          scaleY = 1.08;
        }

        // Radial neighbor recoil impulse when stationary
        if (fall == null) {
          final recoil = vm.recoilImpulses[coord];
          if (recoil != null) {
            dx += recoil.offsetCells.dx * cellSize;
            dy += recoil.offsetCells.dy * cellSize;
          }
        }

        // Decoupled bottom-anchored landing squash-and-stretch
        final bounce = vm.landingBounces[tile.id];
        if (bounce != null && fall == null) {
          final squashAmp = min(0.28, bounce.impactSpeed / 48.0);
          final squash = sin(bounce.progress * pi) * squashAmp;
          scaleX *= (1.0 + squash * 0.85);
          scaleY *= (1.0 - squash);
          // Anchor bottom edge onto cell floor while squashing
          dy += (1.0 - scaleY) * cellSize * 0.36;
        }

        // Newly forged Special pop-in spring (never behind flash ghosts)
        if (!isFlashWhite && !_pendingChainGhosts.containsKey(coord)) {
          final popRem = vm.spawnPopTimers[tile.id];
          if (popRem != null && popRem > 0) {
            final t = (1.0 - popRem / 0.22).clamp(0.0, 1.0);
            final popScale = 0.25 + 0.75 * Curves.easeOutBack.transform(t);
            scaleX *= popScale;
            scaleY *= popScale;
          }
        }

        final glintBoost = GlintChoreographer.glintBoostAt(
              r,
              c,
              timeSec,
              activeHint: vm.hintMove,
              idleHint: vm.idleHintMove,
            ) +
            (vm.engine.feverActiveRemaining > 0 && !vm.settings.reducedMotion
                ? 0.22
                : 0.0);

        GemRenderer.drawTile(
          canvas,
          tile: tile,
          center: Offset(dx, dy),
          cellSize: cellSize,
          timeSec: timeSec,
          scaleX: scaleX,
          scaleY: scaleY,
          whiteFlash: isFlashWhite,
          glintBoost: isDragTarget ? 0.55 : glintBoost,
          skin: vm.activeSkin,
          colorblindRunes: vm.settings.colorblindRunes,
          lowFx: lowFx,
        );
      }
    }

    // 4. Draw active swap pairs with parabolic depth lift, color ribbon trail & subtle bank tilt
    for (final swap in vm.activeSwaps) {
      final rawT = swap.reverting
          ? Curves.easeOutBack.transform(swap.t)
          : Curves.easeOutCubic.transform(swap.t);

      final startA = Offset(
        (swap.a.col + 0.5) * cellSize,
        (swap.a.row + 0.5) * cellSize,
      );
      final startB = Offset(
        (swap.b.col + 0.5) * cellSize,
        (swap.b.row + 0.5) * cellSize,
      );

      final posA = swap.reverting
          ? Offset.lerp(startB, startA, rawT)!
          : Offset.lerp(startA, startB, rawT)!;
      final posB = swap.reverting
          ? Offset.lerp(startA, startB, rawT)!
          : Offset.lerp(startB, startA, rawT)!;

      final arcLift = sin(swap.t * pi);
      final scaleB = 1.0 - 0.06 * arcLift;
      final scaleA = 1.0 + 0.14 * arcLift;
      final dirSign = swap.a.col <= swap.b.col && swap.a.row <= swap.b.row
          ? 1.0
          : -1.0;
      final bankTiltRad = 0.14 * arcLift * dirSign;

      if (!lowFx && arcLift > 0.06 && !swap.reverting) {
        final tailA = Offset.lerp(startA, posA, 0.25)!;
        final tailB = Offset.lerp(startB, posB, 0.25)!;
        canvas.drawLine(
          tailB,
          posB,
          Paint()
            ..blendMode = BlendMode.plus
            ..strokeCap = StrokeCap.round
            ..strokeWidth = cellSize * 0.22 * arcLift
            ..color =
                swap.tileB.color.primaryColor.withValues(alpha: 0.34 * arcLift),
        );
        canvas.drawLine(
          tailA,
          posA,
          Paint()
            ..blendMode = BlendMode.plus
            ..strokeCap = StrokeCap.round
            ..strokeWidth = cellSize * 0.28 * arcLift
            ..color =
                swap.tileA.color.primaryColor.withValues(alpha: 0.48 * arcLift),
        );
      }

      // Secondary tile passes subtly behind with counter-tilt
      canvas.save();
      canvas.translate(posB.dx, posB.dy);
      if (bankTiltRad.abs() > 0.005) {
        canvas.rotate(-bankTiltRad * 0.55);
      }
      GemRenderer.drawTile(
        canvas,
        tile: swap.tileB,
        center: Offset.zero,
        cellSize: cellSize,
        timeSec: timeSec,
        scale: scaleB,
        skin: vm.activeSkin,
        colorblindRunes: vm.settings.colorblindRunes,
        lowFx: lowFx,
      );
      canvas.restore();

      if (!lowFx && arcLift > 0.08) {
        canvas.drawOval(
          Rect.fromCenter(
            center: posA + Offset(0, cellSize * 0.18 * arcLift),
            width: cellSize * 0.64,
            height: cellSize * 0.22,
          ),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.28 * arcLift)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }

      // Primary tile swaps cleanly in front with subtle bank tilt
      canvas.save();
      canvas.translate(posA.dx, posA.dy);
      if (bankTiltRad.abs() > 0.005) {
        canvas.rotate(bankTiltRad);
      }
      GemRenderer.drawTile(
        canvas,
        tile: swap.tileA,
        center: Offset.zero,
        cellSize: cellSize,
        timeSec: timeSec,
        scale: scaleA,
        glintBoost: 0.35 * arcLift,
        skin: vm.activeSkin,
        colorblindRunes: vm.settings.colorblindRunes,
        lowFx: lowFx,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TilesPainter oldDelegate) => oldDelegate.vm != vm;
}
