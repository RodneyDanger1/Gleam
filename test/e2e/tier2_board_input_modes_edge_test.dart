import 'dart:math';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/domain/algorithms/adaptive_spawner.dart';
import 'package:prism_cascade/domain/algorithms/move_advisor.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/engine/match_detector.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';

import 'e2e_harness.dart';

/// Builds a deterministic 8x8 base board `(r * 3 + c) % 7` with 0 pre-existing
/// matches and 0 legal moves.
List<List<String>> _baseDeadlockTokens() {
  const codes = <String>['R', 'T', 'C', 'E', 'S', 'A', 'D'];
  return List<List<String>>.generate(
    8,
    (r) => List<String>.generate(
      8,
      (c) => codes[(r * 3 + c) % codes.length],
    ),
  );
}

/// Non-matching base board with one isolated valid swap at (6,6)<->(7,6) so
/// unrelated moves in rows 0..5 never trigger deadlock game-over.
List<List<String>> _basePlayableNonMatchingTokens() {
  final tokens = _baseDeadlockTokens();
  tokens[6][6] = 'T';
  tokens[7][5] = 'T';
  tokens[7][6] = 'C';
  tokens[7][7] = 'T';
  return tokens;
}

List<String> _tokensToRows(List<List<String>> tokens) =>
    tokens.map((row) => row.join(' ')).toList();

void main() {
  group('Tier 2 — FA-1 Edge Cases: Board, Specials, Rescramble & Spawner', () {
    testWidgets(
      'T2-FA1-01 (BUG-12): 2-HP stone at 3x3 intersection of SuperNova blast takes at most 1 HP damage in single wave',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        // Seed Excavation board where swapping (3,3) Ruby SuperNova <-> (3,4)
        // forms a vertical Ruby 3-match at (1,4),(2,4),(3,4), detonating
        // SuperNova at (3,4) (clears rows 2..4 and cols 3..5).
        // Stone(hp: 2) at (4,3) lies directly in the 3x3 intersection of
        // rows 2..4 and cols 3..5, and is NOT orthogonally adjacent to
        // (1,4), (2,4), or (3,4). Stones at (5..7, 3) keep (4,3) anchored.
        final tokens = _basePlayableNonMatchingTokens();
        tokens[1][4] = 'R';
        tokens[2][4] = 'R';
        tokens[3][3] = 'R';
        tokens[3][4] = 'A';
        tokens[4][4] = 'C';

        harness.seedGrid(
          _tokensToRows(tokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.superNova,
          },
          stones: <GridCoord, int>{
            const GridCoord(4, 3): 2,
            const GridCoord(5, 3): 2,
            const GridCoord(6, 3): 2,
            const GridCoord(7, 3): 2,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final stoneId = vm.engine.grid[4][3]!.id;
        expect(vm.engine.grid[4][3]!.kind, CellKind.stone);
        expect(vm.engine.grid[4][3]!.hp, 2);

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );

        // Advance just past swap completion (0.155s) so resolveSwap has
        // executed Wave 0 + Wave 1 (SuperNova) onto vm.engine.grid before
        // refill/cascades.
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 180),
          step: const Duration(milliseconds: 16),
        );

        final damagedStone = vm.engine.grid[4][3];
        expect(damagedStone, isNotNull);
        expect(damagedStone!.id, stoneId);
        expect(damagedStone.kind, CellKind.stone);
        expect(damagedStone.hp, 1);

        await harness.settleBoard(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2-FA1-02: PrismaticOrb + PowerBlaster (Case B) with overlapping 3x3 target zones clears cleanly without holes or exceptions',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Seed board with no pre-existing matches, placing Sapphire targets at
        // (2,2), (2,4), (4,3) whose 3x3 blast zones overlap around (2,3)&(3,3).
        final tokens = <String>[
          'R T C E A D R T',
          'E A D R T C E A',
          'T C S A S D R T',
          'D R T E A C D R',
          'C E A S T R C E',
          'A D R T C E D A',
          'T C E A D R T C',
          'R T C E A D R T',
        ];
        harness.seedGrid(
          tokens,
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.prismaticOrb, // Emerald
            const GridCoord(3, 4): SpecialType.powerBlaster, // Amethyst? Set S!
          },
        );
        // Ensure (3,4) is Sapphire so Prismatic+PowerBlaster targets Sapphire.
        vm.engine.grid[3][4] = Tile(
          id: 999901,
          kind: CellKind.gem,
          color: GemColor.sapphire,
          special: SpecialType.powerBlaster,
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        // Collect all tile IDs in the overlapping 3x3 blast zones of (2,2),
        // (2,4), (4,3) plus the swapped combo tiles (3,3) & (3,4).
        final expectedClearedIds = <int>{
          vm.engine.grid[3][3]!.id,
          vm.engine.grid[3][4]!.id,
        };
        for (final center in const [
          GridCoord(2, 2),
          GridCoord(2, 4),
          GridCoord(4, 3),
        ]) {
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              final p = GridCoord(center.row + dr, center.col + dc);
              expectedClearedIds.add(vm.engine.grid[p.row][p.col]!.id);
            }
          }
        }

        final scoreBefore = vm.engine.score;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 240),
          step: const Duration(milliseconds: 16),
        );
        harness.expectBannerVisible('PRISMATIC STORM!');

        await harness.settleBoard(tester);

        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'prismaticZap'),
          isTrue,
        );
        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'powerBlaster'),
          isTrue,
        );
        expect(vm.engine.score, greaterThan(scoreBefore + 250));

        final survivingIds = <int>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = vm.engine.grid[r][c];
            expect(t, isNotNull);
            expect(t!.isGem, isTrue);
            survivingIds.add(t.id);
          }
        }
        expect(survivingIds.length, 64);
        for (final clearedId in expectedClearedIds) {
          expect(survivingIds.contains(clearedId), isFalse);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2-FA1-03 (BUG-14): rescrambleBoard() 100x with preserved specials & Excavation obstacles near (0,0)..(1,2) produces 0 crashes, 0 matches, >=1 move',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        for (var i = 0; i < 100; i++) {
          final tokens = _baseDeadlockTokens();
          harness.seedGrid(
            _tokensToRows(tokens),
            specials: <GridCoord, SpecialType>{
              const GridCoord(2, 1): SpecialType.powerBlaster,
              const GridCoord(3, 5): SpecialType.crossNova,
              const GridCoord(4, 2): SpecialType.prismaticOrb,
            },
            dirt: <GridCoord>{
              const GridCoord(0, 0),
              const GridCoord(0, 1),
              const GridCoord(1, 0),
              const GridCoord(6, 0),
              const GridCoord(6, 1),
            },
            stones: <GridCoord, int>{
              const GridCoord(1, 2): 2,
              const GridCoord(7, 2): 2,
              const GridCoord(7, 3): 2,
            },
            relics: <GridCoord>{
              const GridCoord(0, 2),
              const GridCoord(7, 4),
            },
          );

          vm.engine.rescrambleBoard();

          var specialCount = 0;
          var obstacleCount = 0;
          for (var r = 0; r < 8; r++) {
            for (var c = 0; c < 8; c++) {
              final t = vm.engine.grid[r][c];
              expect(t, isNotNull);
              if (t!.isSpecial) specialCount++;
              if (t.isObstacle) obstacleCount++;
            }
          }

          expect(specialCount, 3);
          expect(obstacleCount, 10);
          expect(vm.engine.grid[0][0]?.kind, CellKind.dirt);
          expect(vm.engine.grid[1][2]?.kind, CellKind.stone);
          expect(vm.engine.grid[1][2]?.hp, 2);
          expect(vm.engine.grid[0][2]?.kind, CellKind.relic);
          expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
          expect(
            BoardGenerator.findAllValidMoves(vm.engine.grid).length,
            greaterThanOrEqualTo(1),
          );
        }

        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'T2-FA1-04 (BUG-14): AdaptiveSpawnerAlgorithm prevents horizontal right, horizontal split, and vertical instant matches when preventInstantMatch is true',
      () {
        final rng = Random(42);

        List<List<Tile?>> emptyGrid() => List<List<Tile?>>.generate(
              8,
              (_) => List<Tile?>.filled(8, null),
            );

        var nextId = 1;
        Tile gem(GemColor color) => Tile(
              id: nextId++,
              kind: CellKind.gem,
              color: color,
            );

        // 1) Horizontal right (col+1, col+2)
        final rightGrid = emptyGrid();
        rightGrid[0][2] = gem(GemColor.ruby);
        rightGrid[0][3] = gem(GemColor.ruby);
        for (var i = 0; i < 60; i++) {
          final picked = AdaptiveSpawnerAlgorithm.pickBalancedColor(
            rightGrid,
            targetRow: 0,
            col: 1,
            random: rng,
            preventInstantMatch: true,
          );
          expect(picked, isNot(GemColor.ruby));
        }

        // 2) Horizontal split (col-1, col+1)
        final splitGrid = emptyGrid();
        splitGrid[0][2] = gem(GemColor.topaz);
        splitGrid[0][4] = gem(GemColor.topaz);
        for (var i = 0; i < 60; i++) {
          final picked = AdaptiveSpawnerAlgorithm.pickBalancedColor(
            splitGrid,
            targetRow: 0,
            col: 3,
            random: rng,
            preventInstantMatch: true,
          );
          expect(picked, isNot(GemColor.topaz));
        }

        // 3) Vertical downward (row+1, row+2)
        final vertGrid = emptyGrid();
        vertGrid[1][2] = gem(GemColor.sapphire);
        vertGrid[2][2] = gem(GemColor.sapphire);
        for (var i = 0; i < 60; i++) {
          final picked = AdaptiveSpawnerAlgorithm.pickBalancedColor(
            vertGrid,
            targetRow: 0,
            col: 2,
            random: rng,
            preventInstantMatch: true,
          );
          expect(picked, isNot(GemColor.sapphire));
        }

        // 4) Combined constraints around (2,3)
        final combinedGrid = emptyGrid();
        combinedGrid[2][4] = gem(GemColor.ruby);
        combinedGrid[2][5] = gem(GemColor.ruby);
        combinedGrid[2][1] = gem(GemColor.citrine);
        combinedGrid[2][2] = gem(GemColor.citrine);
        combinedGrid[3][3] = gem(GemColor.sapphire);
        combinedGrid[4][3] = gem(GemColor.sapphire);
        combinedGrid[0][3] = gem(GemColor.emerald);
        combinedGrid[1][3] = gem(GemColor.emerald);
        for (var i = 0; i < 80; i++) {
          final picked = AdaptiveSpawnerAlgorithm.pickBalancedColor(
            combinedGrid,
            targetRow: 2,
            col: 3,
            random: rng,
            preventInstantMatch: true,
          );
          expect(
            picked,
            isNot(anyOf(
              GemColor.ruby,
              GemColor.citrine,
              GemColor.sapphire,
              GemColor.emerald,
            )),
          );
        }
      },
    );

    testWidgets(
      'T2-FA1-05: PrismaticOrb triggered via PowerBlaster chain explosion on a mostly single-color board completes cleanly without null holes or errors',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Mostly Emerald board (~32/64 gems, zero pre-existing 3-matches), with
        // Ruby PowerBlaster at (1,2) and PrismaticOrb at (1,3) inside its 3x3.
        final tokens = <String>[
          'E E C E E S E E',
          'E C R A T E C E',
          'S R D E E A E T',
          'C E R C E S T E',
          'E A A E T E E C',
          'S E C E E A S E',
          'E S E C T E E A',
          'E E T E S E C E',
        ];
        harness.seedGrid(
          tokens,
          specials: <GridCoord, SpecialType>{
            const GridCoord(1, 2): SpecialType.powerBlaster,
            const GridCoord(1, 3): SpecialType.prismaticOrb,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final orbId = vm.engine.grid[1][3]!.id;
        harness.audioChannel.clearLogs();

        // Swipe (2,1)->(2,2) to match Ruby (1,2),(2,2),(3,2) -> detonates
        // PowerBlaster at (1,2), which chain-triggers PrismaticOrb at (1,3).
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 2),
        );
        await harness.settleBoard(tester);

        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'powerBlaster'),
          isTrue,
        );
        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'prismaticZap'),
          isTrue,
        );

        final survivingIds = <int>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = vm.engine.grid[r][c];
            expect(t, isNotNull);
            expect(t!.isGem, isTrue);
            survivingIds.add(t.id);
          }
        }
        expect(survivingIds.length, 64);
        expect(survivingIds.contains(orbId), isFalse);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Tier 2 — FA-2 Edge Cases: Pointer Input, Multi-Touch, Pause & Advisor',
      () {
    testWidgets(
      'T2-FA2-01 (BUG-10): Ambiguous diagonal & exact 45-deg drags do not swap and suppress accidental tap selection after >0.15*cellSize excursion',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        harness.seedGrid(_tokensToRows(tokens));

        final cellSize = harness.boardRect(tester).width / 8.0;
        expect(cellSize, greaterThan(30.0));

        // 1) Ambiguous diagonal drag (dx=22, dy=20 -> ratio 1.10 < 1.25)
        final start1 = harness.cellCenter(tester, 3, 3);
        final g1 = await tester.startGesture(start1);
        await tester.pump(const Duration(milliseconds: 16));
        await g1.moveTo(start1 + const Offset(22, 20));
        await tester.pump(const Duration(milliseconds: 16));

        expect(vm.activeSwaps, isEmpty);
        await g1.up();
        await tester.pump(const Duration(milliseconds: 16));

        // Excursion was ~29.7px > 0.15 * cellSize (~6.6px) -> must NOT tap-select!
        expect(vm.selectedCell, isNull);
        expect(vm.activeSwaps, isEmpty);
        expect(vm.engine.score, 0);

        // 2) Exact 45-deg drag (dx=20, dy=20)
        final start2 = harness.cellCenter(tester, 4, 4);
        final g2 = await tester.startGesture(start2);
        await tester.pump(const Duration(milliseconds: 16));
        await g2.moveTo(start2 + const Offset(20, 20));
        await tester.pump(const Duration(milliseconds: 16));

        // Smooth 45-deg tie-break should keep non-zero preview without swapping.
        expect(vm.activeSwaps, isEmpty);
        expect(vm.dragPreviewOffsetCells, isNot(Offset.zero));

        await g2.up();
        await tester.pump(const Duration(milliseconds: 16));

        expect(vm.selectedCell, isNull);
        expect(vm.activeSwaps, isEmpty);
        expect(vm.engine.score, 0);
      },
    );

    testWidgets(
      'T2-FA2-02 (BUG-10): Multi-touch ignores secondary finger and preserves primary drag origin to complete (2,2)<->(2,3) swap',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        // Valid vertical Ruby match at (1,3),(2,3),(3,3) via swap (2,2)->(2,3).
        tokens[1][3] = 'R';
        tokens[2][2] = 'R';
        tokens[2][3] = 'A';
        tokens[3][3] = 'R';
        tokens[4][3] = 'T';
        harness.seedGrid(_tokensToRows(tokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final finger1 = await tester.startGesture(
          harness.cellCenter(tester, 2, 2),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.dragOriginCoord, const GridCoord(2, 2));

        // Secondary finger presses (5,5) while finger 1 is active.
        final finger2 = await tester.startGesture(
          harness.cellCenter(tester, 5, 5),
        );
        await tester.pump(const Duration(milliseconds: 16));

        // Primary drag origin must NOT be overwritten by finger 2.
        expect(vm.dragOriginCoord, const GridCoord(2, 2));

        await finger1.moveTo(harness.cellCenter(tester, 2, 3));
        await tester.pump(const Duration(milliseconds: 16));

        await finger2.up();
        await finger1.up();
        await harness.settleBoard(tester);

        expect(vm.engine.score, greaterThanOrEqualTo(50));
        expect(vm.selectedCell, isNull);
      },
    );

    testWidgets(
      'T2-FA2-03 (BUG-10): Pointer cancel on (3,3) clears drag origin and leaves vm.selectedCell == null without swapping',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final gesture = await tester.startGesture(
          harness.cellCenter(tester, 3, 3),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.dragOriginCoord, const GridCoord(3, 3));

        await gesture.cancel();
        await tester.pump(const Duration(milliseconds: 16));

        expect(vm.selectedCell, isNull);
        expect(vm.dragOriginCoord, isNull);
        expect(vm.activeSwaps, isEmpty);
        expect(vm.engine.score, 0);
      },
    );

    testWidgets(
      'T2-FA2-04 (BUG-10): Pointer input is ignored during stageTransitionPause and while vm.isPaused == true without queuing moves or mutating board',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Swap 1: PowerBlaster + PowerBlaster (25*25 = 625 pts, well under 2500).
        final tokens1 = _basePlayableNonMatchingTokens();
        harness.seedGrid(
          _tokensToRows(tokens1),
          specials: <GridCoord, SpecialType>{
            const GridCoord(2, 2): SpecialType.powerBlaster,
            const GridCoord(2, 3): SpecialType.powerBlaster,
          },
        );
        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(2, 3),
        );
        await harness.settleBoard(tester);

        // Swap 2: SuperNova + PowerBlaster centered at (4,5) clears rows 2..6
        // and cols 3..7 (55*40 = 2200 pts -> total >= 2825 >= 2500), while
        // leaving rows 0..1, cols 0..2 untouched with valid move (1,0)<->(0,0).
        final tokens2 = _basePlayableNonMatchingTokens();
        tokens2[0][1] = 'R';
        tokens2[0][2] = 'R';
        tokens2[1][0] = 'R';
        harness.seedGrid(
          _tokensToRows(tokens2),
          specials: <GridCoord, SpecialType>{
            const GridCoord(4, 4): SpecialType.superNova,
            const GridCoord(4, 5): SpecialType.powerBlaster,
          },
        );
        await harness.swipeCells(
          tester,
          const GridCoord(4, 4),
          const GridCoord(4, 5),
        );

        // Advance until stageTransitionPause begins.
        var waited = Duration.zero;
        while (vm.stageTransitionPause <= 0 &&
            waited < const Duration(seconds: 3)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }
        expect(vm.stageTransitionPause, greaterThan(0));
        harness.expectBannerVisible('STAGE 1 CLEAR!');

        // Attempt pointer swipe & tap during stageTransitionPause.
        await harness.swipeCells(
          tester,
          const GridCoord(1, 0),
          const GridCoord(0, 0),
        );
        await harness.tapCell(tester, const GridCoord(0, 0));
        expect(vm.selectedCell, isNull);
        expect(vm.dragOriginCoord, isNull);
        expect(vm.activeSwaps, isEmpty);

        // Complete transition to Stage 2 and settle.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 900));
        await harness.settleBoard(tester);
        expect(vm.engine.stage, 2);

        final stage2ProgressAfterTransition = vm.engine.stageProgress;
        final stage2ScoreAfterTransition = vm.engine.score;
        await harness.pumpRealTime(tester, const Duration(milliseconds: 400));
        expect(vm.engine.stageProgress, stage2ProgressAfterTransition);
        expect(vm.engine.score, stage2ScoreAfterTransition);
        expect(vm.activeSwaps, isEmpty);

        // Part B: Mid-drag pause & pointer rejection while vm.isPaused == true.
        final move = harness.findAnyValidMove()!;
        final midDrag = await tester.startGesture(
          harness.cellCenter(tester, move.a.row, move.a.col),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await midDrag.moveTo(
          Offset.lerp(
            harness.cellCenter(tester, move.a.row, move.a.col),
            harness.cellCenter(tester, move.b.row, move.b.col),
            0.18,
          )!,
        );
        await tester.pump(const Duration(milliseconds: 16));

        // Pause app lifecycle while drag is active.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.isPaused, isTrue);
        expect(vm.dragPreviewOffsetCells, Offset.zero);
        expect(vm.dragOriginCoord, isNull);

        await midDrag.up();
        await tester.pump(const Duration(milliseconds: 16));

        // Attempt another swap & tap while paused -> must be ignored.
        await harness.swipeCells(tester, move.a, move.b);
        await harness.tapCell(tester, move.a);
        expect(vm.selectedCell, isNull);
        expect(vm.activeSwaps, isEmpty);
        expect(vm.engine.score, stage2ScoreAfterTransition);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump(const Duration(milliseconds: 40));
        expect(vm.isPaused, isFalse);
        expect(vm.engine.score, stage2ScoreAfterTransition);
      },
    );

    test(
      'T2-FA2-05 (BUG-14): MoveAdvisorAlgorithm.scoreMove scores PowerBlaster and Blitz +10s gem swapped INTO a 3-match higher than a plain gem',
      () {
        List<List<Tile?>> buildBoard({
          SpecialType specialAtA = SpecialType.none,
          int bonusSecondsAtA = 0,
        }) {
          final tokens = _baseDeadlockTokens();
          // Vertical Ruby 3-match at (1,2),(2,2),(3,2) when (2,1) swaps -> (2,2)
          tokens[1][2] = 'R';
          tokens[2][1] = 'R';
          tokens[2][2] = 'A';
          tokens[3][2] = 'R';
          tokens[4][2] = 'T';

          const colorMap = <String, GemColor>{
            'R': GemColor.ruby,
            'T': GemColor.topaz,
            'C': GemColor.citrine,
            'E': GemColor.emerald,
            'S': GemColor.sapphire,
            'A': GemColor.amethyst,
            'D': GemColor.diamond,
          };
          var id = 1;
          return List<List<Tile?>>.generate(
            8,
            (r) => List<Tile?>.generate(8, (c) {
              final isA = r == 2 && c == 1;
              return Tile(
                id: id++,
                kind: CellKind.gem,
                color: colorMap[tokens[r][c]]!,
                special: isA ? specialAtA : SpecialType.none,
                bonusSeconds: isA ? bonusSecondsAtA : 0,
              );
            }),
          );
        }

        const move = MovePair(GridCoord(2, 1), GridCoord(2, 2));

        final plainClassicScore = MoveAdvisorAlgorithm.scoreMove(
          buildBoard(),
          move,
          mode: GameMode.classic,
        );
        final blasterClassicScore = MoveAdvisorAlgorithm.scoreMove(
          buildBoard(specialAtA: SpecialType.powerBlaster),
          move,
          mode: GameMode.classic,
        );
        expect(plainClassicScore, greaterThan(0));
        expect(blasterClassicScore, greaterThan(plainClassicScore + 300.0));

        final plainBlitzScore = MoveAdvisorAlgorithm.scoreMove(
          buildBoard(),
          move,
          mode: GameMode.blitz,
        );
        final timeGemBlitzScore = MoveAdvisorAlgorithm.scoreMove(
          buildBoard(bonusSecondsAtA: 10),
          move,
          mode: GameMode.blitz,
        );
        expect(plainBlitzScore, greaterThan(0));
        expect(timeGemBlitzScore, greaterThan(plainBlitzScore + 500.0));
      },
    );
  });

  group('Tier 2 — FA-3 Edge Cases: Classic Overflow/Deadlock/Queue & Zen', () {
    testWidgets(
      'T2-FA3-01: Classic Stage 1 multi-stage excess overflow (score >= 7800) advances past Stage 2 cleanly without leaving HUD >100% stuck',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Deterministic 5-step cascade (1x -> 2x -> 3x -> 4x -> 5x) where step
        // 4 (5x) matches 3 Ruby/Diamond SuperNovas at (2,5),(2,6),(2,7),
        // scoring > 7800 points in a single Stage 1 turn (target 2500 + 5000).
        final tokens = _baseDeadlockTokens();
        // Step 0 (1x): vertical match in col 0 at (5,0),(6,0),(7,0) via (6,1)->(6,0)
        tokens[5][0] = 'R';
        tokens[6][0] = 'A';
        tokens[7][0] = 'R';
        tokens[6][1] = 'R';
        tokens[3][0] = 'A';
        tokens[4][0] = 'S';

        // Step 1 (2x): (2,0)=T drops 3 rows to (5,0), matching (5,1)=T,(5,2)=T
        tokens[2][0] = 'T';
        tokens[5][1] = 'T';
        tokens[5][2] = 'T';

        // Step 2 (3x): (3,2)=C drops 1 row to (4,2), matching (4,3)=C,(4,4)=C
        tokens[3][1] = 'T';
        tokens[3][2] = 'C';
        tokens[4][3] = 'C';
        tokens[4][4] = 'C';
        tokens[4][5] = 'A';

        // Step 3 (4x): (2,4)=E drops 1 row to (3,4), matching (3,5)=E,(3,6)=E
        tokens[2][4] = 'E';
        tokens[3][5] = 'E';
        tokens[3][6] = 'E';

        // Step 4 (5x): (1,5)=D(SN),(1,6)=D(SN) drop 1 row to join (2,7)=D(SN)
        tokens[0][6] = 'C';
        tokens[1][5] = 'D';
        tokens[1][6] = 'D';
        tokens[2][7] = 'D';

        harness.seedGrid(
          _tokensToRows(tokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(1, 5): SpecialType.superNova,
            const GridCoord(1, 6): SpecialType.superNova,
            const GridCoord(2, 7): SpecialType.superNova,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        await harness.swipeCells(
          tester,
          const GridCoord(6, 1),
          const GridCoord(6, 0),
        );

        // Wait for cascades to finish and stageTransitionPause to trigger.
        var waited = Duration.zero;
        while (vm.stageTransitionPause <= 0 &&
            waited < const Duration(seconds: 6)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }

        expect(vm.engine.score, greaterThanOrEqualTo(7800));
        expect(vm.stageTransitionPause, greaterThan(0));
        harness.expectBannerVisible('STAGE 1 CLEAR!');

        await harness.pumpRealTime(tester, const Duration(milliseconds: 900));
        await harness.settleBoard(tester);

        // Must have skipped past Stage 2 (2500 + 5000 = 7500) to Stage 3+
        // with remaining progress strictly below stageTarget!
        expect(vm.engine.stage, greaterThanOrEqualTo(3));
        expect(vm.engine.stageProgress, lessThan(vm.engine.stageTarget));
        expect(find.text('STG ${vm.engine.stage}'), findsOneWidget);
        expect(
          find.text('${vm.engine.stageProgress} / ${vm.engine.stageTarget}'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2-FA3-02: Classic deadlock displays GameOverModal (NO MORE MOVES) and blocks subsequent board pointer swaps/taps',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        var reachedGameOver = false;
        for (var attempt = 0; attempt < 25; attempt++) {
          final tokens = _baseDeadlockTokens();
          tokens[1][1] = 'R';
          tokens[2][0] = 'R';
          harness.seedGrid(_tokensToRows(tokens));
          expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

          await harness.swipeCells(
            tester,
            const GridCoord(1, 1),
            const GridCoord(1, 0),
          );
          await harness.settleBoard(tester);

          if (vm.engine.isGameOver) {
            reachedGameOver = true;
            break;
          }
        }

        expect(reachedGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.noMoreMoves);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NO MORE MOVES'), findsOneWidget);

        final scoreAtGameOver = vm.engine.score;
        final gridSnapshot = [
          for (var r = 0; r < 8; r++)
            [for (var c = 0; c < 8; c++) vm.engine.grid[r][c]?.id],
        ];

        // Attempt pointer tap & swipe across board center while modal is up.
        await tester.tapAt(harness.cellCenter(tester, 3, 3));
        await tester.pump(const Duration(milliseconds: 40));
        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 400));

        expect(vm.engine.score, scoreAtGameOver);
        expect(vm.activeSwaps, isEmpty);
        expect(vm.selectedCell, isNull);
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(vm.engine.grid[r][c]?.id, gridSnapshot[r][c]);
          }
        }
      },
    );

    testWidgets(
      'T2-FA3-03 (BUG-11): Queued moves buffered right as Classic Stage 1 clears are discarded on stage transition and never fire on Stage 2',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final baseTokens = _baseDeadlockTokens();
        harness.seedGrid(
          _tokensToRows(baseTokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.prismaticOrb,
            const GridCoord(3, 4): SpecialType.prismaticOrb,
          },
        );

        // Start stage-clearing swap (2880 >= 2500).
        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );

        // While Stage 1 swap is animating (columns busy), buffer 2 moves.
        expect(vm.activeSwaps, isNotEmpty);
        await harness.swipeCells(
          tester,
          const GridCoord(0, 0),
          const GridCoord(0, 1),
        );
        await harness.swipeCells(
          tester,
          const GridCoord(1, 0),
          const GridCoord(1, 1),
        );

        // Advance until stageTransitionPause begins, then clear audio log so
        // only Stage 2 post-transition events are observed.
        var waited = Duration.zero;
        while (vm.stageTransitionPause <= 0 &&
            waited < const Duration(seconds: 3)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }
        expect(vm.stageTransitionPause, greaterThan(0));
        harness.audioChannel.clearLogs();

        // Transition to Stage 2 and pump generously after settling.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 900));
        await harness.settleBoard(tester);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 500));

        expect(vm.engine.stage, 2);
        expect(vm.engine.score, 2880);
        expect(vm.engine.stageProgress, 380);
        expect(
          harness.audioChannel.playSoundCalls.where(
            (c) => c.type == 'swapWhoosh' || c.type == 'invalidThud',
          ),
          isEmpty,
        );
      },
    );

    testWidgets(
      'T2-FA3-04: Endless Zen rapid AMBIENT ON/OFF toggling and Zen->Classic->Zen switching keeps MockAudioChannel.setConfigCalls.last zenMode accurate',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        expect(vm.engine.mode, GameMode.zen);
        expect(harness.audioChannel.setConfigCalls.last.zenMode, isTrue);

        // Rapidly toggle AMBIENT OFF <-> ON 4 times on Zen HUD.
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('AMBIENT OFF'));
          await tester.pump(const Duration(milliseconds: 40));
          expect(find.text('AMBIENT ON'), findsOneWidget);
          expect(harness.audioChannel.setConfigCalls.last.ambientEnabled, isTrue);
          expect(harness.audioChannel.setConfigCalls.last.zenMode, isTrue);

          await tester.tap(find.text('AMBIENT ON'));
          await tester.pump(const Duration(milliseconds: 40));
          expect(find.text('AMBIENT OFF'), findsOneWidget);
          expect(
            harness.audioChannel.setConfigCalls.last.ambientEnabled,
            isFalse,
          );
          expect(harness.audioChannel.setConfigCalls.last.zenMode, isTrue);
        }

        // Switch Zen -> Classic
        await harness.selectMode(tester, GameMode.classic);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));
        expect(vm.engine.mode, GameMode.classic);
        expect(harness.audioChannel.setConfigCalls.last.zenMode, isFalse);

        // Switch Classic -> Zen
        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));
        expect(vm.engine.mode, GameMode.zen);
        expect(harness.audioChannel.setConfigCalls.last.zenMode, isTrue);
      },
    );

    testWidgets(
      'T2-FA3-05: Endless Zen deadlock with special gems preserves special tiles across BOARD REFRESHED auto-rescramble and keeps isGameOver == false',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        var refreshed = false;
        int? blasterId;
        int? crossNovaId;

        for (var attempt = 0; attempt < 25; attempt++) {
          final tokens = _baseDeadlockTokens();
          tokens[1][1] = 'R';
          tokens[2][0] = 'R';

          harness.seedGrid(
            _tokensToRows(tokens),
            specials: <GridCoord, SpecialType>{
              const GridCoord(4, 3): SpecialType.powerBlaster,
              const GridCoord(6, 6): SpecialType.crossNova,
            },
          );
          blasterId = vm.engine.grid[4][3]!.id;
          crossNovaId = vm.engine.grid[6][6]!.id;
          expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

          await harness.swipeCells(
            tester,
            const GridCoord(1, 1),
            const GridCoord(1, 0),
          );
          await harness.settleBoard(tester);

          if (harness.bannerTextFinder('BOARD REFRESHED').evaluate().isNotEmpty) {
            refreshed = true;
            break;
          }
        }

        expect(refreshed, isTrue);
        expect(vm.engine.isGameOver, isFalse);
        harness.expectBannerVisible('BOARD REFRESHED');

        final survivingSpecials = <int, SpecialType>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = vm.engine.grid[r][c]!;
            if (t.isSpecial) {
              survivingSpecials[t.id] = t.special;
            }
          }
        }
        expect(survivingSpecials[blasterId], SpecialType.powerBlaster);
        expect(survivingSpecials[crossNovaId], SpecialType.crossNova);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
      },
    );
  });
}
