import '../models/gem_type.dart';
import '../models/grid_coord.dart';

enum MatchFormation {
  basic3,
  quad2x2,
  line4,
  crossLT,
  straight5,
  straight6Plus,
}

class MatchCluster {
  const MatchCluster({
    required this.cells,
    required this.color,
    required this.formation,
    required this.spawnSpecial,
    required this.spawnCoord,
    required this.basePoints,
  });

  final Set<GridCoord> cells;
  final GemColor color;
  final MatchFormation formation;
  final SpecialType spawnSpecial;
  final GridCoord? spawnCoord;
  final int basePoints;
}

class _ShapeMatch {
  const _ShapeMatch({
    required this.cells,
    required this.color,
    required this.isHorizontal,
    this.isQuad = false,
  });

  final List<GridCoord> cells;
  final GemColor color;
  final bool isHorizontal;
  final bool isQuad;
}

class MatchDetector {
  static bool _isMatchable(Tile? t) =>
      t != null && t.isMatchable && !t.isPrismatic;

  static List<MatchCluster> findMatches(
    List<List<Tile?>> grid, {
    List<GridCoord> preferredCoords = const [],
    Set<int> excludedCols = const {},
  }) {
    final horizontalRuns = <_ShapeMatch>[];
    final verticalRuns = <_ShapeMatch>[];
    final quadBlocks = <_ShapeMatch>[];

    // 1. Horizontal 3+ scan
    for (var r = 0; r < 8; r++) {
      var c = 0;
      while (c < 8) {
        if (excludedCols.contains(c)) {
          c++;
          continue;
        }
        final startTile = grid[r][c];
        if (!_isMatchable(startTile)) {
          c++;
          continue;
        }
        final color = startTile!.color;
        final run = <GridCoord>[GridCoord(r, c)];
        var nc = c + 1;
        while (nc < 8) {
          if (excludedCols.contains(nc)) break;
          final nextTile = grid[r][nc];
          if (_isMatchable(nextTile) && nextTile!.color == color) {
            run.add(GridCoord(r, nc));
            nc++;
          } else {
            break;
          }
        }
        if (run.length >= 3) {
          horizontalRuns.add(
            _ShapeMatch(cells: run, color: color, isHorizontal: true),
          );
        }
        c = nc;
      }
    }

    // 2. Vertical 3+ scan
    for (var c = 0; c < 8; c++) {
      if (excludedCols.contains(c)) continue;
      var r = 0;
      while (r < 8) {
        final startTile = grid[r][c];
        if (!_isMatchable(startTile)) {
          r++;
          continue;
        }
        final color = startTile!.color;
        final run = <GridCoord>[GridCoord(r, c)];
        var nr = r + 1;
        while (nr < 8) {
          final nextTile = grid[nr][c];
          if (_isMatchable(nextTile) && nextTile!.color == color) {
            run.add(GridCoord(nr, c));
            nr++;
          } else {
            break;
          }
        }
        if (run.length >= 3) {
          verticalRuns.add(
            _ShapeMatch(cells: run, color: color, isHorizontal: false),
          );
        }
        r = nr;
      }
    }

    // 3. 2x2 Quad-Cluster scan (4 identical tiles in a 2x2 block auto-burst!)
    for (var r = 0; r < 7; r++) {
      for (var c = 0; c < 7; c++) {
        if (excludedCols.contains(c) || excludedCols.contains(c + 1)) {
          continue;
        }
        final t00 = grid[r][c];
        if (!_isMatchable(t00)) continue;
        final color = t00!.color;
        final t01 = grid[r][c + 1];
        final t10 = grid[r + 1][c];
        final t11 = grid[r + 1][c + 1];
        if (_isMatchable(t01) &&
            t01!.color == color &&
            _isMatchable(t10) &&
            t10!.color == color &&
            _isMatchable(t11) &&
            t11!.color == color) {
          quadBlocks.add(_ShapeMatch(
            cells: [
              GridCoord(r, c),
              GridCoord(r, c + 1),
              GridCoord(r + 1, c),
              GridCoord(r + 1, c + 1),
            ],
            color: color,
            isHorizontal: true,
            isQuad: true,
          ));
        }
      }
    }

    final allShapes = [...horizontalRuns, ...verticalRuns, ...quadBlocks];
    if (allShapes.isEmpty) return const [];

    // Group intersecting shapes of the same color into connected clusters.
    final visited = List<bool>.filled(allShapes.length, false);
    final clusters = <MatchCluster>[];

    for (var i = 0; i < allShapes.length; i++) {
      if (visited[i]) continue;
      visited[i] = true;
      final queue = <_ShapeMatch>[allShapes[i]];
      final component = <_ShapeMatch>[allShapes[i]];
      final cellSet = <GridCoord>{...allShapes[i].cells};

      while (queue.isNotEmpty) {
        final current = queue.removeLast();
        for (var j = 0; j < allShapes.length; j++) {
          if (visited[j]) continue;
          if (allShapes[j].color != current.color) continue;
          final sharesCell = allShapes[j].cells.any(cellSet.contains);
          if (sharesCell) {
            visited[j] = true;
            queue.add(allShapes[j]);
            component.add(allShapes[j]);
            cellSet.addAll(allShapes[j].cells);
          }
        }
      }

      clusters.add(_classifyCluster(component, cellSet, preferredCoords));
    }

    return clusters;
  }

  static MatchCluster _classifyCluster(
    List<_ShapeMatch> shapes,
    Set<GridCoord> cells,
    List<GridCoord> preferredCoords,
  ) {
    final color = shapes.first.color;
    var maxLine = 0;
    _ShapeMatch? longestRun;
    final horizCells = <GridCoord>{};
    final vertCells = <GridCoord>{};
    var hasQuad = false;

    for (final s in shapes) {
      if (s.isQuad) {
        hasQuad = true;
        continue;
      }
      if (s.cells.length > maxLine) {
        maxLine = s.cells.length;
        longestRun = s;
      }
      if (s.isHorizontal) {
        horizCells.addAll(s.cells);
      } else {
        vertCells.addAll(s.cells);
      }
    }

    final intersections = horizCells.intersection(vertCells);

    GridCoord pickPreferredOrCenter(Iterable<GridCoord> candidates) {
      for (final pref in preferredCoords) {
        if (candidates.contains(pref)) return pref;
      }
      final list = candidates.toList();
      return list[list.length ~/ 2];
    }

    if (maxLine >= 6) {
      return MatchCluster(
        cells: cells,
        color: color,
        formation: MatchFormation.straight6Plus,
        spawnSpecial: SpecialType.superNova,
        spawnCoord: pickPreferredOrCenter(longestRun!.cells),
        basePoints: 300,
      );
    }

    if (maxLine == 5) {
      return MatchCluster(
        cells: cells,
        color: color,
        formation: MatchFormation.straight5,
        spawnSpecial: SpecialType.prismaticOrb,
        spawnCoord: pickPreferredOrCenter(longestRun!.cells),
        basePoints: 200,
      );
    }

    if (intersections.isNotEmpty) {
      return MatchCluster(
        cells: cells,
        color: color,
        formation: MatchFormation.crossLT,
        spawnSpecial: SpecialType.crossNova,
        spawnCoord: pickPreferredOrCenter(intersections),
        basePoints: 150,
      );
    }

    if (maxLine == 4) {
      return MatchCluster(
        cells: cells,
        color: color,
        formation: MatchFormation.line4,
        spawnSpecial: SpecialType.powerBlaster,
        spawnCoord: pickPreferredOrCenter(longestRun!.cells),
        basePoints: 100,
      );
    }

    if (hasQuad) {
      return MatchCluster(
        cells: cells,
        color: color,
        formation: MatchFormation.quad2x2,
        spawnSpecial: SpecialType.prismSeeker,
        spawnCoord: pickPreferredOrCenter(cells),
        basePoints: 120,
      );
    }

    return MatchCluster(
      cells: cells,
      color: color,
      formation: MatchFormation.basic3,
      spawnSpecial: SpecialType.none,
      spawnCoord: null,
      basePoints: 50,
    );
  }

  /// Fast check whether swapping (r1,c1) and (r2,c2) produces at least one match.
  static bool isLegalSwap(
    List<List<Tile?>> grid,
    GridCoord a,
    GridCoord b,
  ) {
    if (!a.isValid || !b.isValid || !a.isAdjacentTo(b)) return false;
    final tileA = grid[a.row][a.col];
    final tileB = grid[b.row][b.col];
    if (tileA == null || tileB == null) return false;
    if (!tileA.isSwappable || !tileB.isSwappable) return false;

    // Swapping a Prismatic Orb with any adjacent gem/special is always legal.
    if (tileA.isPrismatic || tileB.isPrismatic) return true;
    // Swapping two special tiles is always legal.
    if (tileA.isSpecial && tileB.isSpecial) return true;

    // Temporarily swap
    grid[a.row][a.col] = tileB;
    grid[b.row][b.col] = tileA;
    final hasMatch = _createsMatchAt(grid, a) || _createsMatchAt(grid, b);
    // Restore
    grid[a.row][a.col] = tileA;
    grid[b.row][b.col] = tileB;
    return hasMatch;
  }

  static bool _createsMatchAt(List<List<Tile?>> grid, GridCoord pos) {
    final center = grid[pos.row][pos.col];
    if (!_isMatchable(center)) return false;
    final targetColor = center!.color;

    // Horizontal count
    var hCount = 1;
    for (var c = pos.col - 1; c >= 0; c--) {
      final t = grid[pos.row][c];
      if (_isMatchable(t) && t!.color == targetColor) {
        hCount++;
      } else {
        break;
      }
    }
    for (var c = pos.col + 1; c < 8; c++) {
      final t = grid[pos.row][c];
      if (_isMatchable(t) && t!.color == targetColor) {
        hCount++;
      } else {
        break;
      }
    }
    if (hCount >= 3) return true;

    // Vertical count
    var vCount = 1;
    for (var r = pos.row - 1; r >= 0; r--) {
      final t = grid[r][pos.col];
      if (_isMatchable(t) && t!.color == targetColor) {
        vCount++;
      } else {
        break;
      }
    }
    for (var r = pos.row + 1; r < 8; r++) {
      final t = grid[r][pos.col];
      if (_isMatchable(t) && t!.color == targetColor) {
        vCount++;
      } else {
        break;
      }
    }
    if (vCount >= 3) return true;

    // 2x2 Quad block check in all 4 corner quadrants around pos
    const offsets = [
      [-1, -1],
      [-1, 0],
      [0, -1],
      [0, 0],
    ];
    for (final off in offsets) {
      final r0 = pos.row + off[0];
      final c0 = pos.col + off[1];
      if (r0 < 0 || c0 < 0 || r0 + 1 >= 8 || c0 + 1 >= 8) continue;
      final a = grid[r0][c0];
      final b = grid[r0][c0 + 1];
      final c = grid[r0 + 1][c0];
      final d = grid[r0 + 1][c0 + 1];
      if (_isMatchable(a) &&
          a!.color == targetColor &&
          _isMatchable(b) &&
          b!.color == targetColor &&
          _isMatchable(c) &&
          c!.color == targetColor &&
          _isMatchable(d) &&
          d!.color == targetColor) {
        return true;
      }
    }
    return false;
  }
}
