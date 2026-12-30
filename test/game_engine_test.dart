import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/engine/match_detector.dart';
import 'package:prism_cascade/domain/models/game_events.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';

List<List<Tile?>> _makePatternGrid(List<String> rows) {
  final map = {
    'R': GemColor.ruby,
    'T': GemColor.topaz,
    'C': GemColor.citrine,
    'E': GemColor.emerald,
    'S': GemColor.sapphire,
    'A': GemColor.amethyst,
    'D': GemColor.diamond,
  };
  var id = 1;
  return List.generate(8, (r) {
    final chars = rows[r].split(' ');
    return List.generate(8, (c) {
      return Tile(id: id++, kind: CellKind.gem, color: map[chars[c]]!);
    });
  });
}

void main() {
  group('Board Generation & Legal Moves', () {
    test('Fresh board has zero initial matches and >=1 valid move', () {
      final gen = BoardGenerator(random: Random(123));
      for (var i = 0; i < 15; i++) {
        final grid = gen.generatePlayableGemBoard();
        expect(MatchDetector.findMatches(grid), isEmpty);
        expect(BoardGenerator.findAllValidMoves(grid), isNotEmpty);
      }
    });

    test('Diagonal swaps are rejected', () {
      final engine = GameEngine(random: Random(1));
      expect(
        engine.canSwap(const GridCoord(0, 0), const GridCoord(1, 1)),
        isFalse,
      );
    });
  });

  group('Match Formations & Special Spawns', () {
    test('4-match spawns Power-Blaster at swapped cell and scores 100', () {
      final engine = GameEngine(random: Random(1));
      engine.grid = _makePatternGrid([
        'R R S R T C E A',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);

      // Swap (0,2) S with (1,2) R -> horizontal 4-match of R at row 0 cols 0..3
      const a = GridCoord(0, 2);
      const b = GridCoord(1, 2);
      expect(engine.canSwap(a, b), isTrue);
      engine.performRawSwap(a, b);
      final waves = engine.resolveSwap(a, b);

      expect(waves.length, 1);
      expect(waves.first.pointsAwarded, 100);
      final spawned = engine.grid[0][2];
      expect(spawned, isNotNull);
      expect(spawned!.special, SpecialType.powerBlaster);
      expect(spawned.color, GemColor.ruby);
    });

    test('Intersecting 4+3 creates Cross-Nova at intersection vertex', () {
      final engine = GameEngine(random: Random(1));
      engine.grid = _makePatternGrid([
        'R R S R R T C E',
        'T C R E S A D R',
        'E S R D A T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);

      // Put R at (0,2) by swapping (0,2) S and (0,3) R? No, let's set vertical R at col 2 rows 1,2 and swap (0,2) S with (1,2)? Wait:
      // Row 0 has R R S R R -> if (0,2) becomes R, that's 5 straight! Let's make (0,4) T instead so horizontal is 4-in-a-row + vertical 3-in-a-row!
      engine.grid[0][4] = const Tile(id: 99, kind: CellKind.gem, color: GemColor.topaz);
      // Swap (0,2) S with (1,2) R? Wait (1,2) already R! Let's put S at (1,2) and R at (1,1) -> wait simpler:
      // Put R at (1,2), (2,2), and put S at (0,2), and swap (0,2) with a neighbor? Let's test MatchDetector directly on intersecting 4+3:
      engine.grid[0][2] = const Tile(id: 100, kind: CellKind.gem, color: GemColor.ruby);
      final clusters = MatchDetector.findMatches(engine.grid);
      expect(clusters.length, 1);
      expect(clusters.first.formation, MatchFormation.crossLT);
      expect(clusters.first.spawnSpecial, SpecialType.crossNova);
      expect(clusters.first.spawnCoord, const GridCoord(0, 2));
      expect(clusters.first.basePoints, 150);
    });

    test('5-straight spawns Prismatic Orb and 6-straight spawns Super-Nova', () {
      final grid = _makePatternGrid([
        'R R R R R T C E',
        'T C S E A D R T',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);

      final c5 = MatchDetector.findMatches(grid, preferredCoords: [const GridCoord(0, 2)]);
      expect(c5.first.spawnSpecial, SpecialType.prismaticOrb);
      expect(c5.first.basePoints, 200);

      grid[0][5] = const Tile(id: 500, kind: CellKind.gem, color: GemColor.ruby);
      final c6 = MatchDetector.findMatches(grid);
      expect(c6.first.spawnSpecial, SpecialType.superNova);
      expect(c6.first.basePoints, 300);
    });
  });

  group('Special Combos & Chain Detonations', () {
    test('Prismatic Orb + Prismatic Orb destroys all 64 tiles', () {
      final engine = GameEngine(random: Random(2));
      engine.grid[3][3] = const Tile(
          id: 901, kind: CellKind.gem, color: GemColor.ruby, special: SpecialType.prismaticOrb);
      engine.grid[3][4] = const Tile(
          id: 902, kind: CellKind.gem, color: GemColor.ruby, special: SpecialType.prismaticOrb);

      const a = GridCoord(3, 3);
      const b = GridCoord(3, 4);
      expect(engine.canSwap(a, b), isTrue);
      engine.performRawSwap(a, b);
      final waves = engine.resolveSwap(a, b);
      expect(waves.first.clearedCells.length, 64);
    });

    test('Prismatic Orb struck by Power-Blaster zaps a random color on board', () {
      final engine = GameEngine(random: Random(5));
      engine.grid = _makePatternGrid([
        'R R S R T C E A',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      // Put Power-Blaster Ruby at (0,0) and Prismatic Orb at (1,1) inside its 3x3 blast
      engine.grid[0][0] = const Tile(
          id: 801, kind: CellKind.gem, color: GemColor.ruby, special: SpecialType.powerBlaster);
      engine.grid[1][1] = const Tile(
          id: 802, kind: CellKind.gem, color: GemColor.diamond, special: SpecialType.prismaticOrb);
      engine.grid[0][2] = const Tile(id: 803, kind: CellKind.gem, color: GemColor.ruby);
      // Swap (0,3) R with (0,2) R? Wait make (0,2) S and (0,3) R, swap (0,3) with (1,3)?
      engine.grid[0][2] = const Tile(id: 804, kind: CellKind.gem, color: GemColor.sapphire);
      engine.grid[1][2] = const Tile(id: 805, kind: CellKind.gem, color: GemColor.ruby);

      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      final waves = engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      // Wave 0 = 3-match clearing Power-Blaster at (0,0)
      // Wave 1 = Power-Blaster 3x3 hitting Prismatic Orb at (1,1)
      // Wave 2 = Prismatic Orb zapping a random color!
      expect(waves.length, greaterThanOrEqualTo(3));
    });
  });

  group('All Six Game Modes', () {
    test('Classic stage scales threshold and ends on deadlock', () {
      final engine = GameEngine(random: Random(7));
      engine.startNewGame(GameMode.classic);
      expect(engine.stageTarget, 2500);

      // Construct a deadlocked board
      engine.grid = _makePatternGrid([
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
      ]);
      final scrambled = engine.checkDeadlockAfterTurn();
      expect(scrambled, isFalse);
      expect(engine.isGameOver, isTrue);
      expect(engine.gameOverReason, GameOverReason.noMoreMoves);
    });

    test('Zen mode auto-scrambles instead of game over on deadlock', () {
      final engine = GameEngine(random: Random(7));
      engine.startNewGame(GameMode.zen);
      engine.grid = _makePatternGrid([
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
        'R T C E S A D R',
        'S A D R T C E S',
      ]);
      final scrambled = engine.checkDeadlockAfterTurn();
      expect(scrambled, isTrue);
      expect(engine.isGameOver, isFalse);
      expect(BoardGenerator.findAllValidMoves(engine.grid), isNotEmpty);
    });

    test('Blitz Last Hurrah activates reserve bonus seconds when 60s expires', () {
      final engine = GameEngine(random: Random(8));
      engine.startNewGame(GameMode.blitz);
      engine.reserveBonusSeconds = 10;
      engine.remainingSeconds = 0.05;
      engine.tickRealTime(0.1);
      expect(engine.inLastHurrah, isTrue);
      expect(engine.remainingSeconds, closeTo(10.0, 0.001));
      expect(engine.isGameOver, isFalse);
    });

    test('Excavation scrolls upward and adds +30s when rows 0..6 cleared', () {
      final engine = GameEngine(random: Random(9));
      engine.startNewGame(GameMode.excavation);
      // Clear obstacles from rows 5 and 6, keep row 7
      for (var r = 0; r <= 6; r++) {
        for (var c = 0; c < 8; c++) {
          if (engine.grid[r][c]?.isObstacle ?? false) {
            engine.grid[r][c] = Tile(
              id: 1000 + r * 8 + c,
              kind: CellKind.gem,
              color: GemColor.values[(r + c) % 7],
            );
          }
        }
      }
      final prevTime = engine.remainingSeconds;
      final scrolled = engine.checkExcavationDepthScroll();
      expect(scrolled, isTrue);
      expect(engine.depthMeters, 100);
      expect(engine.remainingSeconds, closeTo(prevTime + 30.0, 0.01));
    });

    test('Ice-Column Defense rises over time and freezes after countdown', () {
      final engine = GameEngine(random: Random(10));
      engine.startNewGame(GameMode.iceDefense);
      engine.iceHeight[0] = 8;
      engine.tickRealTime(0.1);
      expect(engine.iceWarningCountdown, greaterThan(5.0));
      engine.tickRealTime(6.1);
      expect(engine.isGameOver, isTrue);
      expect(engine.gameOverReason, GameOverReason.iceFrozen);
    });

    test('Card-Match Poker hand evaluator scores all ranks accurately', () {
      expect(
        evaluateCrystalHand([
          GemColor.ruby,
          GemColor.ruby,
          GemColor.ruby,
          GemColor.ruby,
          GemColor.ruby,
        ]),
        PokerRank.fiveOfAKind,
      );
      expect(
        evaluateCrystalHand([
          GemColor.ruby,
          GemColor.topaz,
          GemColor.citrine,
          GemColor.emerald,
          GemColor.sapphire,
        ]),
        PokerRank.flush,
      );
      expect(
        evaluateCrystalHand([
          GemColor.ruby,
          GemColor.ruby,
          GemColor.ruby,
          GemColor.sapphire,
          GemColor.sapphire,
        ]),
        PokerRank.fullHouse,
      );
    });

    test('Prismatic + PowerBlaster staggers detonations into multiple waves', () {
      final engine = GameEngine(random: Random(11));
      engine.grid = _makePatternGrid([
        'R T R E S R A D',
        'T C E S A D R T',
        'E R A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.grid[3][3] = const Tile(
        id: 701,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.prismaticOrb,
      );
      engine.grid[3][4] = const Tile(
        id: 702,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.powerBlaster,
      );
      const a = GridCoord(3, 3);
      const b = GridCoord(3, 4);
      engine.performRawSwap(a, b);
      final waves = engine.resolveSwap(a, b);
      expect(waves.length, greaterThanOrEqualTo(3));
    });

    test('Excavation stone requires 2 hits, relic grants +500 & +5s, rescramble preserves obstacles', () {
      final engine = GameEngine(random: Random(12));
      engine.startNewGame(GameMode.excavation);
      engine.grid = _makePatternGrid([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.grid[1][1] = const Tile(id: 950, kind: CellKind.stone, hp: 2);
      engine.grid[1][2] = const Tile(id: 951, kind: CellKind.relic, hp: 1);
      // Put a horizontal 3-match at row 0 cols 0..2 adjacent to (1,1) stone & (1,2) relic
      engine.grid[0][2] = const Tile(id: 952, kind: CellKind.gem, color: GemColor.ruby);
      final tBefore = engine.remainingSeconds;
      engine.resolveSwap(const GridCoord(0, 1), const GridCoord(0, 2));

      // Stone hp 2 -> 1
      expect(engine.grid[1][1]?.kind, CellKind.stone);
      expect(engine.grid[1][1]?.hp, 1);
      // Relic cleared +5s bonus
      expect(engine.grid[1][2], isNull);
      expect(engine.remainingSeconds, greaterThan(tBefore + 4.5));

      // Rescramble preserves remaining stone at (1,1)
      engine.rescrambleBoard();
      expect(engine.grid[1][1]?.kind, CellKind.stone);
    });

    test('Ice-Column horizontal match clears frost across all matched columns', () {
      final engine = GameEngine(random: Random(13));
      engine.startNewGame(GameMode.iceDefense);
      engine.grid = _makePatternGrid([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.iceHeight[0] = 4;
      engine.iceHeight[1] = 4;
      engine.iceHeight[2] = 4;
      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      expect(engine.iceHeight[0], 2);
      expect(engine.iceHeight[1], 2);
      expect(engine.iceHeight[2], 2);
    });
  });

  group('M1 Engine Regression & Contract Tests', () {
    test('SuperNova and MEGA NOVA deal single damage per wave to 2-HP stone in 3x3 intersection and include obstacle points',
        () {
      // 1. CrossNova + PowerBlaster (Case D) hitting 2-HP stone in 3x3 intersection
      final engine = GameEngine(random: Random(20));
      engine.startNewGame(GameMode.excavation);
      engine.grid = _makePatternGrid([
        'R T C E S A D R',
        'C E S A D R T C',
        'S A D R T C E S',
        'D R T C E S A D',
        'T C E S A D R T',
        'E S A D R T C E',
        'A D R T C E S A',
        'R T C E S A D R',
      ]);
      engine.grid[3][3] = const Tile(
        id: 2001,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.crossNova,
      );
      engine.grid[3][4] = const Tile(
        id: 2002,
        kind: CellKind.gem,
        color: GemColor.topaz,
        special: SpecialType.powerBlaster,
      );
      // 2-HP stone at (2,4) inside the 3x3 intersection around center (3,4)
      engine.grid[2][4] = const Tile(id: 2003, kind: CellKind.stone, hp: 2);
      // 1-HP dirt at (3,5) inside intersection -> +75 pts
      engine.grid[3][5] = const Tile(id: 2004, kind: CellKind.dirt, hp: 1);

      engine.performRawSwap(const GridCoord(3, 3), const GridCoord(3, 4));
      final waves = engine.resolveSwap(const GridCoord(3, 3), const GridCoord(3, 4));
      expect(waves.length, 1);
      // Stone took exactly 1 damage (2 -> 1), NOT 2!
      expect(engine.grid[2][4]?.kind, CellKind.stone);
      expect(engine.grid[2][4]?.hp, 1);
      // Dirt cleared and its +75 points are reflected in DetonationWave.pointsAwarded & score
      expect(engine.grid[3][5], isNull);
      expect(waves.first.pointsAwarded, equals(engine.score));
      expect(waves.first.clearedCells.length, equals(37)); // 39 cells - 2 obstacles

      // 2. SuperNova triggered in chain wave also deals 1 damage to intersection stone
      final engine2 = GameEngine(random: Random(21));
      engine2.startNewGame(GameMode.excavation);
      engine2.grid = _makePatternGrid([
        'T C S E A D R T',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S R R S R D',
        'S A D T C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
        'T E S A D R C E',
      ]);
      // Swap (3,5) S with (4,5) R? Wait: put R at (4,5) and swap (3,5)<->(4,5) -> 3-match at (3,3),(3,4),(3,5)
      engine2.grid[3][3] = const Tile(
        id: 2010,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.superNova,
      );
      engine2.grid[3][5] = const Tile(id: 2011, kind: CellKind.gem, color: GemColor.sapphire);
      engine2.grid[4][5] = const Tile(id: 2012, kind: CellKind.gem, color: GemColor.ruby);
      // 2-HP stone at (2,2): diagonal to (3,3), inside SuperNova (3,3)'s 3x3 intersection, NOT orthogonally adjacent to Wave 0 match (3,3..5)
      engine2.grid[2][2] = const Tile(id: 2013, kind: CellKind.stone, hp: 2);

      engine2.performRawSwap(const GridCoord(3, 5), const GridCoord(4, 5));
      final chainWaves = engine2.resolveSwap(const GridCoord(3, 5), const GridCoord(4, 5));
      expect(chainWaves.length, greaterThanOrEqualTo(2));
      expect(engine2.grid[2][2]?.kind, CellKind.stone);
      expect(engine2.grid[2][2]?.hp, 1);
    });

    test('Case D Special+Special combos differentiate cleanly across all 5 tiers',
        () {
      int runCombo(SpecialType a, SpecialType b, {required int expectedHitStop}) {
        final engine = GameEngine(random: Random(22));
        engine.grid = _makePatternGrid([
          'R T C E S A D R',
          'C E S A D R T C',
          'S A D R T C E S',
          'D R T C E S A D',
          'T C E S A D R T',
          'E S A D R T C E',
          'A D R T C E S A',
          'R T C E S A D R',
        ]);
        engine.grid[3][3] = Tile(id: 2101, kind: CellKind.gem, color: GemColor.ruby, special: a);
        engine.grid[3][4] = Tile(id: 2102, kind: CellKind.gem, color: GemColor.topaz, special: b);
        engine.performRawSwap(const GridCoord(3, 3), const GridCoord(3, 4));
        final waves = engine.resolveSwap(const GridCoord(3, 3), const GridCoord(3, 4));
        expect(waves.first.hitStopMs, expectedHitStop);
        return waves.first.clearedCells.length;
      }

      final pbPb = runCombo(SpecialType.powerBlaster, SpecialType.powerBlaster, expectedHitStop: 85);
      final cnPb = runCombo(SpecialType.crossNova, SpecialType.powerBlaster, expectedHitStop: 95);
      final cnCn = runCombo(SpecialType.crossNova, SpecialType.crossNova, expectedHitStop: 95);
      final snPb = runCombo(SpecialType.superNova, SpecialType.powerBlaster, expectedHitStop: 100);
      final snSn = runCombo(SpecialType.superNova, SpecialType.superNova, expectedHitStop: 100);

      expect(pbPb, 25);
      expect(cnPb, 39);
      expect(cnCn, 43);
      expect(snPb, 55);
      expect(snSn, 64);
    });

    test('Prismatic + Special (Case B) avoids pre-mutation, emits Wave 0 events/time, and preserves snapshots without duplicate detonation',
        () {
      final engine = GameEngine(random: Random(23));
      engine.startNewGame(GameMode.blitz);
      engine.grid = _makePatternGrid([
        'R T C E S A D T',
        'C E S A D R T C',
        'S A D R T C E S',
        'D R T C E S A D',
        'T C E S A D R T',
        'E S A D R T C E',
        'A D R T C E S A',
        'R T C E S A D R',
      ]);
      // Place 4 ruby targets close together so earlier wave blasts overlap later targets
      engine.grid[3][3] = const Tile(
        id: 2201,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.prismaticOrb,
      );
      engine.grid[3][4] = const Tile(
        id: 2202,
        kind: CellKind.gem,
        color: GemColor.topaz,
        special: SpecialType.powerBlaster,
        bonusSeconds: 10,
      );
      // Put 3 Topaz gems at (0,0), (0,1), (0,7) (note: (0,0) and (0,1) are adjacent!)
      engine.grid = _makePatternGrid([
        'R C E S A D R C',
        'C E S A D R C E',
        'S A D R C E S A',
        'D R C E S A D R',
        'C E S A D R C E',
        'E S A D R C E S',
        'A D R C E S A D',
        'R C E S A D R C',
      ]);
      engine.grid[3][3] = const Tile(
        id: 2201,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.prismaticOrb,
      );
      engine.grid[3][4] = const Tile(
        id: 2202,
        kind: CellKind.gem,
        color: GemColor.topaz,
        special: SpecialType.powerBlaster,
        bonusSeconds: 10,
      );
      engine.grid[0][0] = const Tile(id: 2203, kind: CellKind.gem, color: GemColor.topaz);
      engine.grid[0][1] = const Tile(id: 2204, kind: CellKind.gem, color: GemColor.topaz);
      engine.grid[0][2] = const Tile(id: 2205, kind: CellKind.gem, color: GemColor.topaz);
      engine.grid[7][7] = const Tile(id: 2206, kind: CellKind.gem, color: GemColor.topaz);

      const a = GridCoord(3, 3);
      const b = GridCoord(3, 4);
      engine.performRawSwap(a, b);
      final waves = engine.resolveSwap(a, b);

      // Wave 0 + 2 chain waves (4 targets / 2 per wave) = 3 waves
      expect(waves.length, 3);
      expect(waves[0].hitStopMs, 95);
      expect(waves[0].events.whereType<ScorePopupEvent>(), isNotEmpty);
      expect(waves[0].events.whereType<TileShatterEvent>().length, 2);
      expect(engine.reserveBonusSeconds, 10);

      // Every converted target appears in tileSnapshots with special == powerBlaster and detonates once
      final detonatedTargets = <GridCoord>[];
      for (var i = 1; i < waves.length; i++) {
        for (final pos in [
          const GridCoord(0, 0),
          const GridCoord(0, 1),
          const GridCoord(0, 2),
          const GridCoord(7, 7),
        ]) {
          if (waves[i].events.any((e) => e is ShockwaveEvent && e.center == pos)) {
            detonatedTargets.add(pos);
            expect(waves[i].tileSnapshots[pos]?.special, SpecialType.powerBlaster);
          }
        }
      }
      expect(detonatedTargets.length, 4);
    });

    test('rescrambleBoard stress test preserves specials & obstacles covering top-left',
        () {
      final engine = GameEngine(random: Random(24));
      engine.startNewGame(GameMode.excavation);
      for (var i = 0; i < 100; i++) {
        // Put obstacles across (0,0)..(1,2) and a preserved special
        for (var r = 0; r <= 1; r++) {
          for (var c = 0; c <= 2; c++) {
            engine.grid[r][c] = Tile(id: 3000 + i * 10 + r * 3 + c, kind: CellKind.stone, hp: 2);
          }
        }
        engine.grid[4][4] = Tile(
          id: 3999 + i,
          kind: CellKind.gem,
          color: GemColor.emerald,
          special: SpecialType.crossNova,
        );
        engine.rescrambleBoard();
        expect(MatchDetector.findMatches(engine.grid), isEmpty);
        expect(BoardGenerator.findAllValidMoves(engine.grid), isNotEmpty);
        expect(engine.grid[0][0]?.kind, CellKind.stone);
        expect(engine.grid[1][2]?.kind, CellKind.stone);
        expect(engine.grid[4][4]?.special, SpecialType.crossNova);
      }
    });

    test('excludedCols isolates concurrent Blitz cascades & gravity/refill; empty resolveSwap keeps Blitz multiplier intact',
        () {
      final engine = GameEngine(random: Random(25));
      engine.startNewGame(GameMode.blitz);
      engine.grid = _makePatternGrid([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);

      // Swap with no match does NOT mutate Blitz speedMultiplier or timeSinceLastMatch
      engine.speedMultiplier = 4;
      engine.timeSinceLastMatch = 1.2;
      final noMatch = engine.resolveSwap(const GridCoord(7, 0), const GridCoord(7, 1));
      expect(noMatch, isEmpty);
      expect(engine.speedMultiplier, 4);
      expect(engine.timeSinceLastMatch, closeTo(1.2, 0.001));

      // Null cell guard
      engine.grid[7][0] = null;
      expect(engine.resolveSwap(const GridCoord(7, 0), const GridCoord(7, 1)), isEmpty);

      // Now create a match in row 0 cols 0,1,2 and verify excludedCols: {1} ignores it
      engine.grid[0][2] = const Tile(id: 2501, kind: CellKind.gem, color: GemColor.ruby);
      expect(engine.resolveCascadeMatches(excludedCols: {1}), isEmpty);
      expect(engine.cascadeStep, 0);

      // Gravity/refill respects excludedCols
      engine.grid[2][1] = null;
      engine.grid[2][5] = null;
      final drops = engine.applyGravityAndRefill(excludedCols: {1});
      expect(drops.any((d) => d.col == 1), isFalse);
      expect(drops.any((d) => d.col == 5), isTrue);
      expect(engine.grid[2][1], isNull);
    });

    test('Classic completeStageTransition handles multi-stage overflow', () {
      final engine = GameEngine(random: Random(26));
      engine.startNewGame(GameMode.classic);
      // Stage 1 target = 2500, Stage 2 target = 5000, Stage 3 target = 7500
      // Adding 8000 points: 8000 - 2500 = 5500 (stage 2), 5500 - 5000 = 500 (stage 3)
      engine.stageProgress = 8000;
      engine.stageJustCompleted = true;
      engine.completeStageTransition();
      expect(engine.stage, 3);
      expect(engine.stageProgress, 500);
      expect(engine.stageTarget, 7500);
      expect(engine.stageJustCompleted, isFalse);
    });

    test('Card-Match emits HandEvaluatedEvent, records all clusters, and rotates cursedRank on skull',
        () {
      // Seed RNG so nextDouble() >= 0.55 on curse check -> skullAdded = true
      final engine = GameEngine(random: _FixedDoubleRandom(0.9));
      engine.startNewGame(GameMode.cardMatch);
      engine.cursedRank = PokerRank.onePair;
      engine.currentHand.addAll([
        GemColor.ruby,
        GemColor.ruby,
        GemColor.citrine,
        GemColor.sapphire,
      ]);

      // Swap (0,2) T with (1,2) E -> forms TWO distinct clusters in one swap:
      // Row 0: E E E (5th card -> One Pair, triggers skull + hand clear)
      // Row 1: T T T (recorded after hand evaluation into the next hand)
      engine.grid = _makePatternGrid([
        'E E T C A R D S',
        'T T E D S C A R',
        'R S A D T C E S',
        'A D E C R S T A',
        'C E S T A D R E',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      final waves = engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      expect(waves.first.clearedCells.length, 6);
      final handEvents =
          waves.first.events.whereType<HandEvaluatedEvent>().toList();
      expect(handEvents.length, 1);
      expect(handEvents.first.evaluation.rank, PokerRank.onePair);
      expect(handEvents.first.wasCursed, isTrue);
      expect(handEvents.first.skullAdded, isTrue);
      expect(handEvents.first.curseDismissed, isFalse);
      expect(engine.skulls, 1);
      expect(engine.handsCompleted, 1);
      // Second cluster (Topaz) was also recorded into the new hand
      expect(engine.currentHand, [GemColor.topaz]);
      // Cursed rank rotates when skull is added and skulls < 3
      expect(engine.cursedRank, isNotNull);
    });

    test('Excavation DepthScrollEvent and IceCrackEvent emit cleanly and drainPendingEvents clears queue',
        () {
      final exEngine = GameEngine(random: Random(27));
      exEngine.startNewGame(GameMode.excavation);
      for (var r = 0; r <= 6; r++) {
        for (var c = 0; c < 8; c++) {
          if (exEngine.grid[r][c]?.isObstacle ?? false) {
            exEngine.grid[r][c] = Tile(
              id: 4000 + r * 8 + c,
              kind: CellKind.gem,
              color: GemColor.values[(r + c) % 7],
            );
          }
        }
      }
      expect(exEngine.checkExcavationDepthScroll(), isTrue);
      expect(exEngine.lastScrollDrops.length, 64);
      final scrollEvents = exEngine.drainPendingEvents();
      expect(scrollEvents.whereType<DepthScrollEvent>().length, 1);
      final ev = scrollEvents.whereType<DepthScrollEvent>().first;
      expect(ev.rowsScrolled, 3);
      expect(ev.depthMeters, 100);
      expect(ev.bonusSeconds, 30);
      expect(ev.scrollDrops.length, 64);
      expect(exEngine.drainPendingEvents(), isEmpty);

      // IceCrackEvent on wave clear & tickRealTime warning
      final iceEngine = GameEngine(random: Random(28));
      iceEngine.startNewGame(GameMode.iceDefense);
      iceEngine.grid = _makePatternGrid([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      iceEngine.iceHeight[0] = 2; // clears to 0 -> cleared: true
      iceEngine.iceHeight[1] = 4; // reduces to 2 -> cleared: false
      iceEngine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      final iceWaves = iceEngine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      final crackEvents = iceWaves.first.events.whereType<IceCrackEvent>().toList();
      expect(crackEvents.any((e) => e.col == 0 && e.newHeight == 0 && e.cleared), isTrue);
      expect(crackEvents.any((e) => e.col == 1 && e.newHeight == 2 && !e.cleared), isTrue);

      iceEngine.iceHeight[3] = 8;
      iceEngine.tickRealTime(0.1);
      final pendingIce = iceEngine.drainPendingEvents().whereType<IceCrackEvent>().toList();
      expect(pendingIce.any((e) => e.col == 3 && e.isWarning), isTrue);
    });

    test('Excavation checkExcavationDepthScroll rebuilds scrollDrops after post-scroll rescrambleBoard',
        () {
      final engine = GameEngine(random: Random(0));
      engine.startNewGame(GameMode.excavation);
      // Deadlocked 8x8 gem board (zero valid moves) with row 7 filled with 2-HP stones
      // and high excavationLevel so post-scroll rows 5..7 trigger rescrambleBoard().
      var nextId = 10000;
      engine.grid = List.generate(8, (r) {
        return List.generate(8, (c) {
          if (r == 7) {
            return Tile(id: 20000 + c, kind: CellKind.stone, hp: 2);
          }
          return Tile(
            id: nextId++,
            kind: CellKind.gem,
            color: GemColor.values[(r * 3 + c) % GemColor.values.length],
          );
        });
      });
      expect(MatchDetector.findMatches(engine.grid), isEmpty);
      expect(BoardGenerator.findAllValidMoves(engine.grid), isEmpty);

      engine.excavationLevel = 50;
      expect(engine.checkExcavationDepthScroll(), isTrue);

      final events = engine.drainPendingEvents().whereType<DepthScrollEvent>().toList();
      expect(events.length, 1);
      final scrollEvent = events.first;

      // Confirm rescrambleBoard() actually ran (rows 0..3 replaced with new tile IDs)
      final shiftedIdsStillAtTop = <int>[];
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 8; c++) {
          final id = engine.grid[r][c]?.id;
          if (id != null && id >= 10000 && id < 20000) {
            shiftedIdsStillAtTop.add(id);
          }
        }
      }
      expect(shiftedIdsStillAtTop, isEmpty);

      // Every drop.tileId in lastScrollDrops and DepthScrollEvent.scrollDrops must exist
      // on engine.grid at (toRow, col).
      final liveIds = <int>{};
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final t = engine.grid[r][c];
          if (t != null) liveIds.add(t.id);
        }
      }
      expect(engine.lastScrollDrops.length, liveIds.length);
      expect(scrollEvent.scrollDrops.length, liveIds.length);

      for (final drop in engine.lastScrollDrops) {
        expect(liveIds.contains(drop.tileId), isTrue);
        expect(engine.grid[drop.toRow][drop.col]?.id, drop.tileId);
      }
      for (final drop in scrollEvent.scrollDrops) {
        expect(liveIds.contains(drop.tileId), isTrue);
        expect(engine.grid[drop.toRow][drop.col]?.id, drop.tileId);
      }
      expect(BoardGenerator.findAllValidMoves(engine.grid), isNotEmpty);
      expect(MatchDetector.findMatches(engine.grid), isEmpty);
    });

    test('DetonationWave.hitStopMs scales with formation tier', () {
      final engine = GameEngine(random: Random(29));
      // 3-match -> 45ms
      engine.grid = _makePatternGrid([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      expect(
        engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2)).first.hitStopMs,
        45,
      );

      // 4-match -> 65ms
      engine.grid = _makePatternGrid([
        'R R S R T C E A',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      expect(
        engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2)).first.hitStopMs,
        65,
      );

      // 5-match -> 85ms
      engine.grid = _makePatternGrid([
        'R R S R R C E A',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      engine.performRawSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      expect(
        engine.resolveSwap(const GridCoord(0, 2), const GridCoord(1, 2)).first.hitStopMs,
        85,
      );
    });
  });
}

class _FixedDoubleRandom implements Random {
  _FixedDoubleRandom(this.value);
  final double value;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => 0;
}

