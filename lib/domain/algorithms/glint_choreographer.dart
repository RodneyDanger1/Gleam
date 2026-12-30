import 'dart:math';

import '../models/grid_coord.dart';

/// Choreographs subtle diagonal light-glint waves across stationary crystals
/// and emphasizes active hint / idle-assist tiles without visual clutter.
class GlintChoreographer {
  /// Returns an extra glint intensity [0.0..1.0] for cell [(row, col)] at [timeSec].
  static double glintBoostAt(
    int row,
    int col,
    double timeSec, {
    MovePair? activeHint,
    MovePair? idleHint,
  }) {
    final coord = GridCoord(row, col);

    if (activeHint != null &&
        (activeHint.a == coord || activeHint.b == coord)) {
      return 0.65 + 0.35 * sin(timeSec * 7.5);
    }
    if (idleHint != null && (idleHint.a == coord || idleHint.b == coord)) {
      return 0.45 + 0.35 * sin(timeSec * 5.0);
    }

    // Traveling diagonal shimmer wave every ~4.5 seconds
    final cycle = timeSec % 4.5;
    if (cycle < 1.2) {
      final waveDiag = cycle * 12.5; // Sweeps across diagonals 0..15
      final cellDiag = (row + col).toDouble();
      final dist = (cellDiag - waveDiag).abs();
      if (dist < 1.4) {
        return (1.0 - dist / 1.4) * 0.55;
      }
    }
    return 0.0;
  }
}
