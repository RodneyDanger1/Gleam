import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/match_detector.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';
import 'package:prism_cascade/ui/core/tactile_ui.dart';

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
  bool keepRow7Move = false,
  Map<GridCoord, int>? bonusSeconds,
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
  if (keepRow7Move) {
    // Guarantees (6, 2) <-> (7, 2) remains a valid fallback move.
    rows[7] = 'R R C E S A D R';
  }

  harness.seedGrid(rows, bonusSeconds: bonusSeconds);
}

void main() {
  group('Tier 3 — Cross-Feature Pairwise Combinations (T3-01..T3-15)', () {
    testWidgets(
      'T3-01: Classic × Adaptive Spawner × Stage Transition fills stage via cascade and drops playable Stage 2 board',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Step 0: swap (2,3)<->(3,3) clears (3,1)(3,2)(3,3) Topaz (50 pts).
        // Step 1 (2x): (2,1) Ruby SuperNova drops to (3,1) to match (4,1)(5,1) Ruby,
        // detonating SuperNova at (3,1) across rows 2..4 & cols 0..2 (>= 2670 pts >= 2500).
        harness.seedGrid(
          const [
            'R S T C E S A D',
            'C C E S A D R T',
            'S R A T R T C E',
            'D T T D C E S A',
            'T R C E S A D R',
            'E R S A D R T C',
            'A A D R T C E S',
            'R R T C E S A D',
          ],
          specials: <GridCoord, SpecialType>{
            const GridCoord(2, 1): SpecialType.superNova,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        await harness.swipeCells(
          tester,
          const GridCoord(2, 3),
          const GridCoord(3, 3),
        );

        var sawStageClearBanner = false;
        var waited = Duration.zero;
        while (!sawStageClearBanner && waited < const Duration(seconds: 4)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
          if (find.text('STAGE 1 CLEAR!').evaluate().isNotEmpty) {
            sawStageClearBanner = true;
          }
        }
        expect(sawStageClearBanner, isTrue);

        await harness.settleBoard(tester, maxWait: const Duration(seconds: 5));

        expect(vm.engine.stage, greaterThanOrEqualTo(2));
        expect(vm.engine.stageJustCompleted, isFalse);
        expect(vm.engine.stageProgress, lessThan(vm.engine.stageTarget));
        expect(find.text('STG ${vm.engine.stage}'), findsOneWidget);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(vm.engine.grid[r][c], isNotNull);
            expect(vm.engine.grid[r][c]!.isGem, isTrue);
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-02: Blitz × PrismaticOrb + PowerBlaster × +5s Reserve Time Gem collects +5s and scales score by speedMultiplier',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Two quick matches in rows 0..1 to climb speedMultiplier 1 -> 2,
        // plus PrismaticOrb(5,3) + Sapphire PowerBlaster(5,4) and a Sapphire +5s gem at (7,0).
        harness.seedGrid(
          const [
            'R R T E S A C C',
            'C E R A D C T E',
            'S A D R T E S A',
            'D R T C E S A D',
            'T C E S A D R T',
            'E S A D S A C E',
            'A D R T C E S A',
            'S T C E S A D R',
          ],
          specials: <GridCoord, SpecialType>{
            const GridCoord(5, 3): SpecialType.prismaticOrb,
            const GridCoord(5, 4): SpecialType.powerBlaster,
          },
          bonusSeconds: <GridCoord, int>{
            const GridCoord(7, 0): 5,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        // Match 1 establishes speed window (x1).
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);

        // Match 2 within <1s climbs speedMultiplier 1 -> 2.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 5),
          const GridCoord(1, 5),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, greaterThanOrEqualTo(2));

        final multBeforeCombo = vm.engine.speedMultiplier;
        final scoreBeforeCombo = vm.engine.score;

        // Swap PrismaticOrb(5,3) + Sapphire PowerBlaster(5,4) within speed window -> mult climbs +1.
        await harness.swipeCells(
          tester,
          const GridCoord(5, 3),
          const GridCoord(5, 4),
        );
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 280),
          step: const Duration(milliseconds: 16),
        );

        final activeMult = vm.engine.speedMultiplier;
        expect(activeMult, greaterThanOrEqualTo(multBeforeCombo + 1));
        harness.expectBannerVisible('PRISMATIC STORM!');
        expect(vm.engine.reserveBonusSeconds, greaterThanOrEqualTo(5));

        var sawTimeBanner = false;
        var timeWait = Duration.zero;
        while (!vm.isBoardFullyIdle && timeWait < const Duration(seconds: 4)) {
          if (find.text('+5s TIME!').evaluate().isNotEmpty) {
            sawTimeBanner = true;
          }
          await tester.pump(const Duration(milliseconds: 40));
          timeWait += const Duration(milliseconds: 40);
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(sawTimeBanner, isTrue);
        expect(vm.engine.reserveBonusSeconds, greaterThanOrEqualTo(5));
        expect(find.textContaining('(+${vm.engine.reserveBonusSeconds}s)'), findsOneWidget);
        // Wave 0 alone awards 250 * activeMult, plus converted PowerBlaster waves at 20 * activeMult per tile.
        expect(
          vm.engine.score - scoreBeforeCombo,
          greaterThanOrEqualTo((250 + 60) * activeMult),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-03: Blitz × Concurrent Input × Invalid Swap Penalty reverts {0,1} and locks input without corrupting {5,6} cascade',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Cols {5,6,7} have a 2-step cascade via (2,7)<->(3,7):
        // (3,5)(3,6)(3,7) Topaz clear -> (2,5) Ruby drops onto (3,5) matching (4,5)(5,5) Ruby.
        // Cols {0,1} have non-matching pair (4,0)<->(4,1).
        harness.seedGrid(const [
          'R T C E S A D R',
          'C E S A D R T C',
          'S A D R T R E T',
          'D R T C E T T D',
          'T C E S A R D A',
          'E S A D R R C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final id40 = vm.engine.grid[4][0]!.id;
        final id41 = vm.engine.grid[4][1]!.id;

        // Start valid cascade swap in cols {6,7}.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 7),
          const GridCoord(3, 7),
        );
        // Advance past swap (0.155s) so {5,6,7} is flashing/falling.
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 180),
          step: const Duration(milliseconds: 16),
        );
        expect(vm.isBoardFullyIdle, isFalse);

        // Trigger concurrent invalid swap in disjoint cols {0,1}.
        harness.audioChannel.clearLogs();
        await harness.swipeCells(
          tester,
          const GridCoord(4, 0),
          const GridCoord(4, 1),
          steps: 2,
        );

        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 180),
          step: const Duration(milliseconds: 16),
        );
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('invalidThud'),
        );
        expect(vm.engine.inputPenaltyLockRemaining, greaterThan(0.0));
        expect(vm.engine.speedMultiplier, 1);

        await harness.settleBoard(tester);

        // {0,1} reverted cleanly; {5,6,7} cascade completed (50 + >=100 = >=150 pts); zero null holes.
        expect(vm.engine.grid[4][0]!.id, id40);
        expect(vm.engine.grid[4][1]!.id, id41);
        expect(vm.engine.score, greaterThanOrEqualTo(150));
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(vm.engine.grid[r][c], isNotNull);
            expect(vm.engine.grid[r][c]!.isGem, isTrue);
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-04: Excavation × SuperNova × 2-HP Stone + Relic deals 1 HP stone damage and awards relic +5s and 500*level pts',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Swap (3,3) Ruby SuperNova <-> (3,4) to match (1,4)(2,4)(3,4) Ruby.
        // SuperNova at (3,4) blasts rows 2..4 & cols 3..5:
        // - Stone(hp:2) at (4,3) is in the 3x3 intersection and NOT adjacent to (1..3,4) -> hp drops 2 -> 1.
        // - Relic(hp:1) at (4,5) is in the blast zone and NOT adjacent to (1..3,4) -> destroyed (+5s, +500*level).
        harness.seedGrid(
          const [
            'R T C E S A D R',
            'C E S A R R T C',
            'S A D R R C E S',
            'D R T R A S A D',
            'T C E S C A R T',
            'E S A D R T C E',
            'A D R T C E S A',
            'R T C E S A D R',
          ],
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.superNova,
          },
          stones: <GridCoord, int>{
            const GridCoord(4, 3): 2,
            const GridCoord(5, 3): 2,
            const GridCoord(6, 3): 2,
            const GridCoord(7, 3): 2,
          },
          relics: <GridCoord>{
            const GridCoord(4, 5),
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final stoneId = vm.engine.grid[4][3]!.id;
        final level = vm.engine.excavationLevel;
        final scoreBefore = vm.engine.score;
        final timeBefore = vm.engine.remainingSeconds;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        // Pump past swap (0.155s) so Wave 0 + Wave 1 (SuperNova) execute before refill drops.
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 180),
          step: const Duration(milliseconds: 16),
        );

        final stoneAfter = vm.engine.grid[4][3];
        expect(stoneAfter, isNotNull);
        expect(stoneAfter!.id, stoneId);
        expect(stoneAfter.kind, CellKind.stone);
        expect(stoneAfter.hp, 1);

        // Relic at (4,5) cleared; +5s added; score includes 500*level + 3-match + SuperNova blast.
        expect(vm.engine.grid[4][5], isNull);
        expect(vm.engine.remainingSeconds, greaterThan(timeBefore + 4.0));
        expect(
          vm.engine.score - scoreBefore,
          greaterThanOrEqualTo(500 * level + 50),
        );

        await harness.settleBoard(tester);
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          containsAll(<String>['digEarth', 'superNova']),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-05: Excavation × Depth Scroll × Input Queue clears buffered move on depth scroll and stabilizes deeper board',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Single obstacle in rows 0..6 is dirt at (3,3). Stone in row 7 at (7,0) scrolls up to (4,0).
        // Move 1: (2,2)<->(3,2) matches (3,0)(3,1)(3,2) Ruby adjacent to (3,3) dirt.
        // Move 2 (buffered during Move 1): (0,5)<->(1,5) matches (0,5)(0,6)(0,7) Amethyst.
        // (After depth scroll, (0,5) & (1,5) receive old (3,5) & (4,5) gems — never obstacles.)
        harness.seedGrid(
          const [
            'R T C E S C A A',
            'C E S A D A T C',
            'S A R R T C E S',
            'R R T E S A D T',
            'T C E S A D S T',
            'E S A D R S C E',
            'A D R T C E S A',
            'D T C E S A D R',
          ],
          dirt: <GridCoord>{
            const GridCoord(3, 3),
          },
          stones: <GridCoord, int>{
            const GridCoord(7, 0): 2,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final stoneId = vm.engine.grid[7][0]!.id;
        final timeBefore = vm.engine.remainingSeconds;
        harness.audioChannel.clearLogs();

        // Start Move 1.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );
        // Pump 80ms while Move 1 is in flight (board busy).
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 80),
          step: const Duration(milliseconds: 16),
        );
        expect(vm.isBoardFullyIdle, isFalse);

        // Buffer Move 2 while Excavation board is busy.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 5),
          const GridCoord(1, 5),
          steps: 2,
        );

        var sawDepthBanner = false;
        var waited = Duration.zero;
        while (!vm.isBoardFullyIdle && waited < const Duration(seconds: 5)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
          if (find.text('DEPTH 100m! +30s').evaluate().isNotEmpty) {
            sawDepthBanner = true;
          }
        }
        await tester.pump(const Duration(milliseconds: 40));
        if (find.text('DEPTH 100m! +30s').evaluate().isNotEmpty) {
          sawDepthBanner = true;
        }

        expect(sawDepthBanner, isTrue);
        expect(vm.engine.depthMeters, 100);
        expect(vm.engine.excavationLevel, 2);
        expect(vm.engine.remainingSeconds, greaterThan(timeBefore + 25.0));
        // Row 7 stone scrolled up 3 rows to row 4.
        expect(vm.engine.grid[4][0]?.id, stoneId);

        // Buffered Move 2 must have been discarded by depth scroll (only 1 swapWhoosh total!).
        final swapCount = harness.audioChannel.playSoundCalls
            .where((c) => c.type == 'swapWhoosh')
            .length;
        expect(swapCount, 1);

        // New deeper board is full, match-free, and playable.
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(vm.engine.grid[r][c], isNotNull);
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-06: Ice-Defense × CrossNova × Critical Countdown clears multiple iced columns and cancels <2s warning',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.iceDefense);

        // Valid swap (2,2)<->(2,3) puts Ruby CrossNova at (2,2) to match (1,2)(2,2)(3,2),
        // firing horizontal beam across all 8 columns of row 2!
        harness.seedGrid(
          const [
            'R T C E S A D R',
            'C E R A D R T C',
            'S A D R T C E S',
            'D R R C E S A D',
            'T C E S A D R T',
            'E S A D R T C E',
            'A D R T C E S A',
            'R T C E S A D R',
          ],
          specials: <GridCoord, SpecialType>{
            const GridCoord(2, 3): SpecialType.crossNova,
          },
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        vm.engine.iceHeight[0] = 8;
        vm.engine.iceHeight[4] = 4;
        vm.engine.iceHeight[7] = 6;

        // Tick 4.5s so iceWarningCountdown drops from 6.0s into < 2.0s.
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 4500),
        );

        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.iceWarningCountdown, greaterThan(0.0));
        expect(vm.engine.iceWarningCountdown, lessThan(2.0));
        expect(find.textContaining('FROST WARNING! BREAK ICE'), findsOneWidget);

        final h0Before = vm.engine.iceHeight[0];
        final h4Before = vm.engine.iceHeight[4];
        final h7Before = vm.engine.iceHeight[7];

        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(2, 3),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.iceHeight[0], lessThanOrEqualTo(h0Before - 2));
        expect(vm.engine.iceHeight[4], lessThanOrEqualTo(h4Before - 2));
        expect(vm.engine.iceHeight[7], lessThanOrEqualTo(h7Before - 2));
        expect(vm.engine.iceWarningCountdown, -1.0);
        expect(vm.engine.isGameOver, isFalse);
        expect(find.textContaining('FROST WARNING!'), findsNothing);
        expect(find.textContaining('FROST:'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-07: Royal Hand × MoveAdvisorAlgorithm (hint_button) × Cursed Rank prioritizes extending hand and resolves curse cleanly',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);
        vm.engine.cursedRank = PokerRank.threeOfAKind;
        vm.engine.currentHand
          ..clear()
          ..addAll(const [
            GemColor.ruby,
            GemColor.topaz,
            GemColor.emerald,
            GemColor.emerald,
          ]);

        // Two basic 3-matches:
        // - Sapphire at top row: (0,2)<->(1,2) (does not extend hand)
        // - Emerald at row 4: (4,2)<->(5,2) (extends 2 Emeralds in hand to Three of a Kind!)
        harness.seedGrid(const [
          'S S T E C A D R',
          'C E S A D R T C',
          'S A D R T C E S',
          'D R T C E S A D',
          'E E C S A D R T',
          'S C E A D R T C',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        harness.audioChannel.clearLogs();
        await tester.tap(harness.hintButtonFinder);
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.hintMove, isNotNull);
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('selectTick'),
        );

        final hinted = vm.hintMove!;
        // Must pick the Emerald move around row 4..5 rather than the Sapphire move at row 0..1.
        expect(hinted.a.row, greaterThanOrEqualTo(4));
        expect(hinted.b.row, greaterThanOrEqualTo(4));

        await harness.swipeCells(tester, hinted.a, hinted.b);
        await harness.settleBoard(tester);

        expect(vm.hintMove, isNull);
        expect(vm.engine.handsCompleted, greaterThanOrEqualTo(1));
        expect(vm.engine.lastHandEvaluation, isNotNull);
        expect(vm.engine.lastHandEvaluation!.rank, PokerRank.threeOfAKind);
        expect(vm.engine.lastHandEvaluation!.wasCursed, isTrue);
        expect(
          vm.engine.lastHandEvaluation!.curseDismissed ||
              vm.engine.lastHandEvaluation!.skullAdded,
          isTrue,
        );
        expect(vm.engine.isGameOver, isFalse);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-08: Royal Hand × FateCoinOverlay × MenuModal Pause freezes coin across 2s pause, settles after Resume, and does not replay on Turn 2 cascade',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);
        expect(vm.engine.cursedRank, PokerRank.onePair);
        vm.engine.currentHand
          ..clear()
          ..addAll(const [
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
            GemColor.emerald,
          ]);

        // Turn 1: (0,2)<->(1,2) Emerald completes One Pair (cursedRank!).
        // Turn 2: (4,6)<->(5,6) Topaz clears (5,4..6) and drops (4,4) Ruby to match (5,4)(6,4)(7,4) Ruby cascade!
        harness.seedGrid(const [
          'E E T C S A D R',
          'C A E D R T C S',
          'S A D R T C E S',
          'D R T C E S A D',
          'T C E S R D T A',
          'E S A D T T C E',
          'A D R T R E S A',
          'R T C E R A D R',
        ]);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        Finder boardCoinFinder() => find.descendant(
              of: harness.boardFinder,
              matching: find.byWidgetPredicate(
                (w) => w is Text && (w.data == '✦' || w.data == '☠'),
              ),
            );

        // Trigger Turn 1 cursed evaluation.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 240),
          step: const Duration(milliseconds: 16),
        );

        expect(boardCoinFinder(), findsOneWidget);

        // Immediately open MenuModal (pause) and wait 2.0s.
        await harness.openMenu(tester);
        expect(vm.isPaused, isTrue);
        await harness.pumpRealTime(tester, const Duration(seconds: 2));
        expect(vm.isPaused, isTrue);
        expect(boardCoinFinder(), findsOneWidget);

        // Resume and let coin overlay & board settle cleanly.
        await tester.tap(find.text('Resume'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(vm.isPaused, isFalse);

        await harness.settleBoard(tester);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 1300));
        expect(boardCoinFinder(), findsNothing);

        // Ensure Turn 2 does not complete a 5-card hand, then trigger a 2-step cascade.
        expect(vm.engine.currentHand.length, lessThan(4));
        await harness.swipeCells(
          tester,
          const GridCoord(4, 6),
          const GridCoord(5, 6),
        );

        var sawGoodBanner = false;
        var waited = Duration.zero;
        while (!vm.isBoardFullyIdle && waited < const Duration(seconds: 4)) {
          if (find.text('GOOD!').evaluate().isNotEmpty) {
            sawGoodBanner = true;
            // FateCoinOverlay MUST NOT replay on Turn 2's CascadeBannerEvent!
            expect(boardCoinFinder(), findsNothing);
          }
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(sawGoodBanner, isTrue);
        expect(boardCoinFinder(), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-09: Discovery Tooltip × Wide Landscape (844x390) × Sequential Special Spawns renders tooltip in landscape and updates to Cross-Nova!',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          viewportSize: const Size(844, 390),
        );

        // Disjoint special spawns:
        // 1) 4-match Ruby at (0,0..3) via (0,2)<->(1,2) -> spawns PowerBlaster.
        // 2) L-match Sapphire at (3,6)(4,6)(5,6)+(5,4)(5,5) via (5,6)<->(6,6) -> spawns CrossNova.
        harness.seedGrid(const [
          'R R T R C A D S',
          'C E R A D T C E',
          'S A D E T C E S',
          'D R T C E A S A',
          'T C E S A D S T',
          'E S A D S S C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        // Spawn 1: PowerBlaster.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);

        final powerTooltip = find.textContaining('Power-Blaster!');
        expect(powerTooltip, findsOneWidget);
        final powerRect = tester.getRect(powerTooltip);
        expect(powerRect.left, greaterThanOrEqualTo(0.0));
        expect(powerRect.right, lessThanOrEqualTo(844.0));
        expect(powerRect.bottom, lessThanOrEqualTo(390.0));
        expect(tester.takeException(), isNull);

        // Spawn 2 (within <2s): CrossNova replaces tooltip text.
        await harness.swipeCells(
          tester,
          const GridCoord(5, 6),
          const GridCoord(6, 6),
        );
        await harness.settleBoard(tester);

        expect(find.textContaining('Cross-Nova!'), findsOneWidget);
        expect(find.textContaining('Power-Blaster!'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-10: App Lifecycle Pause × Active Drag × Timed Blitz freezes clock, clears halfway drag, and resumes without opening menu',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);
        harness.seedGrid(const [
          'R T C E S A D R',
          'C E S A D R T C',
          'S A R A R T E S',
          'D R T R E S A D',
          'T C E S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);

        final id22 = vm.engine.grid[2][2]!.id;
        final id23 = vm.engine.grid[2][3]!.id;
        final scoreBefore = vm.engine.score;
        final cellSize = harness.boardRect(tester).width / 8.0;

        // Drag halfway (0.20 * cellSize < 0.25 commit threshold, > 0.15 tap-suppress threshold).
        final start = harness.cellCenter(tester, 2, 2);
        final dragGesture = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 16));
        await dragGesture.moveTo(start + Offset(cellSize * 0.20, 0));
        await tester.pump(const Duration(milliseconds: 16));

        // Transition app lifecycle to paused.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.isPaused, isTrue);
        expect(harness.menuModalFinder, findsNothing);

        final remainingAtPause = vm.engine.remainingSeconds;
        await harness.pumpRealTime(tester, const Duration(seconds: 2));
        expect(vm.engine.remainingSeconds, remainingAtPause);

        // Resume app lifecycle and release the old pointer.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump(const Duration(milliseconds: 40));
        await dragGesture.up();
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));

        expect(vm.isPaused, isFalse);
        expect(harness.menuModalFinder, findsNothing);
        expect(vm.engine.score, scoreBefore);
        expect(vm.engine.grid[2][2]!.id, id22);
        expect(vm.engine.grid[2][3]!.id, id23);
        expect(vm.selectedCell, isNull);

        // Timer runs again after resume.
        await harness.pumpRealTime(tester, const Duration(seconds: 1));
        expect(vm.engine.remainingSeconds, lessThan(remainingAtPause - 0.8));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-11: MenuModal × SFX/Ambient Toggles × Zen Mode updates switches live, syncs zenMode: true, and updates Zen HUD pill on Resume',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        expect(find.text('AMBIENT OFF'), findsOneWidget);

        await harness.openMenu(tester);
        expect(vm.isPaused, isTrue);
        expect(harness.readSwitchTileValue(tester, 'Crystal Sound Effects'), isTrue);
        expect(harness.readSwitchTileValue(tester, 'Ambient Soundscape'), isFalse);

        harness.audioChannel.clearLogs();

        await tester.tap(harness.switchTileFinder('Crystal Sound Effects'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          tester
              .widget<GleamTactileSwitch>(
                harness.switchInsideTileFinder('Crystal Sound Effects'),
              )
              .value,
          isFalse,
        );

        await tester.tap(harness.switchTileFinder('Ambient Soundscape'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          tester
              .widget<GleamTactileSwitch>(
                harness.switchInsideTileFinder('Ambient Soundscape'),
              )
              .value,
          isTrue,
        );

        expect(harness.audioChannel.setConfigCalls, isNotEmpty);
        final lastCfg = harness.audioChannel.setConfigCalls.last;
        expect(lastCfg.sfxEnabled, isFalse);
        expect(lastCfg.ambientEnabled, isTrue);
        expect(lastCfg.zenMode, isTrue);

        await tester.tap(find.text('Resume'));
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.menuModalFinder, findsNothing);
        expect(vm.isPaused, isFalse);
        expect(find.text('AMBIENT ON'), findsOneWidget);
        expect(find.text('AMBIENT OFF'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-12: Game Over × High Score Tie × Play Again Reset shows NEW HIGH SCORE! on Run 1 but hides it on Run 2 exact tie',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Run 1: achieve a Classic high score and deadlock.
        for (var attempt = 0; attempt < 15 && !vm.engine.isGameOver; attempt++) {
          _seedSingleTopMatch(harness, GemColor.ruby);
          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          await harness.settleBoard(tester);
        }
        expect(vm.engine.isGameOver, isTrue);
        final targetScore = vm.engine.score;
        expect(targetScore, greaterThan(0));
        expect(targetScore % 50, 0);

        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsOneWidget);
        expect(find.text('Best: $targetScore'), findsOneWidget);

        // Tap Play Again to start Run 2.
        await tester.tap(find.text('Play Again'));
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.gameOverModalFinder, findsNothing);
        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.score, 0);

        // Run 2: finish with the exact same score (`targetScore`) and hit deadlock.
        final stepsNeeded = targetScore ~/ 50;
        var reachedExactTie = false;
        for (var run = 0; run < 15 && !reachedExactTie; run++) {
          if (vm.engine.score != 0 || vm.engine.isGameOver) {
            await harness.restartFromMenu(tester);
            await tester.pump(const Duration(milliseconds: 40));
          }
          for (var step = 0; step < stepsNeeded; step++) {
            _seedSingleTopMatch(
              harness,
              GemColor.ruby,
              keepRow7Move: step < stepsNeeded - 1,
            );
            await harness.swipeCells(
              tester,
              const GridCoord(0, 2),
              const GridCoord(1, 2),
            );
            await harness.settleBoard(tester);
            if (vm.engine.score != (step + 1) * 50) {
              break;
            }
          }
          if (vm.engine.score == targetScore && vm.engine.isGameOver) {
            reachedExactTie = true;
          }
        }

        expect(reachedExactTie, isTrue);
        expect(vm.engine.score, targetScore);
        expect(vm.highScores[GameMode.classic], targetScore);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsNothing);
        expect(find.text('Best: $targetScore'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-13: Cascade Banner × Narrow Portrait (320x568) × PRISM CATACLYSM! renders without overflow and resets HUD to x1 when idle',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          viewportSize: const Size(320, 568),
        );

        harness.seedGrid(
          _deadlockBaseRows,
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.prismaticOrb,
            const GridCoord(3, 4): SpecialType.prismaticOrb,
          },
        );

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 260),
          step: const Duration(milliseconds: 16),
        );

        harness.expectBannerVisible('PRISM CATACLYSM!');
        expect(tester.takeException(), isNull);

        final bannerRect =
            tester.getRect(harness.bannerTextFinder('PRISM CATACLYSM!').first);
        expect(bannerRect.left, greaterThanOrEqualTo(0.0));
        expect(bannerRect.right, lessThanOrEqualTo(320.0));

        await harness.settleBoard(tester);
        expect(vm.isBoardFullyIdle, isTrue);
        expect(find.text('x1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-14: Onboarding Phantom Hand × hint_button × Mode Switch refreshes move for Blitz, clears on valid swap, and persists true',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          markOnboardingSeen: false,
        );

        expect(vm.settings.hasSeenOnboardingHand, isFalse);
        expect(vm.onboardingMove, isNotNull);

        // Switch to Blitz while onboarding is still active.
        await harness.selectMode(tester, GameMode.blitz);
        expect(vm.engine.mode, GameMode.blitz);
        expect(vm.settings.hasSeenOnboardingHand, isFalse);
        expect(vm.onboardingMove, isNotNull);
        expect(
          vm.engine.canSwap(vm.onboardingMove!.a, vm.onboardingMove!.b),
          isTrue,
        );

        // Tap hint_button -> shows hint without dismissing onboarding.
        harness.audioChannel.clearLogs();
        await tester.tap(harness.hintButtonFinder);
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.hintMove, isNotNull);
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('selectTick'),
        );
        expect(vm.settings.hasSeenOnboardingHand, isFalse);

        // Perform valid swap -> dismisses onboarding & persists hasSeenOnboardingHand: true.
        final move = vm.onboardingMove!;
        await harness.swipeCells(tester, move.a, move.b);
        await harness.settleBoard(tester);

        expect(vm.onboardingMove, isNull);
        expect(vm.hintMove, isNull);
        expect(vm.settings.hasSeenOnboardingHand, isTrue);

        final rawSettings = harness.storageChannel.store['player_settings_v1'];
        expect(rawSettings, isNotNull);
        final decoded = jsonDecode(rawSettings!) as Map<String, dynamic>;
        expect(decoded['hasSeenOnboardingHand'], isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3-15: Storage Persistence × All 6 Mode High Scores × MenuModal Best Labels displays persisted Best:<N> for every mode',
      (WidgetTester tester) async {
        const expectedScores = <GameMode, int>{
          GameMode.classic: 1234,
          GameMode.blitz: 2345,
          GameMode.zen: 3456,
          GameMode.excavation: 4567,
          GameMode.iceDefense: 5678,
          GameMode.cardMatch: 6789,
        };

        // Pre-populate storage concurrently via GameRepository (including lower competing write).
        final seedChannel = MockStorageChannel()..install();
        final seedRepo = GameRepository(storage: StorageService());
        await Future.wait(<Future<void>>[
          for (final entry in expectedScores.entries)
            seedRepo.saveHighScore(entry.key, entry.value),
          seedRepo.saveHighScore(GameMode.classic, 500),
        ]);
        final savedJson = seedChannel.store['high_scores_v1'];
        expect(savedJson, isNotNull);
        seedChannel.dispose();

        // Mount fresh PrismCascadeApp backed by the persisted high scores.
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          initialStorage: <String, String>{
            'high_scores_v1': savedJson!,
          },
        );

        await harness.openMenu(tester);
        expect(harness.menuModalFinder, findsOneWidget);

        for (final mode in GameMode.values) {
          final modeFinder = harness.modeCardFinder(mode);
          await tester.ensureVisible(modeFinder);
          await tester.pump(const Duration(milliseconds: 40));

          expect(vm.highScores[mode], expectedScores[mode]);
          expect(modeFinder, findsOneWidget);
          expect(
            find.text('Best: ${expectedScores[mode]}'),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}
