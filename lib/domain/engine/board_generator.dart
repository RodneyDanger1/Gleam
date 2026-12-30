import 'dart:math';

import '../models/gem_type.dart';
import '../models/grid_coord.dart';
import 'match_detector.dart';

class BoardGenerator {
  BoardGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;
  int _nextTileId = 1;

  int allocateId() => _nextTileId++;

  static List<GemColor> paletteForCount(int colorCount) =>
      GemColor.values.sublist(0, colorCount.clamp(4, GemColor.values.length));

  Tile spawnRandomGem({
    GemColor? color,
    SpecialType special = SpecialType.none,
    int bonusSeconds = 0,
    bool isGoldenSurge = false,
    int colorCount = 7,
  }) {
    final palette = paletteForCount(colorCount);
    final chosen = color ?? palette[_random.nextInt(palette.length)];
    return Tile(
      id: allocateId(),
      kind: CellKind.gem,
      color: chosen,
      special: special,
      bonusSeconds: bonusSeconds,
      isGoldenSurge: isGoldenSurge,
    );
  }

  static bool _isMatchableGem(Tile? t) =>
      t != null && t.isMatchable;

  static Set<GemColor> _forbiddenColorsAt(
    List<List<Tile?>> grid,
    int r,
    int c,
  ) {
    final forbidden = <GemColor>{};
    // Horizontal: left-2, right-2, split
    if (c >= 2) {
      final t1 = grid[r][c - 1];
      final t2 = grid[r][c - 2];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    if (c + 2 < 8) {
      final t1 = grid[r][c + 1];
      final t2 = grid[r][c + 2];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    if (c >= 1 && c + 1 < 8) {
      final t1 = grid[r][c - 1];
      final t2 = grid[r][c + 1];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    // Vertical: up-2, down-2, split
    if (r >= 2) {
      final t1 = grid[r - 1][c];
      final t2 = grid[r - 2][c];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    if (r + 2 < 8) {
      final t1 = grid[r + 1][c];
      final t2 = grid[r + 2][c];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    if (r >= 1 && r + 1 < 8) {
      final t1 = grid[r - 1][c];
      final t2 = grid[r + 1][c];
      if (_isMatchableGem(t1) && _isMatchableGem(t2) && t1!.color == t2!.color) {
        forbidden.add(t1.color);
      }
    }
    // 2x2 Quad blocks: avoid completing any 2x2 cluster on fresh board creation
    const offsets = [
      [-1, -1],
      [-1, 0],
      [0, -1],
      [0, 0],
    ];
    for (final off in offsets) {
      final r0 = r + off[0];
      final c0 = c + off[1];
      if (r0 < 0 || c0 < 0 || r0 + 1 >= 8 || c0 + 1 >= 8) continue;
      GemColor? matchColor;
      var count = 0;
      for (var dr = 0; dr <= 1; dr++) {
        for (var dc = 0; dc <= 1; dc++) {
          final rr = r0 + dr;
          final cc = c0 + dc;
          if (rr == r && cc == c) continue;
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
    return forbidden;
  }

  /// Generates a fresh 8x8 gem grid with zero initial matches and >=1 valid move.
  List<List<Tile?>> generatePlayableGemBoard({
    List<List<Tile?>>? templateObstacles,
    Map<GridCoord, Tile>? preservedSpecials,
    int colorCount = 7,
  }) {
    final protected = preservedSpecials ?? const <GridCoord, Tile>{};
    final palette = paletteForCount(colorCount);

    for (var attempt = 0; attempt < 200; attempt++) {
      final grid = List<List<Tile?>>.generate(
        8,
        (r) => List<Tile?>.filled(8, null),
      );

      // Place obstacles and preserved specials first so random fills respect them.
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final obs = templateObstacles?[r][c];
          if (obs != null && (obs.isObstacle || obs.isChainLocked)) {
            grid[r][c] = obs;
          } else {
            final spec = protected[GridCoord(r, c)];
            if (spec != null) {
              grid[r][c] = spec;
            }
          }
        }
      }

      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          if (grid[r][c] != null) continue;

          final forbidden = _forbiddenColorsAt(grid, r, c);
          final choices = palette
              .where((color) => !forbidden.contains(color))
              .toList();
          final pool = choices.isNotEmpty ? choices : palette;
          final chosen = pool[_random.nextInt(pool.length)];
          grid[r][c] = Tile(
            id: allocateId(),
            kind: CellKind.gem,
            color: chosen,
          );
        }
      }

      if (MatchDetector.findMatches(grid).isEmpty &&
          findAllValidMoves(grid).isNotEmpty) {
        return grid;
      }
    }

    // Deterministic fallback: fill safely respecting obstacles & preserved specials,
    // then scan all 2x3 / 3x2 / 1x4 / 4x1 gem-only windows to guarantee >= 1 valid move.
    final grid = List<List<Tile?>>.generate(
      8,
      (r) => List<Tile?>.filled(8, null),
    );
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final obs = templateObstacles?[r][c];
        if (obs != null && (obs.isObstacle || obs.isChainLocked)) {
          grid[r][c] = obs;
        } else {
          final spec = protected[GridCoord(r, c)];
          if (spec != null) {
            grid[r][c] = spec;
          }
        }
      }
    }
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if (grid[r][c] != null) continue;
        final forbidden = _forbiddenColorsAt(grid, r, c);
        final startIdx = (r * 3 + c) % palette.length;
        GemColor chosen = palette[startIdx];
        for (var i = 0; i < palette.length; i++) {
          final candidate = palette[(startIdx + i) % palette.length];
          if (!forbidden.contains(candidate)) {
            chosen = candidate;
            break;
          }
        }
        grid[r][c] = Tile(
          id: allocateId(),
          kind: CellKind.gem,
          color: chosen,
        );
      }
    }

    if (MatchDetector.findMatches(grid).isEmpty &&
        findAllValidMoves(grid).isNotEmpty) {
      return grid;
    }

    final candidatePatterns = <List<GridCoord>>[];
    // 2x3 windows (4 L-shapes each)
    for (var r = 0; r <= 6; r++) {
      for (var c = 0; c <= 5; c++) {
        candidatePatterns.add([
          GridCoord(r, c),
          GridCoord(r, c + 1),
          GridCoord(r, c + 2),
          GridCoord(r + 1, c + 2),
        ]);
        candidatePatterns.add([
          GridCoord(r + 1, c),
          GridCoord(r + 1, c + 1),
          GridCoord(r + 1, c + 2),
          GridCoord(r, c + 2),
        ]);
        candidatePatterns.add([
          GridCoord(r, c + 2),
          GridCoord(r, c + 1),
          GridCoord(r, c),
          GridCoord(r + 1, c),
        ]);
        candidatePatterns.add([
          GridCoord(r + 1, c + 2),
          GridCoord(r + 1, c + 1),
          GridCoord(r + 1, c),
          GridCoord(r, c),
        ]);
      }
    }
    // 3x2 windows (4 L-shapes each)
    for (var r = 0; r <= 5; r++) {
      for (var c = 0; c <= 6; c++) {
        candidatePatterns.add([
          GridCoord(r, c),
          GridCoord(r + 1, c),
          GridCoord(r + 2, c),
          GridCoord(r + 2, c + 1),
        ]);
        candidatePatterns.add([
          GridCoord(r, c + 1),
          GridCoord(r + 1, c + 1),
          GridCoord(r + 2, c + 1),
          GridCoord(r + 2, c),
        ]);
        candidatePatterns.add([
          GridCoord(r + 2, c),
          GridCoord(r + 1, c),
          GridCoord(r, c),
          GridCoord(r, c + 1),
        ]);
        candidatePatterns.add([
          GridCoord(r + 2, c + 1),
          GridCoord(r + 1, c + 1),
          GridCoord(r, c + 1),
          GridCoord(r, c),
        ]);
      }
    }
    // 1x4 windows
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c <= 4; c++) {
        candidatePatterns.add([
          GridCoord(r, c),
          GridCoord(r, c + 1),
          GridCoord(r, c + 2),
          GridCoord(r, c + 3),
        ]);
        candidatePatterns.add([
          GridCoord(r, c + 3),
          GridCoord(r, c + 2),
          GridCoord(r, c + 1),
          GridCoord(r, c),
        ]);
      }
    }
    // 4x1 windows
    for (var r = 0; r <= 4; r++) {
      for (var c = 0; c < 8; c++) {
        candidatePatterns.add([
          GridCoord(r, c),
          GridCoord(r + 1, c),
          GridCoord(r + 2, c),
          GridCoord(r + 3, c),
        ]);
        candidatePatterns.add([
          GridCoord(r + 3, c),
          GridCoord(r + 2, c),
          GridCoord(r + 1, c),
          GridCoord(r, c),
        ]);
      }
    }

    for (final pattern in candidatePatterns) {
      final canEdit = pattern.every((p) {
        final t = grid[p.row][p.col];
        return t != null && t.isSwappable && !protected.containsKey(p);
      });
      if (!canEdit) continue;

      final originals = [
        for (final p in pattern) grid[p.row][p.col],
      ];
      for (final p in pattern) {
        grid[p.row][p.col] = null;
      }

      final forbiddenX = <GemColor>{
        ..._forbiddenColorsAt(grid, pattern[0].row, pattern[0].col),
        ..._forbiddenColorsAt(grid, pattern[1].row, pattern[1].col),
        ..._forbiddenColorsAt(grid, pattern[3].row, pattern[3].col),
      };
      final forbiddenY =
          _forbiddenColorsAt(grid, pattern[2].row, pattern[2].col);

      for (final x in palette) {
        if (forbiddenX.contains(x)) continue;
        for (final y in palette) {
          if (y == x || forbiddenY.contains(y)) continue;
          grid[pattern[0].row][pattern[0].col] = originals[0]!.copyWith(color: x);
          grid[pattern[1].row][pattern[1].col] = originals[1]!.copyWith(color: x);
          grid[pattern[2].row][pattern[2].col] = originals[2]!.copyWith(color: y);
          grid[pattern[3].row][pattern[3].col] = originals[3]!.copyWith(color: x);
          if (MatchDetector.findMatches(grid).isEmpty &&
              findAllValidMoves(grid).isNotEmpty) {
            return grid;
          }
        }
      }

      for (var i = 0; i < pattern.length; i++) {
        grid[pattern[i].row][pattern[i].col] = originals[i];
      }
    }

    return grid;
  }

  /// Generates an initial Excavation / Mining board with dirt, stone, and relics in bottom rows.
  List<List<Tile?>> generateExcavationBoard({required int depthLevel}) {
    final obstacles = List<List<Tile?>>.generate(
      8,
      (_) => List<Tile?>.filled(8, null),
    );

    for (var r = 5; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        obstacles[r][c] = _spawnExcavationCell(depthLevel, r);
      }
    }

    return generatePlayableGemBoard(templateObstacles: obstacles);
  }

  Tile spawnExcavationCell(int depthLevel) => _spawnExcavationCell(depthLevel, 7);

  Tile _spawnExcavationCell(int depthLevel, int row) {
    final roll = _random.nextDouble();
    final stoneChance = (0.18 + (depthLevel - 1) * 0.06).clamp(0.18, 0.55);
    const relicChance = 0.14;
    if (roll < relicChance) {
      return Tile(id: allocateId(), kind: CellKind.relic, hp: 1);
    } else if (roll < relicChance + stoneChance) {
      return Tile(id: allocateId(), kind: CellKind.stone, hp: 2);
    } else {
      return Tile(id: allocateId(), kind: CellKind.dirt, hp: 1);
    }
  }

  /// Scans all 64 cells for every valid orthogonal move.
  static List<MovePair> findAllValidMoves(List<List<Tile?>> grid) {
    final moves = <MovePair>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final here = GridCoord(r, c);
        if (c + 1 < 8) {
          final right = GridCoord(r, c + 1);
          if (MatchDetector.isLegalSwap(grid, here, right)) {
            moves.add(MovePair(here, right));
          }
        }
        if (r + 1 < 8) {
          final down = GridCoord(r + 1, c);
          if (MatchDetector.isLegalSwap(grid, here, down)) {
            moves.add(MovePair(here, down));
          }
        }
      }
    }
    return moves;
  }

  MovePair? pickRandomValidMove(List<List<Tile?>> grid) {
    final moves = findAllValidMoves(grid);
    if (moves.isEmpty) return null;
    // Prefer moves involving special tiles so hints feel smart
    final specialMoves = moves.where((m) {
      final ta = grid[m.a.row][m.a.col];
      final tb = grid[m.b.row][m.b.col];
      return (ta?.isSpecial ?? false) || (tb?.isSpecial ?? false);
    }).toList();
    if (specialMoves.isNotEmpty) {
      return specialMoves[_random.nextInt(specialMoves.length)];
    }
    return moves[_random.nextInt(moves.length)];
  }
}
