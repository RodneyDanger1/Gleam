import 'dart:math';
import 'dart:ui' show Offset;

import '../models/grid_coord.dart';

class SwipeResolution {
  const SwipeResolution({
    this.triggeredTarget,
    this.previewOffsetCells = Offset.zero,
  });

  final GridCoord? triggeredTarget;
  final Offset previewOffsetCells;
}

/// Resolves finger/mouse drag vectors with directional hysteresis so curved thumb
/// swipes lock cleanly onto cardinal axes and preview smoothly before committing.
class SwipeIntentResolver {
  static const double commitThresholdFrac = 0.25;
  static const double minCommitPx = 7.0;
  static const double previewMaxFrac = 0.30;
  static const double axisHysteresisRatio = 1.25;
  static const double flickVelocityPxPerSec = 420.0;
  static const double minFlickFrac = 0.12;
  static const double minFlickPx = 4.5;

  static SwipeResolution evaluateDrag({
    required GridCoord origin,
    required Offset deltaPx,
    double cellSize = 42.0,
    Offset velocityPxPerSec = Offset.zero,
  }) {
    final dx = deltaPx.dx;
    final dy = deltaPx.dy;
    final absX = dx.abs();
    final absY = dy.abs();

    if (cellSize <= 0) return const SwipeResolution();

    final baseThresholdPx = max(minCommitPx, cellSize * commitThresholdFrac);
    final double alignedVel;
    if (absX >= absY) {
      alignedVel = dx >= 0 ? velocityPxPerSec.dx : -velocityPxPerSec.dx;
    } else {
      alignedVel = dy >= 0 ? velocityPxPerSec.dy : -velocityPxPerSec.dy;
    }
    final isFlick = alignedVel >= flickVelocityPxPerSec;
    final thresholdPx = isFlick
        ? min(baseThresholdPx, max(minFlickPx, cellSize * minFlickFrac))
        : baseThresholdPx;

    final primary = max(absX, absY);
    final secondary = min(absX, absY);

    // Smoothly clamp preview offset along the dominant cardinal axis (45 deg tie-breaks horizontal)
    Offset preview = Offset.zero;
    if (absX == 0 && absY == 0) {
      preview = Offset.zero;
    } else if (absX >= absY) {
      final clamped = (dx / cellSize).clamp(-previewMaxFrac, previewMaxFrac);
      preview = Offset(clamped, 0);
    } else {
      final clamped = (dy / cellSize).clamp(-previewMaxFrac, previewMaxFrac);
      preview = Offset(0, clamped);
    }

    if (primary >= thresholdPx &&
        (secondary < cellSize * 0.08 ||
            primary >= secondary * axisHysteresisRatio)) {
      final int dr;
      final int dc;
      if (absX >= absY) {
        dr = 0;
        dc = dx > 0 ? 1 : -1;
      } else {
        dr = dy > 0 ? 1 : -1;
        dc = 0;
      }
      final target = GridCoord(origin.row + dr, origin.col + dc);
      return SwipeResolution(
        triggeredTarget: target.isValid ? target : null,
        previewOffsetCells: preview,
      );
    }

    return SwipeResolution(previewOffsetCells: preview);
  }
}
