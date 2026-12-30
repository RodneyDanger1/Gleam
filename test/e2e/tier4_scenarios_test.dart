import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/engine/match_detector.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';
import 'package:prism_cascade/ui/core/tactile_ui.dart';

import 'e2e_harness.dart';

/// Base 8x8 gem grid with zero pre-existing matches and zero legal moves.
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
/// swapping `(0, 2) <-> (1, 2)` and zero other valid moves.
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

/// Finds any orthogonal pair of standard gems that does NOT form a valid swap.
MovePair _findAnyInvalidSwap(GameEngine engine) {
  for (var r = 0; r < 8; r++) {
    for (var c = 0; c < 8; c++) {
      final a = GridCoord(r, c);
      final tileA = engine.grid[r][c];
      if (tileA == null || tileA.isObstacle || tileA.isSpecial) continue;
      for (final d in const [GridCoord(0, 1), GridCoord(1, 0)]) {
        final b = GridCoord(r + d.row, c + d.col);
        if (!b.isValid) continue;
        final tileB = engine.grid[b.row][b.col];
        if (tileB == null || tileB.isObstacle || tileB.isSpecial) continue;
        if (!engine.canSwap(a, b)) {
          return MovePair(a, b);
        }
      }
    }
  }
  throw StateError('No invalid gem swap found on grid.');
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
  group('Tier 4 — Real-World Multi-Step Gameplay Scenarios', () {
    testWidgets(
      'T4-01: New Player First Session (onboarding -> hint -> Classic Stage 1 clear -> Stage 2 deadlock -> Game Over -> Play Again & Menu Best)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          markOnboardingSeen: false,
        );

        // 1. Fresh launch with onboarding phantom hand active.
        expect(vm.engine.mode, GameMode.classic);
        expect(vm.settings.hasSeenOnboardingHand, isFalse);
        expect(vm.onboardingMove, isNotNull);
        expect(find.text('STG 1'), findsOneWidget);
        expect(find.text('0 / 2500'), findsOneWidget);

        final onboarding = vm.onboardingMove!;
        await harness.swipeCells(tester, onboarding.a, onboarding.b);
        await harness.settleBoard(tester);

        expect(vm.onboardingMove, isNull);
        expect(vm.settings.hasSeenOnboardingHand, isTrue);
        expect(vm.engine.score, greaterThan(0));
        final savedSettingsRaw =
            harness.storageChannel.store['player_settings_v1'];
        expect(savedSettingsRaw, isNotNull);
        expect(
          (jsonDecode(savedSettingsRaw!)
              as Map<String, dynamic>)['hasSeenOnboardingHand'],
          isTrue,
        );

        // 2. Tap hint_button & play the hinted move.
        final scoreBeforeHint = vm.engine.score;
        harness.audioChannel.clearLogs();
        await tester.tap(harness.hintButtonFinder);
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.hintMove, isNotNull);
        expect(
          harness.audioChannel.playSoundCalls.any((c) => c.type == 'selectTick'),
          isTrue,
        );
        final hintedMove = vm.hintMove!;
        await harness.swipeCells(tester, hintedMove.a, hintedMove.b);
        await harness.settleBoard(tester);

        expect(vm.hintMove, isNull);
        expect(vm.engine.score, greaterThan(scoreBeforeHint));

        // 3. Build high-scoring combo to clear Classic Stage 1 (>= 2500 pts).
        harness.seedGrid(
          _deadlockBaseRows,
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

        var waited = Duration.zero;
        while (vm.stageTransitionPause <= 0 &&
            waited < const Duration(seconds: 3)) {
          await tester.pump(const Duration(milliseconds: 40));
          waited += const Duration(milliseconds: 40);
        }
        expect(vm.stageTransitionPause, greaterThan(0));
        harness.expectBannerVisible('STAGE 1 CLEAR!');

        await harness.pumpRealTime(tester, const Duration(milliseconds: 850));
        await harness.settleBoard(tester);

        expect(vm.engine.stage, 2);
        expect(find.text('STG 2'), findsOneWidget);
        expect(BoardGenerator.findAllValidMoves(vm.engine.grid), isNotEmpty);

        // 4. Reach Classic Stage 2 deadlock -> GameOverModal with NO MORE MOVES, NEW HIGH SCORE!, Stage: 2, zero overflow.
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
        expect(vm.engine.gameOverReason, GameOverReason.noMoreMoves);
        expect(vm.engine.stage, 2);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NO MORE MOVES'), findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsOneWidget);
        expect(find.text('Stage: 2'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final finalScore = vm.engine.score;
        expect(finalScore, greaterThanOrEqualTo(2500));

        // 5. Tap Play Again -> resets to STG 1 and preserves Best: <score> in MenuModal.
        await tester.tap(find.text('Play Again'));
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.gameOverModalFinder, findsNothing);
        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.stage, 1);
        expect(vm.engine.score, 0);
        expect(find.text('STG 1'), findsOneWidget);

        await harness.openMenu(tester);
        expect(harness.menuModalFinder, findsOneWidget);
        expect(find.text('Best: $finalScore'), findsOneWidget);
      },
    );

    testWidgets(
      'T4-02: High-Speed Blitz Adrenaline Sprint (concurrent left/right swaps -> +5s reserve -> invalid lock & x1 reset -> LAST HURRAH! -> TIME UP!)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Switch to Blitz Speed via MenuModal -> '1:00 GO!'.
        await harness.selectMode(tester, GameMode.blitz);
        expect(vm.engine.mode, GameMode.blitz);
        harness.expectBannerVisible('1:00 GO!');
        expect(find.text('BLITZ'), findsOneWidget);
        expect(find.text('TIME 1:00'), findsOneWidget);
        expect(find.text('x1'), findsOneWidget);

        // 2. Seed disjoint left {0,1}, right {6,7}, and center {3,4} (+5s) matches.
        harness.seedGrid(
          const [
            'R T C E S A D A',
            'R E S A D R T A',
            'T R D R T C A E',
            'D R T C E S A D',
            'T C E S A D R T',
            'E S A D D T C E',
            'A D R D E E S A',
            'R T C E D A D R',
          ],
          bonusSeconds: {const GridCoord(6, 3): 5},
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        // Start overlapping swaps across left {0,1} and right {6,7}:
        // Swap 1 enters flash/fall while Swap 2 starts in {6,7}.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
          steps: 2,
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 120));
        await harness.swipeCells(
          tester,
          const GridCoord(2, 6),
          const GridCoord(2, 7),
          steps: 2,
        );
        expect(vm.lockedColumns.containsAll(const {0, 1, 6, 7}), isTrue);

        await harness.pumpRealTime(tester, const Duration(milliseconds: 200));
        expect(vm.engine.speedMultiplier, greaterThanOrEqualTo(2));

        // 3. Immediately match the +5s reserve gem in {3,4} to climb >= x3 and bank +5s.
        await harness.swipeCells(
          tester,
          const GridCoord(6, 3),
          const GridCoord(6, 4),
          steps: 2,
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));
        expect(vm.engine.reserveBonusSeconds, greaterThanOrEqualTo(5));
        expect(vm.engine.speedMultiplier, greaterThanOrEqualTo(3));
        harness.expectBannerVisible('+5s TIME!');
        expect(
          find.textContaining('(+${vm.engine.reserveBonusSeconds}s)'),
          findsOneWidget,
        );

        // Settle up to 900ms (still inside 1.65s speed flame window) before testing invalid swap reset.
        await harness.settleBoard(
          tester,
          maxWait: const Duration(milliseconds: 900),
        );
        expect(vm.engine.speedMultiplier, greaterThanOrEqualTo(3));

        // 4. Accidental invalid swap -> 0.25s lock & x1 reset.
        final invalidMove = _findAnyInvalidSwap(vm.engine);
        harness.audioChannel.clearLogs();
        await harness.swipeCells(
          tester,
          invalidMove.a,
          invalidMove.b,
          steps: 2,
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 160));

        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('invalidThud'),
        );
        expect(vm.engine.speedMultiplier, 1);
        expect(find.text('x1'), findsOneWidget);
        expect(vm.engine.inputPenaltyLockRemaining, greaterThan(0.0));

        // Wait past the 0.25s penalty lock and revert animation.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 460));
        expect(vm.engine.inputPenaltyLockRemaining, 0.0);

        // 5. Let 60s clock expire into LAST HURRAH!.
        var guard = 0;
        while (!vm.engine.inLastHurrah &&
            !vm.engine.isGameOver &&
            guard < 1600) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.inLastHurrah, isTrue);
        harness.expectBannerVisible('LAST HURRAH!');
        expect(find.textContaining('LAST HURRAH!'), findsAtLeastNWidgets(1));

        // 6. Let Last Hurrah expire mid-swap -> TIME UP! GameOverModal with no post-game-over score drift & zero overflow.
        while (vm.engine.remainingSeconds > 0.07) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        _seedSingleTopMatch(harness, GemColor.ruby);
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
          steps: 1,
        );

        var expiryGuard = 0;
        while (!vm.engine.isGameOver && expiryGuard < 20) {
          await tester.pump(const Duration(milliseconds: 20));
          expiryGuard++;
        }

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.timeUp);
        final scoreAtGameOver = vm.engine.score;

        await harness.pumpRealTime(tester, const Duration(seconds: 1));
        expect(vm.engine.score, scoreAtGameOver);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('TIME UP!'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4-03: Crystal Excavation Deep Dig (MINING -> damage dirt, 2-HP stone & relic -> DEPTH 100m! +30s scroll -> TIME UP! Depth: 100m)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Switch to Crystal Excavation.
        await harness.selectMode(tester, GameMode.excavation);
        expect(vm.engine.mode, GameMode.excavation);
        expect(find.text('MINING'), findsOneWidget);
        expect(find.text('DEPTH 0m • 1:30'), findsOneWidget);

        // 2. Seed dirt (6,1), 2-HP stone (6,2), relic (6,3), and row-7 dirt (7,0)
        //    with horizontal emerald match (5,1)-(5,3) via (4,2)<->(5,2).
        final rows1 = List<String>.from(_deadlockBaseRows);
        rows1[5] = 'C E A E R T C E';
        harness.seedGrid(
          rows1,
          dirt: {const GridCoord(6, 1), const GridCoord(7, 0)},
          stones: {const GridCoord(6, 2): 2},
          relics: {const GridCoord(6, 3)},
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        final timeBeforeRelic = vm.engine.remainingSeconds;
        final scoreBeforeDig = vm.engine.score;

        await harness.swipeCells(
          tester,
          const GridCoord(4, 2),
          const GridCoord(5, 2),
        );
        await harness.settleBoard(tester);

        // Dirt cleared, 2-HP stone dropped to hp=1, relic cleared (+5s & +500 pts).
        expect(vm.engine.grid[6][1]?.isObstacle, isFalse);
        expect(vm.engine.grid[6][2]?.kind, CellKind.stone);
        expect(vm.engine.grid[6][2]?.hp, 1);
        expect(vm.engine.grid[6][3]?.isObstacle, isFalse);
        expect(vm.engine.depthMeters, 0);
        expect(vm.engine.remainingSeconds, greaterThan(timeBeforeRelic + 3.5));
        expect(vm.engine.score - scoreBeforeDig, greaterThanOrEqualTo(625));

        // 3. Finish the remaining 1-HP stone at (6,2) -> clears rows 0..6 and triggers DEPTH 100m! +30s.
        final rows2 = List<String>.from(_deadlockBaseRows);
        rows2[5] = 'C E A E R T C E';
        harness.seedGrid(
          rows2,
          dirt: {const GridCoord(7, 0)},
          stones: {const GridCoord(6, 2): vm.engine.grid[6][2]!.hp},
        );
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);
        final timeBeforeScroll = vm.engine.remainingSeconds;

        await harness.swipeCells(
          tester,
          const GridCoord(4, 2),
          const GridCoord(5, 2),
        );

        var sawDepthBanner = false;
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          if (find.text('DEPTH 100m! +30s').evaluate().isNotEmpty) {
            sawDepthBanner = true;
            break;
          }
        }
        await harness.settleBoard(tester);

        expect(sawDepthBanner, isTrue);
        expect(vm.engine.depthMeters, 100);
        expect(vm.engine.excavationLevel, 2);
        expect(vm.engine.remainingSeconds, greaterThan(timeBeforeScroll + 25.0));
        expect(find.textContaining('DEPTH 100m •'), findsOneWidget);

        // 4. Let clock expire -> TIME UP! GameOverModal showing Depth: 100m & zero overflow.
        var guard = 0;
        while (!vm.engine.isGameOver && guard < 3600) {
          await tester.pump(const Duration(milliseconds: 40));
          guard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.timeUp);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('TIME UP!'), findsOneWidget);
        expect(find.text('Depth: 100m'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4-04: Ice-Column Defense Survival & Freeze (columns rise -> shatter frost -> FROST WARNING! BREAK ICE -> recover -> FROZEN OVER!)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Switch to Ice-Column Defense.
        await harness.selectMode(tester, GameMode.iceDefense);
        expect(vm.engine.mode, GameMode.iceDefense);
        expect(find.text('FROST'), findsOneWidget);
        expect(find.text('FROST: 0 / 8 • MATCH IN ICED COLS'), findsOneWidget);

        // 2. Advance real-time until at least two columns rise naturally.
        var riseGuard = 0;
        while (vm.engine.iceHeight.where((h) => h >= 1).length < 2 &&
            riseGuard < 1200) {
          await tester.pump(const Duration(milliseconds: 40));
          riseGuard++;
        }
        expect(
          vm.engine.iceHeight.where((h) => h >= 1).length,
          greaterThanOrEqualTo(2),
        );

        // 3. Match inside an iced column (col 0) to reduce frost.
        final icedCol = vm.engine.iceHeight.indexWhere((h) => h >= 1);
        expect(icedCol, greaterThanOrEqualTo(0));
        final heightBeforeMatch = vm.engine.iceHeight[icedCol];

        // Vertical 3-match in col 0 via (2,1)<->(2,0); if icedCol != 0, adjust col 0..7.
        // Slot 0/8 always charges col 0 first, so icedCol == 0.
        expect(icedCol, 0);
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
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.iceHeight[0], lessThan(heightBeforeMatch));

        // 4. Allow col 0 to reach iceHeight == 8 -> FROST WARNING! BREAK ICE.
        vm.engine.iceHeight[0] = 7;
        vm.engine.iceProgress[0] = 0.98;
        var warnGuard = 0;
        while (vm.engine.iceHeight[0] < 8 && warnGuard < 500) {
          await tester.pump(const Duration(milliseconds: 40));
          warnGuard++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.iceHeight[0], 8);
        expect(vm.engine.iceWarningCountdown, greaterThan(0.0));
        expect(
          find.textContaining('FROST WARNING! BREAK ICE'),
          findsOneWidget,
        );

        // 5. Break col 0 before 0s to cancel the warning.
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

        // 6. Allow another column (col 3) to hit 8 and let 6.0s expire -> FROZEN OVER!.
        vm.engine.iceHeight[3] = 7;
        vm.engine.iceProgress[3] = 0.98;
        var col3Guard = 0;
        while (vm.engine.iceHeight[3] < 8 && col3Guard < 500) {
          await tester.pump(const Duration(milliseconds: 40));
          col3Guard++;
        }
        expect(vm.engine.iceHeight[3], 8);
        expect(
          find.textContaining('FROST WARNING! BREAK ICE'),
          findsOneWidget,
        );

        await harness.pumpRealTime(tester, const Duration(milliseconds: 6500));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.iceFrozen);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('FROZEN OVER!'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4-05: Royal Hand Curse & 3-Skull Run (non-cursed hand -> banished One Pair 1.5x -> no FateCoin replay -> 3 skulls Game Over)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Switch to Royal Hand.
        await harness.selectMode(tester, GameMode.cardMatch);
        expect(vm.engine.mode, GameMode.cardMatch);
        expect(find.text('CARDS'), findsOneWidget);
        expect(find.text('CURSE: Pair'), findsOneWidget);
        expect(find.text('•'), findsNWidgets(5));

        // 2. Play 5 swaps to finish non-cursed Prism Spectrum hand.
        const firstHandColors = <GemColor>[
          GemColor.ruby,
          GemColor.topaz,
          GemColor.citrine,
          GemColor.emerald,
          GemColor.sapphire,
        ];
        for (var i = 0; i < firstHandColors.length; i++) {
          _seedSingleTopMatch(harness, firstHandColors[i]);
          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          if (i < firstHandColors.length - 1) {
            await harness.settleBoard(tester);
            expect(vm.engine.currentHand.length, i + 1);
            expect(find.text('•'), findsNWidgets(4 - i));
          } else {
            await harness.pumpRealTime(
              tester,
              const Duration(milliseconds: 280),
            );
          }
        }

        expect(vm.engine.handsCompleted, 1);
        expect(vm.engine.currentHand, isEmpty);
        expect(
          vm.engine.score,
          greaterThanOrEqualTo(PokerRank.flush.bonusPoints + 250),
        );
        harness.expectBannerVisible('PRISM SPECTRUM!');
        expect(find.text('•'), findsNWidgets(5));
        await harness.settleBoard(tester);

        // 3. Play cursed One Pair hand with banished outcome ('CURSE BANISHED!', ✦, 1.5x pts).
        var banished = false;
        for (var attempt = 0; attempt < 25; attempt++) {
          if (vm.engine.skulls > 0 || vm.engine.cursedRank != PokerRank.onePair) {
            vm.engine.skulls = 0;
            vm.engine.cursedRank = PokerRank.onePair;
            vm.engine.isGameOver = false;
            vm.engine.gameOverReason = null;
          }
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

          final eval = vm.engine.lastHandEvaluation;
          if (eval != null && eval.wasCursed && eval.curseDismissed) {
            banished = true;
            break;
          }
          await harness.settleBoard(tester);
        }

        expect(banished, isTrue);
        expect(vm.engine.skulls, 0);
        expect(
          vm.engine.lastHandEvaluation!.points,
          (PokerRank.onePair.bonusPoints * 1.5).round(),
        );
        harness.expectBannerVisible('CURSE BANISHED!');
        expect(vm.fateCoinOverlay?.banished, isTrue);
        expect(
          find.descendant(
            of: harness.boardFinder,
            matching: find.text('✦'),
          ),
          findsOneWidget,
        );

        // Wait for FateCoinOverlay (1.1s) to expire completely.
        await harness.pumpRealTime(tester, const Duration(milliseconds: 1300));
        await harness.settleBoard(tester);
        expect(vm.fateCoinOverlay, isNull);

        // 4. Next turn's cascade must NOT replay FateCoinOverlay (BUG-13).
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
        await harness.settleBoard(tester);

        // 5. Accumulate 3 skulls -> CURSE CLAIMED YOU! GameOverModal with Hands count & zero overflow.
        for (var attempt = 0; attempt < 40 && !vm.engine.isGameOver; attempt++) {
          final target = vm.engine.cursedRank ?? PokerRank.onePair;
          expect(target, isNot(PokerRank.highCard));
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
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4-06: Endless Zen Relaxation, Audio Controls & App Lifecycle (MenuModal live switches -> HUD ambient toggle -> paused mid-drag -> BOARD REFRESHED)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // 1. Switch to Endless Zen.
        await harness.selectMode(tester, GameMode.zen);
        expect(vm.engine.mode, GameMode.zen);
        expect(find.text('ZEN'), findsOneWidget);
        expect(find.text('ENDLESS ZEN • BREATHE'), findsOneWidget);
        expect(find.text('AMBIENT OFF'), findsOneWidget);

        // 2. Open MenuModal, toggle SFX OFF & Ambient ON -> live Switch updates & setConfig.
        await harness.openMenu(tester);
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
        final menuConfig = harness.audioChannel.setConfigCalls.last;
        expect(menuConfig.sfxEnabled, isFalse);
        expect(menuConfig.ambientEnabled, isTrue);
        expect(menuConfig.zenMode, isTrue);

        // 3. Resume -> toggle HUD AMBIENT ON -> AMBIENT OFF.
        await tester.tap(find.text('Resume'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(harness.menuModalFinder, findsNothing);
        expect(vm.isPaused, isFalse);
        expect(find.text('AMBIENT ON'), findsOneWidget);

        await tester.tap(find.text('AMBIENT ON'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('AMBIENT OFF'), findsOneWidget);
        expect(vm.settings.ambientEnabled, isFalse);
        expect(harness.audioChannel.setConfigCalls.last.ambientEnabled, isFalse);
        expect(harness.audioChannel.setConfigCalls.last.zenMode, isTrue);

        // 4. Simulate AppLifecycleState.paused mid-drag then resumed.
        final cellSize = harness.boardRect(tester).width / 8.0;
        final dragStart = harness.cellCenter(tester, 3, 3);
        final gesture = await tester.startGesture(dragStart);
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveTo(dragStart + Offset(cellSize * 0.20, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(vm.dragOriginCoord, const GridCoord(3, 3));
        expect(vm.dragPreviewOffsetCells, isNot(Offset.zero));

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump(const Duration(milliseconds: 40));
        expect(vm.isPaused, isTrue);
        expect(vm.dragOriginCoord, isNull);
        expect(vm.dragPreviewOffsetCells, Offset.zero);

        await harness.pumpRealTime(tester, const Duration(milliseconds: 300));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump(const Duration(milliseconds: 40));
        await gesture.up();
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.isPaused, isFalse);
        expect(harness.menuModalFinder, findsNothing);
        expect(vm.activeSwaps, isEmpty);

        // 5. Force deadlock -> BOARD REFRESHED keeps play endless.
        var refreshed = false;
        for (var attempt = 0; attempt < 10; attempt++) {
          harness.seedGrid(const [
            'R T C E S A D R',
            'C R S A D R T C',
            'R A D R T C E S',
            'D R T C E S A D',
            'T C E S A D R T',
            'E S A D R T C E',
            'A D R T C E S A',
            'R T C E S A D R',
          ]);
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
        expect(BoardGenerator.findAllValidMoves(vm.engine.grid), isNotEmpty);
      },
    );

    testWidgets(
      'T4-07: Responsive Orientation & Narrow-Screen Playthrough (360x780 portrait tooltip -> 650x450 narrow landscape zero overlap + tooltip -> 844x390 Game Over -> Modes & PopScope)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(
          tester,
          viewportSize: const Size(360, 780),
        );
        expect(tester.takeException(), isNull);

        // 1. Portrait 360x780: spawn special gem -> verify bottom DiscoveryTooltipPill.
        final blasterRows = List<String>.from(_deadlockBaseRows);
        blasterRows[0] = 'R R T R S A D R';
        blasterRows[1] = 'C E R A D R T C';
        blasterRows[6] = 'A D R T C E T A';
        blasterRows[7] = 'R T C E S T C T';
        harness.seedGrid(blasterRows);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));

        final portraitTooltipFinder = find.textContaining('Power-Blaster!');
        expect(portraitTooltipFinder, findsOneWidget);
        expect(
          tester.getTopLeft(portraitTooltipFinder).dy,
          greaterThanOrEqualTo(harness.boardRect(tester).bottom - 1.0),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.isGameOver, isFalse);

        // 2. Resize to narrow landscape 650x450 -> zero HUD/board overlap & landscape tooltip.
        tester.view.physicalSize = const Size(650, 450);
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);

        final hudRect = tester.getRect(harness.hudFinder);
        final narrowBoardRect = harness.boardRect(tester);
        expect(
          hudRect.right,
          lessThanOrEqualTo(narrowBoardRect.left),
          reason:
              'CompactTopHud (${hudRect.right}) must not overlap board (${narrowBoardRect.left}) at 650x450.',
        );

        // Spawn CrossNova in narrow landscape to trigger landscape tooltip.
        final cleanLtRows = List<String>.from(_deadlockBaseRows);
        cleanLtRows[0] = 'R T R E S A D R';
        cleanLtRows[1] = 'C E R A D R T C';
        cleanLtRows[2] = 'S R T R R C E S';
        cleanLtRows[6] = 'A D R T C E T A';
        cleanLtRows[7] = 'R T C E S T C T';
        harness.seedGrid(cleanLtRows);
        expect(MatchDetector.findMatches(vm.engine.grid), isEmpty);

        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 2),
        );
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));
        expect(find.textContaining('Cross-Nova!'), findsOneWidget);
        await harness.settleBoard(tester);
        expect(vm.engine.isGameOver, isFalse);

        // 3. Resize to 844x390 landscape -> trigger Game Over with NEW HIGH SCORE! -> zero RenderFlex overflow.
        tester.view.physicalSize = const Size(844, 390);
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);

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

        // 4. Tap Modes -> MenuModal opens, and PopScope back closes it cleanly.
        await tester.tap(find.text('Modes'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(harness.menuModalFinder, findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 40));
        expect(harness.menuModalFinder, findsNothing);
        expect(harness.boardFinder, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
