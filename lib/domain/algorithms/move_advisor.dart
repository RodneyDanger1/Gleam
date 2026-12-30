import '../engine/board_generator.dart';
import '../engine/match_detector.dart';
import '../models/game_mode.dart';
import '../models/gem_type.dart';
import '../models/grid_coord.dart';

class ScoredMove {
  const ScoredMove({required this.move, required this.score});

  final MovePair move;
  final double score;
}

/// Evaluates all legal moves on an 8x8 board and ranks them by strategic value
/// across match formation rank, recursive special-chain lookahead, and active mode objectives.
class MoveAdvisorAlgorithm {
  static MovePair? pickBestMove(
    List<List<Tile?>> grid, {
    required GameMode mode,
    List<int> iceHeight = const [],
    List<GemColor> currentHand = const [],
    Set<GemColor> priorityColors = const {},
  }) {
    final moves = BoardGenerator.findAllValidMoves(grid);
    if (moves.isEmpty) return null;

    ScoredMove? best;
    for (final m in moves) {
      final s = scoreMove(
        grid,
        m,
        mode: mode,
        iceHeight: iceHeight,
        currentHand: currentHand,
        priorityColors: priorityColors,
      );
      if (best == null || s > best.score) {
        best = ScoredMove(move: m, score: s);
      }
    }
    return best?.move;
  }

  /// Non-destructive preview returning which cells match and what Special (if any)
  /// swapping [move.a] and [move.b] would forge.
  static ({SpecialType createdSpecial, Set<GridCoord> matchedCells})
      previewSwapImpact(
    List<List<Tile?>> grid,
    MovePair move,
  ) {
    final a = move.a;
    final b = move.b;
    if (!a.isValid || !b.isValid || !a.isAdjacentTo(b)) {
      return (createdSpecial: SpecialType.none, matchedCells: const {});
    }
    final tileA = grid[a.row][a.col];
    final tileB = grid[b.row][b.col];
    if (tileA == null ||
        tileB == null ||
        !tileA.isSwappable ||
        !tileB.isSwappable) {
      return (createdSpecial: SpecialType.none, matchedCells: const {});
    }
    if (tileA.isPrismatic ||
        tileB.isPrismatic ||
        (tileA.isSpecial && tileB.isSpecial)) {
      return (
        createdSpecial: tileA.isPrismatic
            ? SpecialType.prismaticOrb
            : (tileB.isPrismatic ? SpecialType.prismaticOrb : tileA.special),
        matchedCells: {a, b},
      );
    }

    grid[a.row][a.col] = tileB;
    grid[b.row][b.col] = tileA;
    try {
      final clusters =
          MatchDetector.findMatches(grid, preferredCoords: [a, b]);
      var bestSpecial = SpecialType.none;
      final cells = <GridCoord>{};
      for (final cl in clusters) {
        cells.addAll(cl.cells);
        if (cl.spawnSpecial.index > bestSpecial.index) {
          bestSpecial = cl.spawnSpecial;
        }
      }
      return (createdSpecial: bestSpecial, matchedCells: cells);
    } finally {
      grid[a.row][a.col] = tileA;
      grid[b.row][b.col] = tileB;
    }
  }

  static double scoreMove(
    List<List<Tile?>> grid,
    MovePair move, {
    required GameMode mode,
    List<int> iceHeight = const [],
    List<GemColor> currentHand = const [],
    Set<GemColor> priorityColors = const {},
  }) {
    final a = move.a;
    final b = move.b;
    final tileA = grid[a.row][a.col];
    final tileB = grid[b.row][b.col];
    if (tileA == null ||
        tileB == null ||
        !tileA.isSwappable ||
        !tileB.isSwappable) {
      return -1;
    }

    var score = 0.0;

    // 1. Special-to-Special or Prismatic Orb combos (with blast-chain estimation)
    if (tileA.isPrismatic && tileB.isPrismatic) {
      return 10000.0;
    }
    if ((tileA.isPrismatic && tileB.isSpecial) ||
        (tileB.isPrismatic && tileA.isSpecial)) {
      return 5200.0;
    }
    if (tileA.isSpecial && tileB.isSpecial) {
      return 3400.0 + _estimateChainValue(grid, {a, b});
    }
    if (tileA.isPrismatic || tileB.isPrismatic) {
      final targetColor = tileA.isPrismatic ? tileB.color : tileA.color;
      var count = 0;
      var specialHits = 0;
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final t = grid[r][c];
          if (t != null &&
              t.isMatchable &&
              !t.isPrismatic &&
              t.color == targetColor) {
            count++;
            if (t.isSpecial) specialHits++;
          }
        }
      }
      final colorPriority = priorityColors.contains(targetColor) ? 550.0 : 0.0;
      return 1200.0 + count * 40.0 + specialHits * 350.0 + colorPriority;
    }

    // 2. Simulate swap and inspect MatchDetector clusters + recursive chains
    grid[a.row][a.col] = tileB;
    grid[b.row][b.col] = tileA;
    try {
      final clusters = MatchDetector.findMatches(grid, preferredCoords: [a, b]);
      if (clusters.isEmpty) return -1;

      final affectedSpecialOrigins = <GridCoord>{};
      for (final cluster in clusters) {
        score += switch (cluster.formation) {
          MatchFormation.straight6Plus => 2600.0,
          MatchFormation.straight5 => 1850.0,
          MatchFormation.crossLT => 1250.0,
          MatchFormation.line4 => 780.0,
          MatchFormation.quad2x2 => 780.0,
          MatchFormation.basic3 => 150.0,
        };

        if (priorityColors.contains(cluster.color)) {
          score += 240.0;
        }

        for (final cell in cluster.cells) {
          final t = grid[cell.row][cell.col];
          if (t != null && t.isChainLocked) {
            score += 360.0; // Prioritize breaking chained locks!
          }
          if (t != null && t.isSpecial) {
            affectedSpecialOrigins.add(cell);
          }
          if (mode == GameMode.blitz && (t?.bonusSeconds ?? 0) > 0) {
            score += 440.0 + (t!.bonusSeconds * 25.0);
          }
          if (mode == GameMode.iceDefense &&
              cell.col < iceHeight.length &&
              iceHeight[cell.col] > 0) {
            score += 200.0 + iceHeight[cell.col] * 60.0;
          }
          score += _obstacleAdjacencyBonus(grid, cell, mode: mode);
        }

        if (mode == GameMode.cardMatch && currentHand.isNotEmpty) {
          final matchesInHand =
              currentHand.where((c) => c == cluster.color).length;
          if (matchesInHand >= 2) {
            score += 300.0 * matchesInHand;
          }
        }
      }

      if (affectedSpecialOrigins.isNotEmpty) {
        score += _estimateChainValue(grid, affectedSpecialOrigins);
      }
    } finally {
      grid[a.row][a.col] = tileA;
      grid[b.row][b.col] = tileB;
    }

    // Prefer lower-row matches slightly as they trigger wider overhead cascades
    final avgRow = (a.row + b.row) * 0.5;
    score += avgRow * 4.5;
    return score;
  }

  /// Estimates total chain detonation value using BFS over triggered Specials.
  static double _estimateChainValue(
    List<List<Tile?>> grid,
    Set<GridCoord> initialSpecials,
  ) {
    final visited = <GridCoord>{};
    final queue = List<GridCoord>.from(initialSpecials);
    var totalBonus = 0.0;

    while (queue.isNotEmpty && visited.length < 16) {
      final pos = queue.removeLast();
      if (!visited.add(pos)) continue;
      final t = grid[pos.row][pos.col];
      if (t == null || !t.isSpecial) continue;

      totalBonus += switch (t.special) {
        SpecialType.powerBlaster => 380.0,
        SpecialType.prismSeeker => 520.0,
        SpecialType.crossNova => 620.0,
        SpecialType.prismaticOrb => 950.0,
        SpecialType.superNova => 1200.0,
        SpecialType.none => 0.0,
      };

      final targets = <GridCoord>[];
      if (t.special == SpecialType.powerBlaster ||
          t.special == SpecialType.prismSeeker) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            final nb = GridCoord(pos.row + dr, pos.col + dc);
            if (nb.isValid) targets.add(nb);
          }
        }
      } else if (t.special == SpecialType.crossNova) {
        for (var i = 0; i < 8; i++) {
          targets.add(GridCoord(pos.row, i));
          targets.add(GridCoord(i, pos.col));
        }
      }
      for (final target in targets) {
        if (visited.contains(target)) continue;
        final nt = grid[target.row][target.col];
        if (nt != null && nt.isSpecial) {
          queue.add(target);
        } else if (nt != null && (nt.isObstacle || nt.isChainLocked)) {
          totalBonus += 180.0;
        }
      }
    }
    return totalBonus;
  }

  static double _obstacleAdjacencyBonus(
    List<List<Tile?>> grid,
    GridCoord cell, {
    required GameMode mode,
  }) {
    var bonus = 0.0;
    const dirs = [
      GridCoord(-1, 0),
      GridCoord(1, 0),
      GridCoord(0, -1),
      GridCoord(0, 1),
    ];
    for (final d in dirs) {
      final adj = GridCoord(cell.row + d.row, cell.col + d.col);
      if (!adj.isValid) continue;
      final t = grid[adj.row][adj.col];
      if (t == null) continue;
      if (t.isChainLocked) {
        bonus += 160.0;
      } else if (t.isObstacle) {
        final mult = mode == GameMode.excavation ? 1.4 : 1.0;
        bonus += switch (t.kind) {
          CellKind.relic => 320.0 * mult,
          CellKind.colorSeal => 280.0 * mult,
          CellKind.spreadingMoss => 260.0 * mult,
          CellKind.magmaCore => 240.0 * mult,
          CellKind.mirrorPrism => 210.0 * mult,
          _ => 140.0 * mult,
        };
      }
    }
    return bonus;
  }
}
