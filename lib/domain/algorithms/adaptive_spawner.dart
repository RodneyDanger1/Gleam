import 'dart:math';

import '../engine/board_generator.dart';
import '../models/gem_type.dart';

/// Chooses refill gem colors intelligently to maintain healthy move density
/// (avoiding sudden 1-move deadlocks and runaway accidental 3-matches on spawn).
class AdaptiveSpawnerAlgorithm {
  static bool _isMatchableGem(Tile? t) =>
      t != null && t.isGem && !t.isPrismatic;

  static GemColor pickBalancedColor(
    List<List<Tile?>> grid, {
    required int targetRow,
    required int col,
    required Random random,
    required bool preventInstantMatch,
    int? validMovesCount,
    int droughtTurns = 0,
    int speedMultiplier = 1,
    int colorCount = 7,
    bool clutchAssist = false,
    GemColor? priorityObjectiveColor,
  }) {
    final palette = BoardGenerator.paletteForCount(colorCount);
    final counts = <GemColor, int>{for (final c in palette) c: 0};
    final validMovesNow =
        validMovesCount ?? BoardGenerator.findAllValidMoves(grid).length;

    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final t = grid[r][c];
        if (_isMatchableGem(t) && counts.containsKey(t!.color)) {
          counts[t.color] = (counts[t.color] ?? 0) + 1;
        }
      }
    }

    final forbidden = <GemColor>{};
    if (preventInstantMatch) {
      // Avoid immediate vertical 3-in-a-row (downward, upward, split)
      if (targetRow + 2 < 8) {
        final t1 = grid[targetRow + 1][col];
        final t2 = grid[targetRow + 2][col];
        if (_isMatchableGem(t1) &&
            _isMatchableGem(t2) &&
            t1!.color == t2!.color) {
          forbidden.add(t1.color);
        }
      }
      if (targetRow >= 2) {
        final u1 = grid[targetRow - 1][col];
        final u2 = grid[targetRow - 2][col];
        if (_isMatchableGem(u1) &&
            _isMatchableGem(u2) &&
            u1!.color == u2!.color) {
          forbidden.add(u1.color);
        }
      }
      if (targetRow >= 1 && targetRow + 1 < 8) {
        final up = grid[targetRow - 1][col];
        final down = grid[targetRow + 1][col];
        if (_isMatchableGem(up) &&
            _isMatchableGem(down) &&
            up!.color == down!.color) {
          forbidden.add(up.color);
        }
      }

      // Avoid immediate horizontal 3-in-a-row (leftward, rightward, split)
      if (col >= 2) {
        final l1 = grid[targetRow][col - 1];
        final l2 = grid[targetRow][col - 2];
        if (_isMatchableGem(l1) &&
            _isMatchableGem(l2) &&
            l1!.color == l2!.color) {
          forbidden.add(l1.color);
        }
      }
      if (col + 2 < 8) {
        final r1 = grid[targetRow][col + 1];
        final r2 = grid[targetRow][col + 2];
        if (_isMatchableGem(r1) &&
            _isMatchableGem(r2) &&
            r1!.color == r2!.color) {
          forbidden.add(r1.color);
        }
      }
      if (col >= 1 && col + 1 < 8) {
        final left = grid[targetRow][col - 1];
        final right = grid[targetRow][col + 1];
        if (_isMatchableGem(left) &&
            _isMatchableGem(right) &&
            left!.color == right!.color) {
          forbidden.add(left.color);
        }
      }
      // Avoid completing an accidental 2x2 quad on spawn when preventInstantMatch is active
      const offsets = [
        [-1, -1],
        [-1, 0],
        [0, -1],
        [0, 0],
      ];
      for (final off in offsets) {
        final r0 = targetRow + off[0];
        final c0 = col + off[1];
        if (r0 < 0 || c0 < 0 || r0 + 1 >= 8 || c0 + 1 >= 8) continue;
        GemColor? matchColor;
        var count = 0;
        for (var dr = 0; dr <= 1; dr++) {
          for (var dc = 0; dc <= 1; dc++) {
            final rr = r0 + dr;
            final cc = c0 + dc;
            if (rr == targetRow && cc == col) continue;
            final t = grid[rr][cc];
            if (_isMatchableGem(t)) {
              if (matchColor == null) {
                matchColor = t!.color;
                count = 1;
              } else if (matchColor == t!.color) {
                count++;
              }
            }
          }
        }
        if (count == 3 && matchColor != null) {
          forbidden.add(matchColor);
        }
      }
    }

    // Collect neighboring colors within 1 cell (and 2-cell clutch cluster counts)
    final neighborColors = <GemColor>{};
    final localClusterCounts = <GemColor, int>{};
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = targetRow + dr;
        final nc = col + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          final nt = grid[nr][nc];
          if (_isMatchableGem(nt) && counts.containsKey(nt!.color)) {
            neighborColors.add(nt.color);
            localClusterCounts[nt.color] =
                (localClusterCounts[nt.color] ?? 0) + 1;
          }
        }
      }
    }

    // Identify rarest color during 5x+ Blitz Speed Fever to trim weight slightly (-22%)
    GemColor? rarestColor;
    if (speedMultiplier >= 5) {
      var minCnt = 999;
      for (final c in palette) {
        final cnt = counts[c] ?? 0;
        if (cnt < minCnt) {
          minCnt = cnt;
          rarestColor = c;
        }
      }
    }

    final allForbidden = forbidden.length >= palette.length;
    final weights = <GemColor, double>{};
    for (final color in palette) {
      if (!allForbidden && forbidden.contains(color)) {
        weights[color] = 0.0;
        continue;
      }
      // Favor underrepresented colors slightly so board stays colorful and balanced
      var w = 14.0 - (counts[color] ?? 0) * 0.55;
      if (validMovesNow < 4 && neighborColors.contains(color)) {
        w += 6.5; // Gently boost near-pairs when board is tight
      }
      // Cold-streak near-miss flow assist after 4 dry non-cascade turns
      if (droughtTurns >= 4 && neighborColors.contains(color)) {
        w += min(7.0, 2.2 + (droughtTurns - 3) * 1.1);
      }
      // Clutch Pity Director: when <=3 moves remain or frost crisis is active,
      // strongly bias toward colors with >=2 adjacent neighbors (setting up 2x2 Seekers & 4-lines)
      // and active stage objective colors!
      if (clutchAssist) {
        final localCnt = localClusterCounts[color] ?? 0;
        if (localCnt >= 2) {
          w += 15.0;
        } else if (localCnt == 1) {
          w += 6.5;
        }
        if (priorityObjectiveColor == color) {
          w += 8.0;
        }
      }
      if (rarestColor == color && speedMultiplier >= 5) {
        w *= 0.78;
      }
      weights[color] = max(1.0, w);
    }

    final total = weights.values.fold<double>(0.0, (a, b) => a + b);
    if (total > 0) {
      var roll = random.nextDouble() * total;
      for (final entry in weights.entries) {
        if (entry.value <= 0) continue;
        roll -= entry.value;
        if (roll <= 0) return entry.key;
      }
      for (final entry in weights.entries) {
        if (entry.value > 0) return entry.key;
      }
    }
    return palette[random.nextInt(palette.length)];
  }
}
