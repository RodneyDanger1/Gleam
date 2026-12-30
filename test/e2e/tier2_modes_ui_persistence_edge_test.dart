import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/domain/algorithms/pacing_director.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';

import 'e2e_harness.dart';

/// Base 8x8 gem grid with zero pre-existing matches and zero valid moves.
const List<String> _deadlockBaseRows = <String>[
  'R T C E S A D R',
  'C E S A D R T C',
  'S A D R T C E S',
  'D R T C E S A D',
  'T C E S A D R T',
  'E S A D R T C E',
  'A D R T C E S A',
  'R T C E S A D R',
];

String _gemCode(GemColor color) {
  return switch (color) {
    GemColor.ruby => 'R',
    GemColor.topaz => 'T',
    GemColor.citrine => 'C',
    GemColor.emerald => 'E',
    GemColor.sapphire => 'S',
    GemColor.amethyst => 'A',
    GemColor.diamond => 'D',
  };
}

/// Seeds a clean board with a single guaranteed top-row match of [color] via
/// swapping `(0, 2) <-> (1, 2)` without creating any other valid move.
void _seedSingleTopMatch(
  PrismE2EHarness harness,
  GemColor color, {
  Map<GridCoord, int>? bonusSeconds,
  Map<GridCoord, SpecialType>? specials,
}) {
  final c = _gemCode(color);
  final swapAlt = color == GemColor.topaz ? 'C' : 'T';
  final guard3 = color == GemColor.emerald ? 'D' : 'E';
  final guard21 = swapAlt == 'E' ? 'S' : 'E';
  final guard23 = swapAlt == 'A' ? 'S' : 'A';
  final guard12 = swapAlt == 'D' ? 'S' : 'D';

  final rows = List<String>.from(_deadlockBaseRows);
  rows[0] = '$c $c $swapAlt $guard3 S A D R';
  rows[1] = 'C $guard21 $c $guard23 D R T C';
  rows[2] = 'S A $guard12 R T C E S';

  harness.seedGrid(
    rows,
    bonusSeconds: bonusSeconds,
    specials: specials,
  );
}

/// Seeds a deterministic 2-step vertical cascade:
/// Swapping `(2, 2) <-> (3, 2)` clears `(3, 0)..(3, 2)` (`R`), then `(2, 0)`
/// (`S`) drops onto `(3, 0)` to match `(2, 0)-(4, 0)` (`S`) as `'GOOD!'`.
void _seedTwoStepCascade(PrismE2EHarness harness) {
  harness.seedGrid(const [
    'R T C E S A D R',
    'S E S A D R T C',
    'S A R R T C E S',
    'R R T C E S A D',
    'S C E S A D R T',
    'E S A D R T C E',
    'A D R T C E S A',
    'R T C E S A D R',
  ]);
}

/// Constructs a 4-card prefix in `currentHand` such that matching
/// `GemColor.emerald` on the 5th swap yields [targetRank].
List<GemColor> _fourCardPrefixForEmerald(PokerRank targetRank) {
  return switch (targetRank) {
    PokerRank.onePair => const [
        GemColor.ruby,
        GemColor.topaz,
        GemColor.citrine,
        GemColor.emerald,
      ],
    PokerRank.twoPair => const [
        GemColor.ruby,
        GemColor.ruby,
        GemColor.topaz,
        GemColor.emerald,
      ],
    PokerRank.threeOfAKind => const [
        GemColor.ruby,
        GemColor.topaz,
        GemColor.emerald,
        GemColor.emerald,
      ],
    PokerRank.fullHouse => const [
        GemColor.ruby,
        GemColor.ruby,
        GemColor.emerald,
        GemColor.emerald,
      ],
    PokerRank.fourOfAKind => const [
        GemColor.ruby,
        GemColor.emerald,
        GemColor.emerald,
        GemColor.emerald,
      ],
    PokerRank.fiveOfAKind => const [
        GemColor.emerald,
        GemColor.emerald,
        GemColor.emerald,
        GemColor.emerald,
      ],
    PokerRank.flush || PokerRank.highCard => const [
        GemColor.ruby,
        GemColor.topaz,
        GemColor.citrine,
        GemColor.sapphire,
      ],
  };
}

void main() {
  group('Tier 2 — FA-4: Blitz Speed Mode & Concurrent Play Edge Cases', () {
    testWidgets(
      'T2-FA4-01 (BUG-9): invalid swap in Blitz reverts, plays invalidThud, resets speedMultiplier, blocks during 0.25s lock, and resumes after 0.3s',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Two valid matches in cols {2,5} to raise speedMultiplier 1 -> 2,
        // plus an isolated third valid match at (3,2) <-> (4,2) and non-matching
        // pair at (6,0) <-> (6,1).
        harness.seedGrid(const [
          'R R T E S A C C',
          'C E R A D C T E',
          'S A D R T E S A',
          'D R T C E S A D',
          'T T C S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);

        await harness.swipeCells(
          tester,
          const GridCoord(0, 5),
          const GridCoord(1, 5),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 2);
        expect(find.text('x2'), findsOneWidget);

        // Clear audio logs, remember tile IDs at (6,0) & (6,1), then trigger invalid swap.
        final id60 = vm.engine.grid[6][0]!.id;
        final id61 = vm.engine.grid[6][1]!.id;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(6, 0),
          const GridCoord(6, 1),
          steps: 2,
        );

        // Pump until invalid swap enters revert + activates 0.25s penalty lock (~160ms).
        await harness.pumpRealTime(tester, const Duration(milliseconds: 160));
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('invalidThud'),
        );
        expect(vm.engine.speedMultiplier, 1);
        expect(find.text('x1'), findsOneWidget);
        expect(vm.engine.inputPenaltyLockRemaining, greaterThan(0.0));

        // Wait for revert to finish (~160ms) while penalty lock is still active (~0.09s left).
        await harness.pumpRealTime(tester, const Duration(milliseconds: 160));
        expect(vm.engine.grid[6][0]!.id, id60);
        expect(vm.engine.grid[6][1]!.id, id61);
        expect(vm.engine.inputPenaltyLockRemaining, greaterThan(0.0));

        // Swaps during the 0.25s penalty lock must be blocked (neither active nor queued).
        final scoreBeforeBlocked = vm.engine.score;
        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
          steps: 1,
        );
        expect(vm.activeSwaps, isEmpty);

        // Wait 0.3s so penalty lock fully expires, verify blocked move did not fire.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 300));
        expect(vm.engine.inputPenaltyLockRemaining, 0.0);
        expect(vm.engine.score, scoreBeforeBlocked);

        // Swaps resume cleanly after penalty lock expires.
        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.score, greaterThan(scoreBeforeBlocked));
      },
    );

    testWidgets(
      'T2-FA4-02: Blitz speed flame decays cleanly across the 1.65s boundary (1.50s increments, 1.70s resets to x1)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);
        harness.seedGrid(const [
          'R R T E S A C C',
          'C E R A D C T E',
          'S A D R T E S A',
          'D R T C E S A D',
          'T T C S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);

        // First valid swap sets active window (`timeSinceLastMatch = 0` on resolve).
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 1);

        // Advance until timeSinceLastMatch reaches ~1.34s so 2nd swap (0.155s) resolves at ~1.50s <= 1.65s.
        while (vm.engine.timeSinceLastMatch < 1.34) {
          await tester.pump(const Duration(milliseconds: 40));
        }

        await harness.swipeCells(
          tester,
          const GridCoord(0, 5),
          const GridCoord(1, 5),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 2);
        expect(find.text('x2'), findsOneWidget);

        // Wait 1.70s without matching -> speedMultiplier resets to 1 and HUD shows x1.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 1700));
        expect(vm.engine.speedMultiplier, 1);
        expect(find.text('x1'), findsOneWidget);
      },
    );

    testWidgets(
      'T2-FA4-03 (BUG-9): concurrent Blitz column isolation keeps {0,1} locked when {5,6} settles and prevents premature mid-air matches in {2,3}',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Part A: {5,6} short drop vs {0,1} active swap/flash.
        // Cols {0,1}: (0,0)=S, (1,0)=S, (2,0)=C, (2,1)=S -> swap (2,1) <-> (2,0)
        // Cols {5,6}: (0,5)=R, (1,5)=R, (2,5)=T, (2,6)=R -> swap (2,6) <-> (2,5)
        harness.seedGrid(const [
          'S T C E S R D R',
          'S E S A D R T C',
          'C S D R T T R S',
          'D R T C E S A D',
          'T C E S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);

        // Trigger {5,6} first, then pump 480ms so {5,6} is mid-fall (~250ms from landing).
        await harness.swipeCells(
          tester,
          const GridCoord(2, 6),
          const GridCoord(2, 5),
          steps: 2,
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 480));

        // Now trigger {0,1} while {5,6} is about to settle.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
          steps: 2,
        );
        expect(vm.lockedColumns.contains(0), isTrue);
        expect(vm.lockedColumns.contains(1), isTrue);

        // Pump until {5,6} settles completely while {0,1} is still active.
        var guard = 0;
        while (
            vm.fallingTiles.values.any((f) => f.col == 5 || f.col == 6) &&
                guard < 40) {
          await tester.pump(const Duration(milliseconds: 16));
          guard++;
        }
        expect(
          vm.activeSwaps.any((s) => s.a.col <= 1 || s.b.col <= 1) ||
              vm.activeFlashes.any((f) => f.affectedCols.contains(0)),
          isTrue,
        );
        expect(vm.lockedColumns.contains(0), isTrue);
        expect(vm.lockedColumns.contains(1), isTrue);

        await harness.settleBoard(tester);
        expect(vm.lockedColumns, isEmpty);

        // Part B: Mid-air columns {2,3} must never match prematurely when {5,6} settles.
        // Cols {5,6}: (0,5)=R, (1,5)=R, (2,5)=T, (2,6)=R -> swap (2,6)<->(2,5)
        // Col 2: (4,2)=T, (5,2)=R, (6,2)=R, (7,2)=T, (7,3)=R, (7,4)=T -> swap (7,3)<->(7,2)
        // Once (5,2)-(7,2) clear, (4,2)=T falls to (7,2) aligning with (7,3)=T & (7,4)=T!
        harness.seedGrid(const [
          'R T C E S R D R',
          'C E S A D R T C',
          'S A D R T T R S',
          'D R T C E S A D',
          'T C T S A D R T',
          'E S R D R T C E',
          'A D R T C E S A',
          'R T T R T A D R',
        ]);

        // Start {5,6} first, wait 140ms, then start {2,3} so {5,6} settles while col 2 is still falling.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 6),
          const GridCoord(2, 5),
          steps: 2,
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 140));

        await harness.swipeCells(
          tester,
          const GridCoord(7, 3),
          const GridCoord(7, 2),
          steps: 2,
        );

        // Step frame-by-frame until col 2 finishes falling; assert (7,2)-(7,4) NEVER flashes while col 2 is mid-air.
        var observedMidAirCol2 = false;
        for (var i = 0; i < 80; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final col2Falling = vm.fallingTiles.values.any((f) => f.col == 2);
          if (col2Falling) {
            observedMidAirCol2 = true;
            final prematureFlash = vm.activeFlashes.any(
              (f) =>
                  f.cells.contains(const GridCoord(7, 2)) &&
                  f.cells.contains(const GridCoord(7, 3)) &&
                  f.cells.contains(const GridCoord(7, 4)),
            );
            expect(
              prematureFlash,
              isFalse,
              reason:
                  'Mid-air column 2 must not trigger horizontal cascade with {3,4} before landing.',
            );
          } else if (observedMidAirCol2) {
            break;
          }
        }
        expect(observedMidAirCol2, isTrue);

        await harness.settleBoard(tester);
        expect(vm.isBoardFullyIdle, isTrue);
      },
    );

    testWidgets(
      'T2-FA4-04 (BUG-9): concurrent Blitz invalid swap next to an active match/cascade never leaves a null hole on grid',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Valid cascade in col 2..3 via (2,3) <-> (3,3) or vertical in col 2,
        // right next to an invalid swap (4,0) <-> (4,1).
        harness.seedGrid(const [
          'R T C E S A D R',
          'C E S A D R T C',
          'S A D R T C E S',
          'D R R T E S A D',
          'T C E S A D R T',
          'E S R D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        // Adjust (3,2)=R,(3,3)=T,(4,2)=R? Wait: let's set valid vertical match in col 2:
        // (4,2)=R, (5,2)=R, (6,2)=T, (6,3)=R -> swap (6,3) <-> (6,2),
        // while (4,0)=T <-> (4,1)=C is invalid right next to it!
        harness.seedGrid(const [
          'R T C E S A D R',
          'C E S A D R T C',
          'S A D R T C E S',
          'D R T C E S A D',
          'T C R S A D R T',
          'E S R D R T C E',
          'A D T R C E S A',
          'R T C E S A D R',
        ]);

        // Start valid match in {2,3}, then immediately start invalid swap in {0,1}.
        await harness.swipeCells(
          tester,
          const GridCoord(6, 3),
          const GridCoord(6, 2),
          steps: 2,
        );
        await harness.swipeCells(
          tester,
          const GridCoord(4, 0),
          const GridCoord(4, 1),
          steps: 2,
        );

        // Check on every tick that columns {0,1} never contain a null cell while reverting.
        for (var i = 0; i < 60 && !vm.isBoardFullyIdle; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          for (var r = 0; r < 8; r++) {
            expect(vm.engine.grid[r][0], isNotNull);
            expect(vm.engine.grid[r][1], isNotNull);
          }
        }

        await harness.settleBoard(tester);
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(
              vm.engine.grid[r][c],
              isNotNull,
              reason: 'Cell ($r, $c) must not be null after concurrent revert.',
            );
          }
        }
      },
    );

    testWidgets(
      'T2-FA4-05 (BUG-15): Blitz timeUp triggered mid-swap does not mutate vm.engine.score behind GameOverModal after high score is persisted',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);
        _seedSingleTopMatch(harness, GemColor.ruby);

        // Advance timer down to ~0.07s remaining (less than 0.155s swap animation).
        while (vm.engine.remainingSeconds > 0.07) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(vm.engine.isGameOver, isFalse);

        // Start a valid swap mid-animation as clock expires.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
          steps: 1,
        );

        // Pump until timeUp fires.
        var guard = 0;
        while (!vm.engine.isGameOver && guard < 20) {
          await tester.pump(const Duration(milliseconds: 20));
          guard++;
        }
        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.timeUp);
        final scoreAtGameOver = vm.engine.score;

        // Continue pumping past swap/flash/fall completion (1.0s).
        await harness.pumpRealTime(tester, const Duration(seconds: 1));

        expect(
          vm.engine.score,
          scoreAtGameOver,
          reason:
              'In-flight swaps/flashes must not mutate score after GameOver.',
        );
        expect(vm.highScores[GameMode.blitz], vm.engine.score);

        final rawScores = harness.storageChannel.store['high_scores_v1'];
        if (rawScores != null) {
          final decoded = jsonDecode(rawScores) as Map<String, dynamic>;
          expect(decoded['blitz'] ?? 0, vm.engine.score);
        }

        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(
          find.descendant(
            of: harness.gameOverModalFinder,
            matching: find.text('${vm.engine.score}'),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('Tier 2 — FA-5: Crystal Excavation & Ice-Column Defense Edge Cases',
      () {
    testWidgets(
      'T2-FA5-01: Excavation 2-HP stone drops 2 -> 1 on first adjacent match, then clears (+75 pts) on second match',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Stone (hp: 2) at (5,0), adjacent to match (4,0)-(4,2) via (3,2) <-> (4,2).
        // Second stone at (6,7) inside depthLineRow (rows 0..6) keeps depth scroll from firing on the 2nd clear.
        final rows = List<String>.from(_deadlockBaseRows);
        rows[2] = 'S A D R T C E S';
        rows[3] = 'D R T C E S A D';
        rows[4] = 'T T C S A D R T';
        harness.seedGrid(
          rows,
          stones: {
            const GridCoord(5, 0): 2,
            const GridCoord(6, 7): 2,
          },
        );

        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
        );
        await harness.settleBoard(tester);

        // Hit 1: hp == 1, stone still on board, no +75 destruction bonus yet.
        expect(vm.engine.grid[5][0]?.kind, CellKind.stone);
        expect(vm.engine.grid[5][0]?.hp, 1);

        final scoreAfterFirstHit = vm.engine.score;

        // Re-seed rows 0..4 with another adjacent match at (4,0)-(4,2) while keeping (5,0) stone(hp: 1).
        final rows2 = List<String>.from(_deadlockBaseRows);
        rows2[2] = 'S A D R T C E S';
        rows2[3] = 'D R T C E S A D';
        rows2[4] = 'T T C S A D R T';
        harness.seedGrid(
          rows2,
          stones: {
            const GridCoord(5, 0): vm.engine.grid[5][0]!.hp,
            const GridCoord(6, 7): 2,
          },
        );

        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
        );
        await harness.settleBoard(tester);

        // Hit 2: stone clears and awards +75 pts (plus >= 50 match pts = >= 125).
        expect(vm.engine.grid[5][0]?.kind, isNot(CellKind.stone));
        expect(vm.engine.score - scoreAfterFirstHit, greaterThanOrEqualTo(125));
      },
    );

    testWidgets(
      'T2-FA5-02: Excavation depth line row boundary clears rows 0..6, triggers +100m/+30s scroll, and moves row 7 obstacle to row 4',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Sole obstacle in rows 0..6 is 1-HP dirt at (4,0); row 7 has 2-HP stone at (7,5).
        final rows = List<String>.from(_deadlockBaseRows);
        rows[2] = 'S A D R T C E S';
        rows[3] = 'D D T C E S A D';
        rows[4] = 'T C E S A D R T';
        harness.seedGrid(
          rows,
          dirt: {const GridCoord(4, 0)},
          stones: {const GridCoord(7, 5): 2},
        );

        final row7StoneId = vm.engine.grid[7][5]!.id;
        final timerBefore = vm.engine.remainingSeconds;

        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.depthMeters, 100);
        expect(vm.engine.excavationLevel, 2);
        expect(vm.engine.remainingSeconds, greaterThan(timerBefore + 25.0));
        expect(find.textContaining('DEPTH 100m •'), findsOneWidget);

        // Row 7's stone must have scrolled upward by 3 rows to row 4.
        expect(vm.engine.grid[4][5]?.id, row7StoneId);
        expect(vm.engine.grid[4][5]?.kind, CellKind.stone);
        expect(vm.engine.grid[4][5]?.hp, 2);
      },
    );

    testWidgets(
      'T2-FA5-03: Excavation timer hitting 0 after depth scroll shows TIME UP! and Depth: 100m on GameOverModal',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        final rows = List<String>.from(_deadlockBaseRows);
        rows[2] = 'S A D R T C E S';
        rows[3] = 'D D T C E S A D';
        rows[4] = 'T C E S A D R T';
        harness.seedGrid(
          rows,
          dirt: {const GridCoord(4, 0)},
          stones: {const GridCoord(7, 7): 2},
        );

        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.depthMeters, 100);

        // Advance remaining ~119s clock in 40ms steps until timer hits 0.
        var guard = 0;
        while (!vm.engine.isGameOver && guard < 3500) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.timeUp);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('TIME UP!'), findsOneWidget);
        expect(find.text('Depth: 100m'), findsOneWidget);
      },
    );

    testWidgets(
      'T2-FA5-04: Ice-Defense critical recovery cancels FROST WARNING! when col 0 is matched ~4s into countdown',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.iceDefense);

        // Vertical 3-match in col 0 via (2,1) <-> (2,0).
        harness.seedGrid(const [
          'R T C E S A D R',
          'R E S A D R T C',
          'T R D R T C E S',
          'D A T C E S A D',
          'T C E S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        vm.engine.iceHeight[0] = 7;
        vm.engine.iceProgress[0] = 0.98;

        // Tick until col 0 crosses 7 -> 8 and activates the 6s critical warning.
        var guard = 0;
        while (vm.engine.iceHeight[0] < 8 && guard < 50) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.iceHeight[0], 8);
        expect(vm.engine.iceWarningCountdown, greaterThan(0.0));
        expect(find.textContaining('FROST WARNING! BREAK ICE'), findsOneWidget);

        // Tick down ~4.0s while warning is active.
        await harness.pumpRealTime(tester, const Duration(seconds: 4));
        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.iceWarningCountdown, greaterThan(1.0));

        // Match inside col 0 before warning expires.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.iceHeight[0], 6);
        expect(vm.engine.iceWarningCountdown, -1.0);
        expect(find.textContaining('FROST WARNING!'), findsNothing);
        expect(find.textContaining('FROST: 6 / 8'), findsOneWidget);
      },
    );

    testWidgets(
      'T2-FA5-05: Ice-Defense warning freezes while paused in MenuModal, expires after 6.5s resumed to FROZEN OVER!, and does not spam iceCrack SFX',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.iceDefense);
        vm.engine.iceHeight[0] = 7;
        vm.engine.iceProgress[0] = 0.98;
        harness.audioChannel.clearLogs();

        var guard = 0;
        while (vm.engine.iceHeight[0] < 8 && guard < 50) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        expect(vm.engine.iceHeight[0], 8);

        // Pump 0.5s across the >5.8s window and verify iceCrack did not spam per-frame.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 500));
        final iceCrackCountAfterWarning = harness.audioChannel.playSoundCalls
            .where((c) => c.type == 'iceCrack')
            .length;
        expect(iceCrackCountAfterWarning, lessThanOrEqualTo(2));

        // Pause via MenuModal for 3.0s -> warning countdown must remain paused.
        await harness.openMenu(tester);
        expect(vm.isPaused, isTrue);
        final countdownAtPause = vm.engine.iceWarningCountdown;
        await harness.pumpRealTime(tester, const Duration(seconds: 3));
        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.iceWarningCountdown, countdownAtPause);

        // Resume and tick 6.5s -> FROZEN OVER! GameOverModal appears.
        await harness.closeMenu(tester);
        expect(vm.isPaused, isFalse);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 6500));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.iceFrozen);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('FROZEN OVER!'), findsOneWidget);

        final totalIceCracks = harness.audioChannel.playSoundCalls
            .where((c) => c.type == 'iceCrack')
            .length;
        expect(totalIceCracks, lessThanOrEqualTo(2));
      },
    );
  });

  group('Tier 2 — FA-6: Royal Hand (Card-Match) Mode Edge Cases', () {
    test(
      'T2-FA6-01 (BUG-13): evaluateCrystalHand covers all 8 PokerRanks and pickFairCursedRank only selects reachable 5-card ranks',
      () {
        expect(PokerRank.values.length, 8);

        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
          ]),
          PokerRank.fiveOfAKind,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.topaz,
          ]),
          PokerRank.fourOfAKind,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.topaz,
            GemColor.topaz,
          ]),
          PokerRank.fullHouse,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
            GemColor.emerald,
            GemColor.sapphire,
          ]),
          PokerRank.flush,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
          ]),
          PokerRank.threeOfAKind,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.topaz,
            GemColor.topaz,
            GemColor.citrine,
          ]),
          PokerRank.twoPair,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
            GemColor.emerald,
          ]),
          PokerRank.onePair,
        );
        expect(
          evaluateCrystalHand(const [
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
            GemColor.emerald,
          ]),
          PokerRank.highCard,
        );

        // Compute the exact set of ranks producible by any 5-card hand.
        final reachableFiveCardRanks = <PokerRank>{};
        final colors = GemColor.values;
        for (var a = 0; a < 5; a++) {
          for (var b = a; b < 5; b++) {
            for (var c = b; c < 5; c++) {
              for (var d = c; d < 5; d++) {
                for (var e = d; e < 5; e++) {
                  reachableFiveCardRanks.add(
                    evaluateCrystalHand([
                      colors[a],
                      colors[b],
                      colors[c],
                      colors[d],
                      colors[e],
                    ]),
                  );
                }
              }
            }
          }
        }

        for (final skulls in [0, 1, 2]) {
          final rng = math.Random(100 + skulls);
          for (var i = 0; i < 100; i++) {
            final rank = PacingDirectorAlgorithm.pickFairCursedRank(
              skulls: skulls,
              random: rng,
            );
            expect(
              reachableFiveCardRanks,
              contains(rank),
              reason:
                  'pickFairCursedRank(skulls: $skulls) returned unreachable $rank.',
            );
          }
        }
      },
    );

    test(
      'T2-FA6-02: high-skull fairness (skulls == 2) never selects PokerRank.onePair across 50 rolls',
      () {
        final rng = math.Random(42);
        for (var i = 0; i < 50; i++) {
          final picked = PacingDirectorAlgorithm.pickFairCursedRank(
            skulls: 2,
            random: rng,
          );
          expect(picked, isNot(PokerRank.onePair));
        }
      },
    );

    testWidgets(
      'T2-FA6-03 (BUG-13): FateCoinOverlay does NOT replay on Turn 2 CascadeBannerEvent after expiring on Turn 1',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);
        expect(vm.engine.cursedRank, PokerRank.onePair);

        // Turn 1: complete a cursed One Pair hand so FateCoinOverlay appears.
        vm.engine.currentHand
          ..clear()
          ..addAll(_fourCardPrefixForEmerald(PokerRank.onePair));
        _seedSingleTopMatch(harness, GemColor.emerald);

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));

        expect(vm.fateCoinOverlay, isNotNull);
        final banished = vm.fateCoinOverlay!.banished;
        expect(
          find.descendant(
            of: harness.boardFinder,
            matching: find.text(banished ? '✦' : '☠'),
          ),
          findsOneWidget,
        );

        // Wait 1.3s (> 1.1s duration) and settle until FateCoinOverlay disappears.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 1300));
        await harness.settleBoard(tester);
        expect(vm.fateCoinOverlay, isNull);
        expect(
          find.descendant(
            of: harness.boardFinder,
            matching: find.text('✦'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: harness.boardFinder,
            matching: find.text('☠'),
          ),
          findsNothing,
        );

        // Turn 2: trigger a normal 2-step cascade banner ('GOOD!') without evaluating a 5-card hand.
        _seedTwoStepCascade(harness);
        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );

        var sawGoodBanner = false;
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          if (find.text('GOOD!').evaluate().isNotEmpty) {
            sawGoodBanner = true;
            expect(vm.fateCoinOverlay, isNull);
            expect(
              find.descendant(
                of: harness.boardFinder,
                matching: find.text('✦'),
              ),
              findsNothing,
            );
            expect(
              find.descendant(
                of: harness.boardFinder,
                matching: find.text('☠'),
              ),
              findsNothing,
            );
            break;
          }
        }
        expect(sawGoodBanner, isTrue);
      },
    );

    testWidgets(
      'T2-FA6-04: Card-Match PrismaticOrb + Standard Gem swap adds target gem color to currentHand and updates 5-card HUD strip',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);
        expect(vm.engine.currentHand, isEmpty);
        expect(find.text('•'), findsNWidgets(5));

        final rows = List<String>.from(_deadlockBaseRows);
        rows[0] = 'R T C S D A E R';
        harness.seedGrid(
          rows,
          specials: {const GridCoord(0, 2): SpecialType.prismaticOrb},
        );

        // Swap PrismaticOrb at (0,2) with sapphire gem at (0,3).
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(0, 3),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.currentHand, [GemColor.sapphire]);
        expect(find.text('•'), findsNWidgets(4));
      },
    );

    testWidgets(
      'T2-FA6-05: Card-Match 3rd skull triggers CURSE CLAIMED YOU! GameOverModal with Hands count and blocks further pointer swaps',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);

        for (var attempt = 0; attempt < 40 && !vm.engine.isGameOver; attempt++) {
          final target = vm.engine.cursedRank ?? PokerRank.onePair;
          vm.engine.currentHand
            ..clear()
            ..addAll(_fourCardPrefixForEmerald(target));
          _seedSingleTopMatch(harness, GemColor.emerald);

          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          await harness.settleBoard(tester);
        }

        expect(vm.engine.skulls, 3);
        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.cursedSkulls);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('CURSE CLAIMED YOU!'), findsOneWidget);
        expect(find.text('Hands: ${vm.engine.handsCompleted}'), findsOneWidget);

        // Seed a valid move underneath GameOverModal and attempt pointer swap -> must remain blocked.
        final handsBefore = vm.engine.handsCompleted;
        final scoreBefore = vm.engine.score;
        _seedSingleTopMatch(harness, GemColor.ruby);
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 300));
        expect(vm.activeSwaps, isEmpty);
        expect(vm.engine.handsCompleted, handsBefore);
        expect(vm.engine.score, scoreBefore);
      },
    );
  });

  group('Tier 2 — FA-7: Physics, Responsive HUD, Modals, Audio & Persistence',
      () {
    testWidgets(
      'T2-FA7-01 (BUG-4): narrow landscape (650x450) has zero HUD/board overlap and renders _DiscoveryTooltipPill on first special spawn',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        await harness.mountApp(
          tester,
          viewportSize: const Size(650, 450),
        );

        expect(tester.takeException(), isNull);
        final hudRect = tester.getRect(harness.hudFinder);
        final boardRect = harness.boardRect(tester);
        expect(
          hudRect.right,
          lessThanOrEqualTo(boardRect.left),
          reason:
              'CompactTopHud (${hudRect.right}) must not overlap board (${boardRect.left}) at 650x450.',
        );

        // Seed a 4-match to spawn PowerBlaster and trigger DiscoveryTooltipEvent.
        final rows = List<String>.from(_deadlockBaseRows);
        rows[0] = 'R R T R S A D R';
        rows[1] = 'C E R A D R T C';
        harness.seedGrid(rows);

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));

        expect(find.textContaining('Power-Blaster!'), findsOneWidget);
      },
    );

    testWidgets(
      'T2-FA7-02 (BUG-2): GameOverModal in 844x390 landscape with NEW HIGH SCORE! has no RenderFlex overflow and Play Again is hittable',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          viewportSize: const Size(844, 390),
        );

        for (var attempt = 0; attempt < 20 && !vm.engine.isGameOver; attempt++) {
          _seedSingleTopMatch(harness, GemColor.ruby);
          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          await harness.settleBoard(tester);
        }

        expect(vm.engine.isGameOver, isTrue);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'GameOverModal must not overflow in 844x390 landscape.',
        );

        final playAgain = find.text('Play Again');
        expect(playAgain, findsOneWidget);
        await tester.tap(playAgain);
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.gameOverModalFinder, findsNothing);
        expect(vm.engine.isGameOver, isFalse);
      },
    );

    testWidgets(
      'T2-FA7-03 (BUG-3): GameOverModal does NOT show NEW HIGH SCORE! on exact tie (500 == 500) or zero-score game over',
      (WidgetTester tester) async {
        // Part A: Tie score (existing Classic best = 500, new Classic run finishes with exact 500).
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          initialStorage: <String, String>{
            'high_scores_v1': jsonEncode(<String, int>{'classic': 500}),
          },
        );

        var reachedExactTieGameOver = false;
        for (var run = 0; run < 20 && !reachedExactTieGameOver; run++) {
          if (vm.engine.score != 0 || vm.engine.isGameOver) {
            vm.startMode(GameMode.classic);
            await tester.pump(const Duration(milliseconds: 40));
          }
          // Complete 10 single 3-matches of 50 pts each (= 500).
          for (var step = 0; step < 10; step++) {
            final rows = List<String>.from(_deadlockBaseRows);
            rows[0] = 'R R T E S A D R';
            rows[1] = 'C E R A D R T C';
            rows[2] = 'S A D R T C E S';
            if (step < 9) {
              // Keep a guaranteed move at (6,2)<->(7,2) so steps 0..8 never deadlock early.
              rows[7] = 'R R C E S A D R';
            }
            harness.seedGrid(rows);
            await harness.swipeCells(
              tester,
              const GridCoord(0, 2),
              const GridCoord(1, 2),
            );
            await harness.settleBoard(tester);
            if (vm.engine.score != (step + 1) * 50) {
              // Random refill triggered an extra cascade; restart run.
              break;
            }
          }
          if (vm.engine.score == 500 && vm.engine.isGameOver) {
            reachedExactTieGameOver = true;
          }
        }

        expect(reachedExactTieGameOver, isTrue);
        expect(vm.engine.score, 500);
        expect(vm.highScores[GameMode.classic], 500);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsNothing);

        // Part B: Zero-score game over (Blitz expires with 0 points) never shows NEW HIGH SCORE!.
        await tester.tap(find.text('Modes'));
        await tester.pump(const Duration(milliseconds: 40));
        await harness.selectMode(tester, GameMode.blitz);
        var guard = 0;
        while (!vm.engine.isGameOver && guard < 1600) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.score, 0);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsNothing);
      },
    );

    testWidgets(
      'T2-FA7-04 (BUG-6, BUG-7): idle cascade badge resets to x1, camera shake resets cleanly & startMode zeroes shake, and PopScope closes MenuModal on back',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Idle xN cascade badge reset (BUG-6).
        _seedTwoStepCascade(harness);
        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.isBoardFullyIdle, isTrue);
        expect(find.text('x1'), findsOneWidget);

        // 2. Camera shake reset & startMode zeroing (BUG-7).
        final restingTopLeft = tester.getTopLeft(harness.boardFinder);

        final orbRows = List<String>.from(_deadlockBaseRows);
        harness.seedGrid(
          orbRows,
          specials: {
            const GridCoord(3, 3): SpecialType.prismaticOrb,
            const GridCoord(3, 4): SpecialType.prismaticOrb,
          },
        );
        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        // Settle past 0.155s swap + 0.10s hitstop + 0.25s shake (~0.6s), then fully idle.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 550));
        expect(vm.cameraShakeOffset, Offset.zero);
        expect(tester.getTopLeft(harness.boardFinder), restingTopLeft);
        await harness.settleBoard(tester);

        // Subsequent smaller PowerBlaster shake (intensity 3.0) must never exceed 3.0px from stale 5.0 intensity.
        final blasterRows = List<String>.from(_deadlockBaseRows);
        blasterRows[3] = 'D R R T E S A D';
        blasterRows[4] = 'T C E R A D R T';
        harness.seedGrid(
          blasterRows,
          specials: {const GridCoord(3, 1): SpecialType.powerBlaster},
        );
        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(4, 3),
        );
        // Actually trigger PowerBlaster at (3,1) directly via a match at (3,1),(3,2),(3,3):
        // (3,1)=R(Blaster), (3,2)=R, (3,3)=T, (4,3)=R -> swap (3,3)<->(4,3).
        await harness.pumpRealTime(tester, const Duration(milliseconds: 220));
        for (var i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final delta = tester.getTopLeft(harness.boardFinder) - restingTopLeft;
          expect(delta.dx.abs(), lessThanOrEqualTo(3.01));
          expect(delta.dy.abs(), lessThanOrEqualTo(3.01));
        }

        // Calling startMode() mid-shake immediately zeroes cameraShakeOffset.
        vm.startMode(GameMode.classic);
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.cameraShakeOffset, Offset.zero);
        expect(tester.getTopLeft(harness.boardFinder), restingTopLeft);

        // 3. PopScope / Android back closes MenuModal cleanly without exiting app.
        await harness.openMenu(tester);
        expect(harness.menuModalFinder, findsOneWidget);
        expect(vm.isPaused, isTrue);

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.menuModalFinder, findsNothing);
        expect(harness.boardFinder, findsOneWidget);
        expect(vm.isPaused, isFalse);
      },
    );

    testWidgets(
      'T2-FA7-05 (BUG-16): concurrent saveHighScore preserves highest score and MissingPluginException / PlatformException fall back cleanly without unhandled errors',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        await harness.mountApp(tester);

        // Part A: Concurrent saveHighScore (1500 then 800) must never lose 1500.
        await Future.wait([
          harness.repository.saveHighScore(GameMode.classic, 1500),
          harness.repository.saveHighScore(GameMode.classic, 800),
        ]);
        final loaded = await harness.repository.loadHighScores();
        expect(loaded[GameMode.classic], 1500);

        // Part B: Inject MissingPluginException on both Storage and Audio channels.
        harness.storageChannel.throwMissingPlugin = true;
        harness.audioChannel.throwMissingPlugin = true;

        await harness.openMenu(tester);
        await tester.tap(harness.switchTileFinder('Crystal Sound Effects'));
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tap(harness.switchTileFinder('Ambient Soundscape'));
        await tester.pump(const Duration(milliseconds: 40));
        await harness.closeMenu(tester);

        final move = harness.findAnyValidMove();
        expect(move, isNotNull);
        await harness.swipeCells(tester, move!.a, move.b);
        await harness.settleBoard(tester);
        expect(tester.takeException(), isNull);

        // Part C: Inject PlatformException on both channels; memory fallback preserves state.
        harness.storageChannel.throwMissingPlugin = false;
        harness.audioChannel.throwMissingPlugin = false;
        harness.storageChannel.throwPlatformException = true;
        harness.audioChannel.throwPlatformException = true;

        await harness.openMenu(tester);
        await tester.tap(harness.switchTileFinder('Crystal Sound Effects'));
        await tester.pump(const Duration(milliseconds: 40));
        await harness.closeMenu(tester);

        await harness.repository.saveHighScore(GameMode.zen, 2400);
        final fallbackScores = await harness.repository.loadHighScores();
        expect(fallbackScores[GameMode.zen], 2400);

        final fallbackSettings = await harness.repository.loadSettings();
        expect(fallbackSettings.sfxEnabled, isTrue);
        expect(fallbackSettings.ambientEnabled, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
