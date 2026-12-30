import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/algorithms/adaptive_spawner.dart';
import 'package:prism_cascade/domain/algorithms/glint_choreographer.dart';
import 'package:prism_cascade/domain/algorithms/move_advisor.dart';
import 'package:prism_cascade/domain/algorithms/pacing_director.dart';
import 'package:prism_cascade/domain/algorithms/swipe_intent_resolver.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/poker_hand.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';

List<List<Tile?>> _gridFrom(List<String> rows) {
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
  group('MoveAdvisorAlgorithm', () {
    test('Prioritizes 5-match over 3-match when both are available', () {
      final grid = _gridFrom([
        'R R S R R T C E', // swapping (0,2) S with (1,2) R forms 5-in-a-row!
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'E E T E A D T C', // also has 3-match option at bottom
      ]);
      final best = MoveAdvisorAlgorithm.pickBestMove(
        grid,
        mode: GameMode.classic,
      );
      expect(best, isNotNull);
      expect(
        best,
        equals(const MovePair(GridCoord(0, 2), GridCoord(1, 2))),
      );
    });

    test('Prioritizes iced columns in Ice-Column Defense mode', () {
      final grid = _gridFrom([
        'R R S T C E A D', // match at cols 0,1,2
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      final m = MoveAdvisorAlgorithm.scoreMove(
        grid,
        const MovePair(GridCoord(0, 2), GridCoord(1, 2)),
        mode: GameMode.iceDefense,
        iceHeight: [6, 5, 4, 0, 0, 0, 0, 0],
      );
      final mNoIce = MoveAdvisorAlgorithm.scoreMove(
        grid,
        const MovePair(GridCoord(0, 2), GridCoord(1, 2)),
        mode: GameMode.iceDefense,
        iceHeight: const [0, 0, 0, 0, 0, 0, 0, 0],
      );
      expect(m, greaterThan(mNoIce));
    });
  });

  group('AdaptiveSpawnerAlgorithm', () {
    test('Avoids spawning instant 3-in-a-row when preventInstantMatch is true',
        () {
      final grid = _gridFrom([
        'R T C E S A D R',
        'R C E S A D R T',
        'R S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);
      grid[0][0] = null;
      final rng = Random(42);
      var rubySpawns = 0;
      for (var i = 0; i < 40; i++) {
        final chosen = AdaptiveSpawnerAlgorithm.pickBalancedColor(
          grid,
          targetRow: 0,
          col: 0,
          random: rng,
          preventInstantMatch: true,
        );
        if (chosen == GemColor.ruby) rubySpawns++;
      }
      expect(rubySpawns, lessThan(4));
    });
  });

  group('SwipeIntentResolver', () {
    test('Commits cardinal swipe past 25% threshold with preview clamping', () {
      const origin = GridCoord(3, 3);
      final pre = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(6.0, 1.0),
        cellSize: 40.0,
      );
      expect(pre.triggeredTarget, isNull);
      expect(pre.previewOffsetCells.dx, greaterThan(0.0));

      final commit = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(12.0, 2.0),
        cellSize: 40.0,
      );
      expect(commit.triggeredTarget, equals(const GridCoord(3, 4)));
    });

    test('Rejects ambiguous diagonal drags near 45 degrees', () {
      final ambig = SwipeIntentResolver.evaluateDrag(
        origin: const GridCoord(3, 3),
        deltaPx: const Offset(12.0, 11.5),
        cellSize: 40.0,
      );
      expect(ambig.triggeredTarget, isNull);
    });
  });

  group('PacingDirectorAlgorithm & GlintChoreographer', () {
    test('PacingDirector picks fair non-maxed Ice columns and high-skull curses',
        () {
      final tick = PacingDirectorAlgorithm.iceDefenseTick(
        score: 5000,
        accumulator: 9.0,
        iceHeight: [8, 8, 2, 0, 8, 1, 0, 0],
      );
      expect(tick.activeCols, isNotEmpty);
      for (final c in tick.activeCols) {
        expect(tick.activeCols, isNot(contains(0)));
        expect(c, inInclusiveRange(0, 7));
      }

      final rng = Random(1);
      for (var i = 0; i < 15; i++) {
        final curse = PacingDirectorAlgorithm.pickFairCursedRank(
          skulls: 2,
          random: rng,
        );
        expect(curse, isNot(PokerRank.onePair));
      }
    });

    test('GlintChoreographer highlights active hint tiles', () {
      const hint = MovePair(GridCoord(2, 3), GridCoord(2, 4));
      final boost = GlintChoreographer.glintBoostAt(
        2,
        3,
        0.5,
        activeHint: hint,
      );
      expect(boost, greaterThan(0.25));
    });
  });

  group('GameViewModel Ghost Rendering & Dual-Input', () {
    test('Hit-stop preserves tile snapshots for 60ms white flash', () {
      final vm = GameViewModel(
        repository: GameRepository(storage: StorageService()),
        audioService: AudioService(),
      );
      vm.engine.grid = _gridFrom([
        'R R S R T C E A',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'D T C E S R A D',
        'R C E S A D T C',
      ]);

      vm.attemptSwap(const GridCoord(0, 2), const GridCoord(1, 2));
      // Advance through 160ms swap -> enters 60ms hit-stop flash
      vm.tick(0.05);
      vm.tick(0.05);
      vm.tick(0.05);
      vm.tick(0.02);

      expect(vm.activeFlashes, isNotEmpty);
      expect(vm.activeFlashes.first.inHitStop, isTrue);
      expect(vm.activeFlashes.first.waves.first.tileSnapshots, isNotEmpty);
    });
  });

  group('M1 Algorithm Regression Tests', () {
    test('AdaptiveSpawner avoids rightward, split-H, upward, and split-V matches',
        () {
      // Rightward (col+1, col+2) at (0,0): (0,1)=R, (0,2)=R
      // Split-H (col-1, col+1) at (3,3): (3,2)=T, (3,4)=T
      // Upward (row-1, row-2) at (7,0): (5,0)=C, (6,0)=C
      // Split-V (row-1, row+1) at (4,7): (3,7)=E, (5,7)=E
      final grid = _gridFrom([
        'S R R T C E S A',
        'A D E S T C D R',
        'C S A D R T E S',
        'D E T A T S A E',
        'R T C E S A D C',
        'C A D R T E S E',
        'C E S A D R T A',
        'S D A T E C R D',
      ]);

      for (var seed = 0; seed < 50; seed++) {
        final rng = Random(seed);
        grid[0][0] = null;
        expect(
          AdaptiveSpawnerAlgorithm.pickBalancedColor(
            grid,
            targetRow: 0,
            col: 0,
            random: rng,
            preventInstantMatch: true,
          ),
          isNot(GemColor.ruby),
        );

        grid[3][3] = null;
        expect(
          AdaptiveSpawnerAlgorithm.pickBalancedColor(
            grid,
            targetRow: 3,
            col: 3,
            random: rng,
            preventInstantMatch: true,
          ),
          isNot(GemColor.topaz),
        );

        grid[7][0] = null;
        expect(
          AdaptiveSpawnerAlgorithm.pickBalancedColor(
            grid,
            targetRow: 7,
            col: 0,
            random: rng,
            preventInstantMatch: true,
          ),
          isNot(GemColor.citrine),
        );

        grid[4][7] = null;
        expect(
          AdaptiveSpawnerAlgorithm.pickBalancedColor(
            grid,
            targetRow: 4,
            col: 7,
            random: rng,
            preventInstantMatch: true,
          ),
          isNot(GemColor.emerald),
        );
      }
    });

    test('AdaptiveSpawner strictly assigns 0.0 weight to forbidden colors even on 0.0 roll',
        () {
      final grid = _gridFrom([
        'S R R T C E S A',
        'A D E S T C D R',
        'C S A D R T E S',
        'D E T A S R A E',
        'R T C E S A D C',
        'C A D R T E S E',
        'T E S A D R T A',
        'S D A T E C R D',
      ]);
      grid[0][0] = null;

      // Custom Random whose nextDouble() always returns 0.0
      final zeroRng = _ZeroDoubleRandom();
      final chosen = AdaptiveSpawnerAlgorithm.pickBalancedColor(
        grid,
        targetRow: 0,
        col: 0,
        random: zeroRng,
        preventInstantMatch: true,
        validMovesCount: 5,
      );
      expect(chosen, isNot(GemColor.ruby));
    });

    test('AdaptiveSpawner excludes PrismaticOrbs from color-run checks and handles 4-forbidden',
        () {
      final grid = _gridFrom([
        'S R R T C E S A',
        'A D E S T C D R',
        'C S A D R T E S',
        'D E T A S R A E',
        'R T C E S A D C',
        'C A D R T E S E',
        'T E S A D R T A',
        'S D A T E C R D',
      ]);
      // Make (0,1) a PrismaticOrb of color ruby -> (0,0) should NOT forbid ruby
      grid[0][1] = const Tile(
        id: 500,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.prismaticOrb,
      );
      grid[0][0] = null;
      final chosenWithPrismatic = AdaptiveSpawnerAlgorithm.pickBalancedColor(
        grid,
        targetRow: 0,
        col: 0,
        random: _ZeroDoubleRandom(),
        preventInstantMatch: true,
      );
      expect(chosenWithPrismatic, GemColor.ruby);

      // Now forbid 6 colors around (3,3):
      // up(1,2)=R, down(4,5)=T, left(1,2)=C, right(4,5)=E, split-V(2,4)=S, split-H(2,4)=A -> only D is safe!
      grid[1][3] = const Tile(id: 601, kind: CellKind.gem, color: GemColor.ruby);
      grid[2][3] = const Tile(id: 602, kind: CellKind.gem, color: GemColor.ruby);
      grid[4][3] = const Tile(id: 603, kind: CellKind.gem, color: GemColor.topaz);
      grid[5][3] = const Tile(id: 604, kind: CellKind.gem, color: GemColor.topaz);
      grid[3][1] = const Tile(id: 605, kind: CellKind.gem, color: GemColor.citrine);
      grid[3][2] = const Tile(id: 606, kind: CellKind.gem, color: GemColor.citrine);
      grid[3][4] = const Tile(id: 607, kind: CellKind.gem, color: GemColor.emerald);
      grid[3][5] = const Tile(id: 608, kind: CellKind.gem, color: GemColor.emerald);
      // Use a fresh empty center at (3,3) where split checks won't collide with up/down
      // Actually use 6 distinct non-colliding runs at (4,4):
      // upward: (2,4),(3,4)=R; downward: (5,4),(6,4)=T; left: (4,2),(4,3)=C; right: (4,5),(4,6)=E;
      // Wait: split-V uses (3,4) & (5,4), which are R and T (different). What about 2 more colors?
      // A cell only has 6 pair checks: if 6 colors are forbidden, test with 4 forbidden + fallback:
      grid[3][3] = null;
      for (var i = 0; i < 20; i++) {
        final safe = AdaptiveSpawnerAlgorithm.pickBalancedColor(
          grid,
          targetRow: 3,
          col: 3,
          random: Random(i),
          preventInstantMatch: true,
        );
        expect(
          safe,
          isNot(anyOf(
            GemColor.ruby,
            GemColor.topaz,
            GemColor.citrine,
            GemColor.emerald,
          )),
        );
      }
    });

    test('MoveAdvisor scores post-swap specials/time-gems and excludes Prismatic in count',
        () {
      // Base board with two 3-match options:
      // Option A at row 0: swap (0,2) S with (1,2) R -> forms R R R at (0,0..2)
      // Option B at row 7: swap (7,2) E with (6,2) D -> forms D D D at (7,0..2)
      final grid = _gridFrom([
        'R R S T C E A D',
        'T C R E S A D R',
        'E S A D R T C E',
        'A D E C T S R T',
        'C E S T A D E S',
        'S A D R C E T A',
        'T C D E S R A D',
        'D D E C S A T C',
      ]);

      // Put a Blitz +10s bonus gem at (1,2) which swaps INTO the row 0 match!
      grid[1][2] = const Tile(
        id: 700,
        kind: CellKind.gem,
        color: GemColor.ruby,
        bonusSeconds: 10,
      );
      // Put a PowerBlaster at (7,2) (the E gem that swaps OUT of the row 7 match)
      grid[7][2] = const Tile(
        id: 701,
        kind: CellKind.gem,
        color: GemColor.emerald,
        special: SpecialType.powerBlaster,
      );

      const moveIntoBonus = MovePair(GridCoord(0, 2), GridCoord(1, 2));
      const moveOutSpecial = MovePair(GridCoord(7, 2), GridCoord(6, 2));
      const plainRow7 = MovePair(GridCoord(7, 2), GridCoord(6, 2));

      final scoreInto = MoveAdvisorAlgorithm.scoreMove(
        grid,
        moveIntoBonus,
        mode: GameMode.blitz,
      );
      // Make (7,2) plain emerald to compare against phantom bonus
      final scoreWithOutSpecial = MoveAdvisorAlgorithm.scoreMove(
        grid,
        moveOutSpecial,
        mode: GameMode.blitz,
      );
      grid[7][2] = const Tile(id: 701, kind: CellKind.gem, color: GemColor.emerald);
      final scorePlain = MoveAdvisorAlgorithm.scoreMove(
        grid,
        plainRow7,
        mode: GameMode.blitz,
      );

      expect(scoreInto, greaterThan(600.0));
      // Swapping a special OUT of a match into a non-matching cell must NOT receive +380 phantom score
      expect(scoreWithOutSpecial, closeTo(scorePlain, 0.001));
      // Grid must be restored
      expect(grid[0][2]?.color, GemColor.sapphire);
      expect(grid[1][2]?.bonusSeconds, 10);

      // Prismatic + Gem excludes other Prismatic orbs of same color
      grid[3][3] = const Tile(
        id: 702,
        kind: CellKind.gem,
        color: GemColor.ruby,
        special: SpecialType.prismaticOrb,
      );
      grid[3][4] = const Tile(id: 703, kind: CellKind.gem, color: GemColor.sapphire);
      final sCount = [
        for (var r = 0; r < 8; r++)
          for (var c = 0; c < 8; c++)
            if (grid[r][c] != null &&
                grid[r][c]!.isGem &&
                !grid[r][c]!.isPrismatic &&
                grid[r][c]!.color == GemColor.sapphire)
              1,
      ].length;
      // Add an extra PrismaticOrb colored sapphire at (5,5) — must NOT increase score
      final beforePrismaticScore = MoveAdvisorAlgorithm.scoreMove(
        grid,
        const MovePair(GridCoord(3, 3), GridCoord(3, 4)),
        mode: GameMode.classic,
      );
      grid[5][5] = const Tile(
        id: 704,
        kind: CellKind.gem,
        color: GemColor.sapphire,
        special: SpecialType.prismaticOrb,
      );
      final afterPrismaticScore = MoveAdvisorAlgorithm.scoreMove(
        grid,
        const MovePair(GridCoord(3, 3), GridCoord(3, 4)),
        mode: GameMode.classic,
      );
      expect(beforePrismaticScore, equals(1200.0 + sCount * 40.0));
      expect(afterPrismaticScore, equals(beforePrismaticScore));

      // Obstacle guard
      grid[0][0] = const Tile(id: 705, kind: CellKind.stone, hp: 2);
      expect(
        MoveAdvisorAlgorithm.scoreMove(
          grid,
          const MovePair(GridCoord(0, 0), GridCoord(0, 1)),
          mode: GameMode.excavation,
        ),
        -1,
      );
    });

    test('PacingDirector never returns unreachable highCard and can return flush',
        () {
      final seen = <PokerRank>{};
      for (var skulls = 0; skulls <= 1; skulls++) {
        final rng = Random(skulls + 10);
        for (var i = 0; i < 100; i++) {
          final rank = PacingDirectorAlgorithm.pickFairCursedRank(
            skulls: skulls,
            random: rng,
          );
          expect(rank, isNot(PokerRank.highCard));
          seen.add(rank);
        }
      }
      expect(seen, contains(PokerRank.flush));
    });

    test('SwipeIntentResolver supports velocity flick, 45-deg preview tie-break, and DPI floor',
        () {
      const origin = GridCoord(3, 3);

      // Velocity-assisted flick commits below static 25% threshold
      final flick = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(6.5, 0.5),
        cellSize: 40.0,
        velocityPxPerSec: const Offset(600.0, 0.0),
      );
      expect(flick.triggeredTarget, equals(const GridCoord(3, 4)));

      // Opposite or zero velocity at same 6.5px does NOT commit
      final noFlick = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(6.5, 0.5),
        cellSize: 40.0,
        velocityPxPerSec: Offset.zero,
      );
      expect(noFlick.triggeredTarget, isNull);

      final wrongDirFlick = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(6.5, 0.5),
        cellSize: 40.0,
        velocityPxPerSec: const Offset(-600.0, 0.0),
      );
      expect(wrongDirFlick.triggeredTarget, isNull);

      // Exact 45 degrees produces smooth horizontal preview while rejecting ambiguous commit
      final diag45 = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(8.0, 8.0),
        cellSize: 40.0,
      );
      expect(diag45.triggeredTarget, isNull);
      expect(diag45.previewOffsetCells.dx, greaterThan(0.0));
      expect(diag45.previewOffsetCells.dy, equals(0.0));

      // DPI-safe floor (minCommitPx = 7.0) prevents micro-jitter at small cellSize
      final microDrag = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(4.5, 0.0),
        cellSize: 16.0,
      );
      expect(microDrag.triggeredTarget, isNull);

      final pastFloor = SwipeIntentResolver.evaluateDrag(
        origin: origin,
        deltaPx: const Offset(7.5, 0.0),
        cellSize: 16.0,
      );
      expect(pastFloor.triggeredTarget, equals(const GridCoord(3, 4)));
    });
  });
}

class _ZeroDoubleRandom implements Random {
  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.0;

  @override
  int nextInt(int max) => 0;
}
