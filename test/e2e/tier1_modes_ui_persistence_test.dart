import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';
import 'package:prism_cascade/ui/core/tactile_ui.dart';

import 'e2e_harness.dart';

/// Base 8x8 gem grid with zero pre-existing matches and zero valid moves.
/// Adjacent cells never match horizontally or vertically (cyclic shift +2 mod 7).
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

  harness.seedGrid(rows, bonusSeconds: bonusSeconds);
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
  group('Tier 1 — FA-4: Blitz Speed Mode & Concurrent Play', () {
    testWidgets(
      'T1-FA4-01: switching to Blitz Speed shows 1:00 GO! banner and BLITZ / TIME 1:00 / x1 HUD',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        expect(vm.engine.mode, GameMode.blitz);
        harness.expectBannerVisible('1:00 GO!');
        expect(find.text('BLITZ'), findsOneWidget);
        expect(find.text('TIME 1:00'), findsOneWidget);
        expect(find.text('x1'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA4-02: two consecutive valid swaps within 0.8s climb speedMultiplier 1 -> 2 -> 3 and show x3',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Seed two non-interfering top-row matches and a third row-3 match:
        // Move 1 (sets baseline match time): (0,2) <-> (1,2)
        // Move 2 (within 0.8s -> x2): (0,5) <-> (1,5)
        // Move 3 (within 0.8s -> x3): (3,2) <-> (4,2)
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

        // Initial match establishes active chain window (timeSinceLastMatch = 0, x1).
        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 1);

        // Consecutive swap 1 within <0.8s climbs speedMultiplier 1 -> 2.
        await harness.swipeCells(
          tester,
          const GridCoord(0, 5),
          const GridCoord(1, 5),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 2);

        // Consecutive swap 2 within <0.8s climbs speedMultiplier 2 -> 3.
        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.speedMultiplier, 3);
        expect(find.text('x3'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA4-03: matching a +5s time gem in Blitz displays +5s TIME! banner and (+5s) HUD reserve',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);
        _seedSingleTopMatch(
          harness,
          GemColor.ruby,
          bonusSeconds: {const GridCoord(0, 0): 5},
        );

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        // Pump past swap (0.155s) + hitstop (0.06s) so Wave 0 emits +5s TIME!
        await harness.pumpRealTime(tester, const Duration(milliseconds: 280));

        expect(vm.engine.reserveBonusSeconds, 5);
        harness.expectBannerVisible('+5s TIME!');
        expect(find.textContaining('(+5s)'), findsOneWidget);

        await harness.settleBoard(tester);
        expect(vm.engine.reserveBonusSeconds, 5);
        expect(find.textContaining('(+5s)'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA4-04: expiring main 60s timer with reserve bonus triggers LAST HURRAH! then TIME UP! GameOverModal',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);
        _seedSingleTopMatch(
          harness,
          GemColor.ruby,
          bonusSeconds: {const GridCoord(0, 0): 5},
        );

        await harness.swipeCells(
          tester,
          const GridCoord(0, 2),
          const GridCoord(1, 2),
        );
        await harness.settleBoard(tester);
        expect(vm.engine.reserveBonusSeconds, 5);

        // Advance remaining main clock down to 0 in <= 50ms ticks.
        var guardTicks = 0;
        while (!vm.engine.inLastHurrah && guardTicks < 1600) {
          await tester.pump(const Duration(milliseconds: 40));
          guardTicks++;
        }

        expect(vm.engine.inLastHurrah, isTrue);
        expect(vm.engine.isGameOver, isFalse);
        harness.expectBannerVisible('LAST HURRAH!');
        expect(find.textContaining('LAST HURRAH!'), findsAtLeastNWidgets(2));

        // Let the 5s Last Hurrah reserve expire.
        guardTicks = 0;
        while (!vm.engine.isGameOver && guardTicks < 200) {
          await tester.pump(const Duration(milliseconds: 40));
          guardTicks++;
        }
        await tester.pump(const Duration(milliseconds: 40));

        expect(vm.engine.isGameOver, isTrue);
        expect(vm.engine.gameOverReason, GameOverReason.timeUp);
        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('TIME UP!'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA4-05: concurrent swaps in disjoint columns {0,1} and {6,7} execute simultaneously in Blitz',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.blitz);

        // Disjoint matches confined strictly to columns {0,1} and {6,7}:
        // Left: (0,0)=R, (1,0)=R, (2,0)=T, (2,1)=R -> swap (2,1) <-> (2,0)
        // Right: (0,7)=S, (1,7)=S, (2,7)=C, (2,6)=S -> swap (2,6) <-> (2,7)
        harness.seedGrid(const [
          'R T C E S A D S',
          'R E S A D R T S',
          'T R D R T C S C',
          'D A T C E S A D',
          'T C E S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);

        final leftAnchorId = vm.engine.grid[0][0]!.id;
        final rightAnchorId = vm.engine.grid[0][7]!.id;

        // Start left swipe in cols {0,1}; swap duration is 0.155s (64ms elapsed here).
        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
          steps: 2,
        );
        expect(vm.activeSwaps.length, 1);

        // Immediately start right swipe in disjoint cols {6,7} while left swap is still animating.
        await harness.swipeCells(
          tester,
          const GridCoord(2, 6),
          const GridCoord(2, 7),
          steps: 2,
        );

        // Both swaps must be active concurrently rather than blocked/queued.
        expect(vm.activeSwaps.length, 2);

        await harness.settleBoard(tester);
        expect(vm.isBoardFullyIdle, isTrue);
        expect(vm.engine.grid[0][0]!.id, isNot(leftAnchorId));
        expect(vm.engine.grid[0][7]!.id, isNot(rightAnchorId));
        expect(vm.engine.score, greaterThanOrEqualTo(100));
      },
    );
  });

  group('Tier 1 — FA-5: Crystal Excavation & Ice-Column Defense', () {
    testWidgets(
      'T1-FA5-01: switching to Crystal Excavation shows MINING, DEPTH 0m • 1:30, and obstacles in rows 5..7',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        expect(vm.engine.mode, GameMode.excavation);
        expect(find.text('MINING'), findsOneWidget);
        expect(find.text('DEPTH 0m • 1:30'), findsOneWidget);

        var bottomObstacles = 0;
        for (var r = 5; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            if (vm.engine.grid[r][c]?.isObstacle ?? false) {
              bottomObstacles++;
            }
          }
        }
        expect(bottomObstacles, greaterThan(0));
      },
    );

    testWidgets(
      'T1-FA5-02: matching gems adjacent to dirt and relic clears both (+75 / +500 pts, +5s, digEarth SFX)',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Match at (4,0),(4,1),(4,2) via (3,2) <-> (4,2).
        // Dirt (1 HP) at (5,0) touches (4,0); Relic (1 HP) at (5,2) touches (4,2).
        // Extra stone at (6,4) prevents depth scroll so obstacle rewards are isolated.
        final rows = List<String>.from(_deadlockBaseRows);
        rows[2] = 'S A D R T C E S';
        rows[3] = 'D R T C E S A D';
        rows[4] = 'T T C S A D R T';
        harness.seedGrid(
          rows,
          dirt: {const GridCoord(5, 0)},
          relics: {const GridCoord(5, 2)},
          stones: {const GridCoord(6, 4): 2},
        );

        final timerBefore = vm.engine.remainingSeconds;
        harness.audioChannel.clearLogs();

        await harness.swipeCells(
          tester,
          const GridCoord(3, 2),
          const GridCoord(4, 2),
        );
        await harness.settleBoard(tester);

        // Both 1-HP obstacles at (5,0) and (5,2) cleared and refilled with gems.
        expect(vm.engine.grid[5][0]?.isObstacle, isFalse);
        expect(vm.engine.grid[5][2]?.isObstacle, isFalse);
        // Stone at (6,4) remains untouched.
        expect(vm.engine.grid[6][4]?.kind, CellKind.stone);
        // 50 (3-match) + 75 (dirt) + 500 (relic) = 625 minimum.
        expect(vm.engine.score, greaterThanOrEqualTo(625));
        // +5s from relic minus ~0.8s settle time -> net gain > +3s.
        expect(vm.engine.remainingSeconds, greaterThan(timerBefore + 3.0));
        expect(
          harness.audioChannel.playSoundCalls.map((c) => c.type),
          contains('digEarth'),
        );
      },
    );

    testWidgets(
      'T1-FA5-03: clearing all obstacles in rows 0..6 scrolls depth +100m, adds +30s, shows banner, and spawns deeper obstacles',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.excavation);

        // Only obstacle in rows 0..6 is a 1-HP dirt at (4,0), adjacent to match (3,0)-(3,2).
        final rows = List<String>.from(_deadlockBaseRows);
        rows[2] = 'S A D R T C E S';
        rows[3] = 'D D T C E S A D';
        rows[4] = 'T C E S A D R T';
        harness.seedGrid(
          rows,
          dirt: {const GridCoord(4, 0)},
          stones: {const GridCoord(7, 7): 2},
        );

        final timerBefore = vm.engine.remainingSeconds;
        await harness.swipeCells(
          tester,
          const GridCoord(2, 2),
          const GridCoord(3, 2),
        );

        // Pump in 40ms steps until depth scroll completes so banner is still visible.
        var ticks = 0;
        while (vm.engine.depthMeters < 100 && ticks < 80) {
          await tester.pump(const Duration(milliseconds: 40));
          ticks++;
        }

        expect(vm.engine.depthMeters, 100);
        expect(vm.engine.excavationLevel, 2);
        expect(vm.engine.remainingSeconds, greaterThan(timerBefore + 25.0));
        harness.expectBannerVisible('DEPTH 100m! +30s');
        expect(find.textContaining('DEPTH 100m •'), findsOneWidget);

        var deeperObstacles = 0;
        for (var r = 5; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            if (vm.engine.grid[r][c]?.isObstacle ?? false) {
              deeperObstacles++;
            }
          }
        }
        expect(deeperObstacles, greaterThan(0));
      },
    );

    testWidgets(
      'T1-FA5-04: Ice-Column Defense shows FROST HUD and advances column frost over real time',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.iceDefense);

        expect(vm.engine.mode, GameMode.iceDefense);
        expect(find.text('FROST'), findsOneWidget);
        expect(find.text('FROST: 0 / 8 • MATCH IN ICED COLS'), findsOneWidget);

        // At score 0, rate = 0.082 rows/sec rotating 2 cols every 4.5s (~39s for first col to hit height 1).
        await harness.pumpRealTime(tester, const Duration(seconds: 5));
        expect(vm.engine.iceProgress.any((p) => p > 0), isTrue);

        var ticks = 0;
        while (!vm.engine.iceHeight.any((h) => h >= 1) && ticks < 1000) {
          await tester.pump(const Duration(milliseconds: 40));
          ticks++;
        }

        expect(
          vm.engine.iceHeight.any((h) => h >= 1),
          isTrue,
        );
        expect(
          find.text('FROST: 1 / 8 • MATCH IN ICED COLS'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T1-FA5-05: matching tiles inside an iced column drops iceHeight 4 -> 2 and updates HUD',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.iceDefense);

        // Seed vertical 3-match in column 0 via (2,1) <-> (2,0) and set col 0 iceHeight = 4.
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
        vm.engine.iceHeight[0] = 4;
        vm.setPaused(true);
        vm.setPaused(false);
        await tester.pump(const Duration(milliseconds: 40));

        expect(find.text('FROST: 4 / 8 • MATCH IN ICED COLS'), findsOneWidget);

        await harness.swipeCells(
          tester,
          const GridCoord(2, 1),
          const GridCoord(2, 0),
        );
        await harness.settleBoard(tester);

        expect(vm.engine.iceHeight[0], 2);
        expect(find.text('FROST: 2 / 8 • MATCH IN ICED COLS'), findsOneWidget);
      },
    );
  });

  group('Tier 1 — FA-6: Royal Hand (Card-Match) Mode', () {
    testWidgets(
      'T1-FA6-01: switching to Royal Hand shows CARDS, 5 empty card slots, CURSE: Pair, and 3 skulls',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);

        expect(vm.engine.mode, GameMode.cardMatch);
        expect(find.text('CARDS'), findsOneWidget);
        expect(find.text('•'), findsNWidgets(5));
        expect(find.text('CURSE: Pair'), findsOneWidget);
        expect(find.text('☠'), findsNWidgets(3));
      },
    );

    testWidgets(
      'T1-FA6-02: performing 4 valid swaps fills 4 HUD card slots in currentHand',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);

        final colors = [
          GemColor.ruby,
          GemColor.topaz,
          GemColor.citrine,
          GemColor.emerald,
        ];
        for (final color in colors) {
          _seedSingleTopMatch(harness, color);
          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          await harness.settleBoard(tester);
        }

        expect(vm.engine.currentHand, equals(colors));
        expect(find.text('•'), findsNWidgets(1));
      },
    );

    testWidgets(
      'T1-FA6-03: completing a 5th match with non-cursed Prism Spectrum awards bonus, clears hand, and shows banner',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);
        expect(vm.engine.cursedRank, PokerRank.onePair);

        // 5 distinct colors -> PokerRank.flush ('Prism Spectrum', +4200 pts, non-cursed).
        final colors = [
          GemColor.ruby,
          GemColor.topaz,
          GemColor.citrine,
          GemColor.emerald,
          GemColor.sapphire,
        ];
        for (var i = 0; i < colors.length; i++) {
          _seedSingleTopMatch(harness, colors[i]);
          await harness.swipeCells(
            tester,
            const GridCoord(0, 2),
            const GridCoord(1, 2),
          );
          if (i < colors.length - 1) {
            await harness.settleBoard(tester);
          } else {
            await harness.pumpRealTime(
              tester,
              const Duration(milliseconds: 280),
            );
          }
        }

        expect(vm.engine.handsCompleted, 1);
        expect(vm.engine.currentHand, isEmpty);
        // 5 * 50 match pts + 4200 Prism Spectrum bonus = 4450 minimum.
        expect(
          vm.engine.score,
          greaterThanOrEqualTo(PokerRank.flush.bonusPoints + 250),
        );
        harness.expectBannerVisible('PRISM SPECTRUM!');
        expect(find.text('•'), findsNWidgets(5));
      },
    );

    testWidgets(
      'T1-FA6-04: triggering cursed One Pair with banished outcome shows CURSE BANISHED! + FateCoinOverlay (✦) and 1.5x bonus',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);

        var banished = false;
        for (var attempt = 0; attempt < 25; attempt++) {
          if (vm.engine.skulls > 0 || vm.engine.cursedRank != PokerRank.onePair) {
            vm.startMode(GameMode.cardMatch);
            await tester.pump(const Duration(milliseconds: 40));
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
        expect(find.text('✦'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA6-05: accumulating 3 cursed skulls triggers CURSE CLAIMED YOU! GameOverModal with Hands count',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.selectMode(tester, GameMode.cardMatch);

        for (var attempt = 0; attempt < 40 && !vm.engine.isGameOver; attempt++) {
          final target = vm.engine.cursedRank ?? PokerRank.onePair;
          if (target == PokerRank.highCard) {
            // Pre-M1 fallback if pickFairCursedRank selected unreachable highCard.
            vm.startMode(GameMode.cardMatch);
            await tester.pump(const Duration(milliseconds: 40));
            continue;
          }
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
      },
    );
  });

  group('Tier 1 — FA-7: UI, Modals, Audio, Persistence & Responsive Layout',
      () {
    testWidgets(
      'T1-FA7-01: MenuModal pauses game, lists all 6 mode titles, and Resume / X unpause cleanly',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        await harness.openMenu(tester);
        expect(harness.menuModalFinder, findsOneWidget);
        expect(vm.isPaused, isTrue);

        for (final mode in GameMode.values) {
          expect(harness.modeCardFinder(mode), findsOneWidget);
        }

        await tester.tap(find.text('Resume'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(harness.menuModalFinder, findsNothing);
        expect(vm.isPaused, isFalse);

        await harness.openMenu(tester);
        expect(harness.menuModalFinder, findsOneWidget);
        expect(vm.isPaused, isTrue);

        await harness.closeMenu(tester);
        expect(harness.menuModalFinder, findsNothing);
        expect(vm.isPaused, isFalse);
      },
    );

    testWidgets(
      'T1-FA7-02: Restart in MenuModal resets score to 0, closes modal, and resets board cleanly',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        final move = harness.findAnyValidMove();
        expect(move, isNotNull);
        await harness.swipeCells(tester, move!.a, move.b);
        await harness.settleBoard(tester);
        expect(vm.engine.score, greaterThan(0));

        await harness.openMenu(tester);
        await harness.restartFromMenu(tester);
        await harness.pumpRealTime(tester, const Duration(milliseconds: 80));

        expect(harness.menuModalFinder, findsNothing);
        expect(vm.isPaused, isFalse);
        expect(vm.engine.score, 0);
        expect(vm.displayedScore, 0.0);
        expect(find.text('0 / 2500'), findsOneWidget);
        expect(BoardGenerator.findAllValidMoves(vm.engine.grid), isNotEmpty);
      },
    );

    testWidgets(
      'T1-FA7-03: toggling SFX & Ambient switches in MenuModal updates Switch UI immediately, syncs audio, and persists settings',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        await harness.mountApp(tester);

        await harness.openMenu(tester);
        harness.audioChannel.clearLogs();
        harness.storageChannel.clearLogs();

        expect(
          tester
              .widget<GleamTactileSwitch>(
                harness.switchInsideTileFinder('Crystal Sound Effects'),
              )
              .value,
          isTrue,
        );
        expect(
          tester
              .widget<GleamTactileSwitch>(
                harness.switchInsideTileFinder('Ambient Soundscape'),
              )
              .value,
          isFalse,
        );

        await tester.tap(harness.switchTileFinder('Crystal Sound Effects'));
        await tester.pump(const Duration(milliseconds: 40));

        // Honest requirement (BUG-1): Switch widget inside open MenuModal must flip immediately.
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
        final lastAudio = harness.audioChannel.setConfigCalls.last;
        expect(lastAudio.sfxEnabled, isFalse);
        expect(lastAudio.ambientEnabled, isTrue);

        final persistedRaw = harness.storageChannel.store['player_settings_v1'];
        expect(persistedRaw, isNotNull);
        final decoded = jsonDecode(persistedRaw!) as Map<String, dynamic>;
        expect(decoded['sfxEnabled'], isFalse);
        expect(decoded['ambientEnabled'], isTrue);
      },
    );

    testWidgets(
      'T1-FA7-04: Classic deadlock GameOverModal shows NO MORE MOVES, NEW HIGH SCORE!, stats, and Play Again resets to STG 1',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        final vm = await harness.mountApp(tester);

        // Drive a Classic match that leaves a deadlock board (retry if random refill creates a move).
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
        expect(vm.engine.gameOverReason, GameOverReason.noMoreMoves);
        expect(vm.engine.score, greaterThan(0));

        expect(harness.gameOverModalFinder, findsOneWidget);
        expect(find.text('NO MORE MOVES'), findsOneWidget);
        expect(find.text('NEW HIGH SCORE!'), findsOneWidget);
        expect(
          find.descendant(
            of: harness.gameOverModalFinder,
            matching: find.text('${vm.engine.score}'),
          ),
          findsOneWidget,
        );
        expect(find.text('Best: ${vm.engine.score}'), findsOneWidget);
        expect(find.text('Stage: ${vm.engine.stage}'), findsOneWidget);

        await tester.tap(find.text('Play Again'));
        await tester.pump(const Duration(milliseconds: 40));

        expect(harness.gameOverModalFinder, findsNothing);
        expect(vm.engine.isGameOver, isFalse);
        expect(vm.engine.score, 0);
        expect(find.text('STG 1'), findsOneWidget);
      },
    );

    testWidgets(
      'T1-FA7-05: GameScreen renders cleanly at portrait (360x780) and wide landscape (1024x600) with centered board and non-overlapping HUD',
      (WidgetTester tester) async {
        final harness = PrismE2EHarness();
        await harness.mountApp(
          tester,
          viewportSize: const Size(360, 780),
        );

        expect(tester.takeException(), isNull);
        final portraitBoard = harness.boardRect(tester);
        final portraitHud = tester.getRect(harness.hudFinder);
        expect(portraitBoard.width, greaterThan(0));
        expect(portraitHud.bottom, lessThanOrEqualTo(portraitBoard.top + 1.0));
        expect((portraitBoard.center.dx - 180.0).abs(), lessThanOrEqualTo(1.0));

        // Resize to wide landscape 1024x600.
        tester.view.physicalSize = const Size(1024, 600);
        await tester.pump(const Duration(milliseconds: 40));
        await tester.pump(const Duration(milliseconds: 40));

        expect(tester.takeException(), isNull);
        final landscapeBoard = harness.boardRect(tester);
        final landscapeHud = tester.getRect(harness.hudFinder);
        expect(landscapeBoard.width, greaterThan(0));
        expect(landscapeHud.right, lessThanOrEqualTo(landscapeBoard.left));
        expect(
          (landscapeBoard.center.dx - math.max(0.0, 1024.0 / 2)).abs(),
          lessThanOrEqualTo(1.0),
        );
      },
    );
  });
}
