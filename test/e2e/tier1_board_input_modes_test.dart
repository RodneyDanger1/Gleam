import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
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

/// Same non-matching base board, plus one isolated valid swap at (6,6)<->(7,6)
/// (using Topaz/Citrine) so unrelated swaps in rows 0..5 never trigger deadlock
/// game-over during multi-step assertions.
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
  group('Tier 1 — FA-1: Board Lifecycle, Matching, Specials & Adaptive Refill',
      () {
    testWidgets(
      'T1-FA1-01: Launch Classic initializes 8x8 board with 64 gems, 0 matches, >=1 legal move',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        expect(vm.engine.mode, GameMode.classic);
        expect(harness.boardFinder, findsOneWidget);
        expect(vm.engine.grid.length, 8);

        var gemCount = 0;
        for (var r = 0; r < 8; r++) {
          expect(vm.engine.grid[r].length, 8);
          for (var c = 0; c < 8; c++) {
            final tile = vm.engine.grid[r][c];
            expect(tile, isNotNull);
            expect(tile!.isGem, isTrue);
            expect(tile.kind, CellKind.gem);
            gemCount++;
          }
        }
        expect(gemCount, 64);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
      },
    );

    testWidgets(
      'T1-FA1-02: Perform 3-match swap via real pointer swipe -> clears cells, scores >= 50*stage, gravity refills to 64',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        // Vertical 3-match in col 2 at (1,2),(2,2),(3,2) via swipe (2,1)->(2,2).
        tokens[1][2] = 'R';
        tokens[2][1] = 'R';
        tokens[2][2] = 'A';
        tokens[3][2] = 'R';
        tokens[4][2] = 'T';

        harness.seedGrid(_tokensToRows(tokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final topIdAboveMatch = vm.engine.grid[0][2]!.id;
        final clearedIds = <int>{
          vm.engine.grid[1][2]!.id,
          vm.engine.grid[2][1]!.id, // Swaps into (2,2) and clears
          vm.engine.grid[3][2]!.id,
        };
        final scoreBefore = vm.engine.score;
        final stage = vm.engine.stage;

        harness.audioChannel.clearLogs();
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 2),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(50 * stage));
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'matchChime'),
          isTrue,
        );

        // Gravity drops (0,2) down 3 rows to (3,2) and refills board to 64 gems.
        expect(vm.engine.grid[3][2]?.id, topIdAboveMatch);
        final remainingIds = <int>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = vm.engine.grid[r][c];
            expect(t, isNotNull);
            expect(t!.isGem, isTrue);
            remainingIds.add(t.id);
          }
        }
        expect(remainingIds.length, 64);
        for (final id in clearedIds) {
          expect(remainingIds.contains(id), isFalse);
        }
      },
    );

    testWidgets(
      'T1-FA1-03: 4-match spawns PowerBlaster; triggering it clears 3x3 zone and plays powerBlaster SFX',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        // Vertical 4-match in col 2 at (1..4, 2) via swipe (2,1)->(2,2).
        tokens[1][2] = 'R';
        tokens[2][1] = 'R';
        tokens[2][2] = 'A';
        tokens[3][2] = 'R';
        tokens[4][2] = 'R';
        // Pre-place Ruby pair on row 5 at (5,3) and (5,4) so PowerBlaster at (4,2)
        // can be swiped down to (5,2) in Swap 2.
        tokens[5][3] = 'R';
        tokens[5][4] = 'R';

        harness.seedGrid(_tokensToRows(tokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        // Swap 1: create PowerBlaster
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 2),
        );
        await harness.settleBoard(tester);

        // PowerBlaster spawned at (2,2) and dropped to (4,2).
        final blaster = vm.engine.grid[4][2];
        expect(blaster, isNotNull);
        expect(blaster!.special, SpecialType.powerBlaster);
        expect(blaster.color, GemColor.ruby);
        expect(vm.engine.score, greaterThanOrEqualTo(100));

        // Record all 9 tile IDs in the 3x3 blast zone centered at (5,2).
        final zoneIds = <int>{};
        for (var r = 4; r <= 6; r++) {
          for (var c = 1; c <= 3; c++) {
            zoneIds.add(vm.engine.grid[r][c]!.id);
          }
        }
        final scoreBeforeBlast = vm.engine.score;
        harness.audioChannel.clearLogs();

        // Swap 2: trigger PowerBlaster by swiping (4,2) -> (5,2)
        await harness.swipeCells(
          tester,
          const GridCoord(4, 2),
          const GridCoord(5, 2),
        );
        await harness.settleBoard(tester);

        expect(
          vm.engine.score - scoreBeforeBlast,
          greaterThanOrEqualTo(170),
        );
        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'powerBlaster'),
          isTrue,
        );

        final currentIds = <int>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            currentIds.add(vm.engine.grid[r][c]!.id);
          }
        }
        for (final id in zoneIds) {
          expect(currentIds.contains(id), isFalse);
        }
      },
    );

    testWidgets(
      'T1-FA1-04: L/T (CrossNova), 5-straight (PrismaticOrb), and 6-straight (SuperNova) spawn via pointer drags',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1) L/T -> CrossNova (>= 150)
        final ltTokens = _basePlayableNonMatchingTokens();
        ltTokens[0][2] = 'R';
        ltTokens[1][2] = 'R';
        ltTokens[2][1] = 'R';
        ltTokens[2][2] = 'A';
        ltTokens[2][3] = 'R';
        ltTokens[2][4] = 'R';
        harness.seedGrid(_tokensToRows(ltTokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        var scoreBefore = vm.engine.score;
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 2),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(150));
        expect(vm.engine.grid[2][2]?.special, SpecialType.crossNova);
        expect(vm.engine.isGameOver, isFalse);

        // 2) 5-straight -> PrismaticOrb (>= 200)
        final fiveTokens = _basePlayableNonMatchingTokens();
        fiveTokens[2][0] = 'R';
        fiveTokens[2][1] = 'R';
        fiveTokens[2][2] = 'A';
        fiveTokens[2][3] = 'R';
        fiveTokens[2][4] = 'R';
        fiveTokens[3][2] = 'R';
        harness.seedGrid(_tokensToRows(fiveTokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        scoreBefore = vm.engine.score;
        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(2, 2),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(200));
        expect(vm.engine.grid[2][2]?.special, SpecialType.prismaticOrb);
        expect(vm.engine.isGameOver, isFalse);

        // 3) 6-straight via deterministic cascade -> SuperNova (>= 300)
        final sixTokens = _basePlayableNonMatchingTokens();
        // Simultaneous dual match on (4,2)<->(5,2) drops (3,2)=S, (4,3)=S, (4,4)=S
        // onto row 5 alongside (5,0)=S, (5,1)=S, (5,5)=S forming 6-in-a-row.
        sixTokens[4][0] = 'R';
        sixTokens[4][1] = 'R';
        sixTokens[4][2] = 'C';
        sixTokens[4][3] = 'S';
        sixTokens[4][4] = 'S';
        sixTokens[4][5] = 'E';
        sixTokens[4][6] = 'T';
        sixTokens[4][7] = 'A';

        sixTokens[5][0] = 'S';
        sixTokens[5][1] = 'S';
        sixTokens[5][2] = 'R';
        sixTokens[5][3] = 'C';
        sixTokens[5][4] = 'C';
        sixTokens[5][5] = 'S';
        sixTokens[5][6] = 'R';
        sixTokens[5][7] = 'T';
        harness.seedGrid(_tokensToRows(sixTokens));
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        scoreBefore = vm.engine.score;
        await harness.swipeCells(
          tester,
          const GridCoord(4, 2),
          const GridCoord(5, 2),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(300));
        final hasSuperNova = vm.engine.grid
            .expand((row) => row)
            .any((t) => t?.special == SpecialType.superNova);
        expect(hasSuperNova, isTrue);
      },
    );

    testWidgets(
      'T1-FA1-05: Prismatic+Gem zap, Prismatic+Prismatic (64 clear + PRISM CATACLYSM!), and PowerBlaster+PowerBlaster (5x5 + SUPER BLAST!)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1) PrismaticOrb + Standard Sapphire Gem
        final baseTokens = _basePlayableNonMatchingTokens();
        harness.seedGrid(
          _tokensToRows(baseTokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.prismaticOrb,
          },
        );
        final targetColor = vm.engine.grid[3][4]!.color;
        final targetColorIds = <int>{};
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = vm.engine.grid[r][c]!;
            if (!t.isPrismatic && t.color == targetColor) {
              targetColorIds.add(t.id);
            }
          }
        }
        final orbId = vm.engine.grid[3][3]!.id;
        var scoreBefore = vm.engine.score;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        await harness.settleBoard(tester);

        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'prismaticZap'),
          isTrue,
        );
        expect(
          vm.engine.score - scoreBefore,
          greaterThanOrEqualTo(targetColorIds.length * 40),
        );
        final afterZapIds = vm.engine.grid
            .expand((row) => row)
            .map((t) => t!.id)
            .toSet();
        expect(afterZapIds.contains(orbId), isFalse);
        for (final id in targetColorIds) {
          expect(afterZapIds.contains(id), isFalse);
        }
        expect(vm.engine.isGameOver, isFalse);

        // 2) PrismaticOrb + PrismaticOrb -> PRISM CATACLYSM! & 64-tile clear
        harness.seedGrid(
          _tokensToRows(baseTokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.prismaticOrb,
            const GridCoord(3, 4): SpecialType.prismaticOrb,
          },
        );
        final all64Ids = vm.engine.grid
            .expand((row) => row)
            .map((t) => t!.id)
            .toSet();
        scoreBefore = vm.engine.score;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        // Advance past swap (0.155s) + hit-stop (0.06s) so banner is active.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 240));
        harness.expectBannerVisible('PRISM CATACLYSM!');
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'superNova'),
          isTrue,
        );

        await harness.settleBoard(tester);
        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(64 * 45));
        final afterCataclysmIds = vm.engine.grid
            .expand((row) => row)
            .map((t) => t!.id)
            .toSet();
        for (final id in all64Ids) {
          expect(afterCataclysmIds.contains(id), isFalse);
        }
        expect(vm.engine.isGameOver, isFalse);

        // 3) PowerBlaster + PowerBlaster -> SUPER BLAST! & 5x5 clear
        harness.seedGrid(
          _tokensToRows(baseTokens),
          specials: <GridCoord, SpecialType>{
            const GridCoord(3, 3): SpecialType.powerBlaster,
            const GridCoord(3, 4): SpecialType.powerBlaster,
          },
        );
        final blast5x5Ids = <int>{};
        for (var r = 1; r <= 5; r++) {
          for (var c = 2; c <= 6; c++) {
            blast5x5Ids.add(vm.engine.grid[r][c]!.id);
          }
        }
        scoreBefore = vm.engine.score;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 240));
        harness.expectBannerVisible('SUPER BLAST!');
        expect(
          harness.audioChannel.playSoundCalls
              .any((c) => c.type == 'powerBlaster'),
          isTrue,
        );

        await harness.settleBoard(tester);
        expect(vm.engine.score - scoreBefore, greaterThanOrEqualTo(25 * 25));
        final afterSuperBlastIds = vm.engine.grid
            .expand((row) => row)
            .map((t) => t!.id)
            .toSet();
        for (final id in blast5x5Ids) {
          expect(afterSuperBlastIds.contains(id), isFalse);
        }
      },
    );
  });

  group('Tier 1 — FA-2: Pointer Input, Swipe Intent, Hints & Onboarding', () {
    testWidgets(
      'T1-FA2-01: Fresh launch shows onboardingMove; valid pointer drag clears it & persists hasSeenOnboardingHand: true',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester, markOnboardingSeen: false);

        expect(vm.settings.hasSeenOnboardingHand, isFalse);
        expect(vm.onboardingMove, isNotNull);

        final move = vm.onboardingMove!;
        await harness.swipeCells(tester, move.a, move.b);
        await harness.settleBoard(tester);

        expect(vm.onboardingMove, isNull);
        expect(vm.settings.hasSeenOnboardingHand, isTrue);

        final rawSettings = harness.storageChannel.store['player_settings_v1'];
        expect(rawSettings, isNotNull);
        final decoded = jsonDecode(rawSettings!) as Map<String, dynamic>;
        expect(decoded['hasSeenOnboardingHand'], isTrue);
      },
    );

    testWidgets(
      'T1-FA2-02: Tap-tap swap commits valid move, increases score, and records selectTick + swapWhoosh + matchChime SFX',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        tokens[1][2] = 'R';
        tokens[2][1] = 'R';
        tokens[2][2] = 'A';
        tokens[3][2] = 'R';
        tokens[4][2] = 'T';
        harness.seedGrid(_tokensToRows(tokens));

        harness.audioChannel.clearLogs();

        await harness.tapCell(tester, const GridCoord(2, 1));
        expect(vm.selectedCell, const GridCoord(2, 1));
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'selectTick'),
          isTrue,
        );

        await harness.tapCell(tester, const GridCoord(2, 2));
        expect(vm.selectedCell, isNull);
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'swapWhoosh'),
          isTrue,
        );

        await harness.settleBoard(tester);
        expect(vm.engine.score, greaterThanOrEqualTo(50));

        final sfxTypes =
            harness.audioChannel.playSoundCalls.map((c) => c.type).toList();
        expect(sfxTypes, contains('selectTick'));
        expect(sfxTypes, contains('swapWhoosh'));
        expect(sfxTypes, contains('matchChime'));
      },
    );

    testWidgets(
      'T1-FA2-03: Cardinal drag of 0.35 * cellSize commits swap before pointer release',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final tokens = _basePlayableNonMatchingTokens();
        tokens[1][2] = 'R';
        tokens[2][1] = 'R';
        tokens[2][2] = 'A';
        tokens[3][2] = 'R';
        tokens[4][2] = 'T';
        harness.seedGrid(_tokensToRows(tokens));

        final start = harness.cellCenter(tester, 2, 1);
        final endFull = harness.cellCenter(tester, 2, 2);
        final dragTarget = Offset.lerp(start, endFull, 0.35)!;

        final gesture = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveTo(dragTarget);
        await tester.pump(const Duration(milliseconds: 16));

        // Swap must commit during the move (before gesture.up()).
        expect(vm.activeSwaps, isNotEmpty);
        expect(vm.selectedCell, isNull);

        await gesture.up();
        await harness.settleBoard(tester);

        expect(vm.engine.score, greaterThanOrEqualTo(50));
        expect(vm.selectedCell, isNull);
      },
    );

    testWidgets(
      'T1-FA2-04: Tapping hint_button populates hintMove + plays selectTick; tapping board clears hintMove',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        expect(vm.hintMove, isNull);
        harness.audioChannel.clearLogs();

        await tester.tap(harness.hintButtonFinder);
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.hintMove, isNotNull);
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'selectTick'),
          isTrue,
        );

        await harness.tapCell(tester, const GridCoord(0, 0));
        expect(vm.hintMove, isNull);
      },
    );

    testWidgets(
      'T1-FA2-05: Idle board for 13.1s activates idleHintMove and clears on pointer down',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        expect(vm.onboardingMove, isNull);
        expect(vm.hintMove, isNull);
        expect(vm.idleHintMove, isNull);

        await harness.pumpRealTime(
          tester,
          const Duration(milliseconds: 13100),
        );
        expect(vm.idleHintMove, isNotNull);

        final gesture =
            await tester.startGesture(harness.cellCenter(tester, 0, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.idleHintMove, isNull);

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 16));
      },
    );
  });

  group('Tier 1 — FA-3: Classic Progressive & Endless Zen Modes', () {
    testWidgets(
      'T1-FA3-01: Classic mode HUD shows STG 1 and 0 / 2500',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        expect(vm.engine.mode, GameMode.classic);
        expect(find.text('STG 1'), findsOneWidget);
        expect(find.text('0 / 2500'), findsOneWidget);
        expect(
          find.descendant(of: harness.hudFinder, matching: find.text('0')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T1-FA3-02: Classic Stage 1 >= 2500 pts shows STAGE 1 CLEAR!, pauses 0.8s, transitions to STG 2 (target 5000) with fresh board',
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

        await harness.swipeCells(
          tester,
          const GridCoord(3, 3),
          const GridCoord(3, 4),
        );

        // Advance until stageTransitionPause begins.
        var waited = Duration.zero;
        while (vm.stageTransitionPause <= 0 &&
            waited < const Duration(seconds: 3)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }

        expect(vm.stageTransitionPause, greaterThan(0));
        expect(vm.engine.stage, 1);
        harness.expectBannerVisible('STAGE 1 CLEAR!');

        // Pump past the 0.8s celebratory pause to complete stage transition.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 850));
        expect(vm.engine.stage, 2);
        expect(vm.engine.stageTarget, 5000);
        expect(vm.engine.stageProgress, 2880 - 2500);

        await harness.settleBoard(tester);

        expect(find.text('STG 2'), findsOneWidget);
        expect(find.text('380 / 5000'), findsOneWidget);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );

        var count = 0;
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            expect(vm.engine.grid[r][c], isNotNull);
            expect(vm.engine.grid[r][c]!.isGem, isTrue);
            count++;
          }
        }
        expect(count, 64);
      },
    );

    testWidgets(
      'T1-FA3-03: Switch to Endless Zen via MenuModal -> HUD shows ZEN, ENDLESS ZEN • BREATHE, and AMBIENT OFF',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        expect(vm.engine.mode, GameMode.zen);
        expect(harness.menuModalFinder, findsNothing);
        expect(find.text('ZEN'), findsOneWidget);
        expect(find.text('ENDLESS ZEN • BREATHE'), findsOneWidget);
        expect(find.text('AMBIENT OFF'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA3-04: Tapping AMBIENT OFF pill on Zen HUD updates to AMBIENT ON and sends ambientEnabled: true, zenMode: true',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        expect(find.text('AMBIENT OFF'), findsOneWidget);
        harness.audioChannel.clearLogs();

        await tester.tap(find.text('AMBIENT OFF'));
        await tester.pump(const Duration(milliseconds: 40));

        expect(find.text('AMBIENT ON'), findsOneWidget);
        expect(find.text('AMBIENT OFF'), findsNothing);
        expect(vm.settings.ambientEnabled, isTrue);
        expect(harness.audioChannel.setConfigCalls, isNotEmpty);
        final lastConfig = harness.audioChannel.setConfigCalls.last;
        expect(lastConfig.ambientEnabled, isTrue);
        expect(lastConfig.zenMode, isTrue);
      },
    );

    testWidgets(
      'T1-FA3-05: Deadlock board settle in Zen keeps isGameOver false, shows BOARD REFRESHED banner, and leaves >= 1 legal move',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.zen);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        // Seed a near-deadlock board where swapping (1,1)->(1,0) clears
        // (0,0),(1,0),(2,0); retry up to 10 times if the 3 random refill
        // gems happen to create an accidental legal move.
        var refreshed = false;
        for (var attempt = 0; attempt < 10; attempt++) {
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

          if (harness.bannerTextFinder('BOARD REFRESHED').evaluate().isNotEmpty) {
            refreshed = true;
            break;
          }
        }

        expect(refreshed, isTrue);
        expect(vm.engine.isGameOver, isFalse);
        harness.expectBannerVisible('BOARD REFRESHED');
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        expect(
          BoardGenerator.findAllValidMoves(vm.engine.grid).length,
          greaterThanOrEqualTo(1),
        );
      },
    );
  });
}
