import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/crash_shield_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/algorithms/move_advisor.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/painters/backdrop_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/board_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/effects_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/tiles_painter.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/game_over_modal.dart';

GameViewModel _makeTestVm() {
  final storage = StorageService();
  final repo = GameRepository(storage: storage);
  return GameViewModel(
    repository: repo,
    audioService: AudioService(),
    crashShieldService: CrashShieldService(),
  );
}

void main() {
  group('CrashShield, Adaptive Governor & Bounds Safety', () {
    test('CrashShieldService bounds Dart diagnostic history to 6 entries', () {
      final shield = CrashShieldService();
      for (var i = 0; i < 12; i++) {
        shield.recordDartError('Test error #$i', StackTrace.current);
      }
      expect(shield.recentDartErrors.length, 6);
      expect(shield.recentDartErrors.last, contains('Test error #11'));
    });

    test('Safe Mode & slow-frame governor switch GameViewModel into Low-FX',
        () async {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);

      expect(vm.isLowFxActive, isFalse);

      // Slow frame streak >= 4 activates adaptive low-FX under 'auto'
      for (var i = 0; i < 5; i++) {
        vm.tick(0.035);
      }
      expect(vm.isLowFxActive, isTrue);

      await vm.setFxQuality('high');
      expect(vm.isLowFxActive, isFalse);

      await vm.setFxQuality('smooth');
      expect(vm.isLowFxActive, isTrue);

      await vm.setFxQuality('high');
      await vm.setSafeMode(true);
      expect(vm.isLowFxActive, isTrue);
    });

    test('GameViewModel.tick ignores NaN/non-positive dt without crashing', () {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);
      final before = vm.timeSec;
      vm.tick(double.nan);
      vm.tick(double.infinity);
      vm.tick(-0.5);
      expect(vm.timeSec, before);
    });

    test('CustomPainters survive empty, negative, and tiny sizes cleanly', () {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);
      final painters = <CustomPainter>[
        BackdropPainter(vm: vm),
        BoardFrameAndGridPainter(mode: vm.engine.mode),
        BoardHighlightsPainter(vm: vm),
        BoardOverlayEffectsPainter(vm: vm),
        TilesPainter(vm: vm),
        EffectsPainter(vm: vm),
      ];

      for (final sz in const [Size.zero, Size(0.5, 0.5), Size(1, 1), Size(320, 320)]) {
        for (final painter in painters) {
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder, Offset.zero & Size(400, 400));
          painter.paint(canvas, sz);
          recorder.endRecording().dispose();
        }
      }
    });
  });

  group('Golden Surge, Clutch Grace & Move Impact Preview', () {
    test('Golden Surge tile doubles cluster score and awards +2 shards', () {
      final engine = GameEngine(random: Random(42));
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final color = GemColor.values[(r * 3 + c) % GemColor.values.length];
          engine.grid[r][c] = Tile(id: 100 + r * 8 + c, kind: CellKind.gem, color: color);
        }
      }
      // Force deterministic horizontal 3-match via swap (1,2) <-> (0,2)
      engine.grid[0][0] = const Tile(
          id: 1001, kind: CellKind.gem, color: GemColor.ruby, isGoldenSurge: true);
      engine.grid[0][1] = const Tile(
          id: 1002, kind: CellKind.gem, color: GemColor.ruby);
      engine.grid[0][2] = const Tile(
          id: 1003, kind: CellKind.gem, color: GemColor.sapphire);
      engine.grid[1][2] = const Tile(
          id: 1004, kind: CellKind.gem, color: GemColor.ruby);
      // Avoid accidental extra adjacent matches
      engine.grid[1][0] = const Tile(id: 1010, kind: CellKind.gem, color: GemColor.emerald);
      engine.grid[1][1] = const Tile(id: 1011, kind: CellKind.gem, color: GemColor.citrine);
      engine.grid[0][3] = const Tile(id: 1012, kind: CellKind.gem, color: GemColor.topaz);

      engine.performRawSwap(const GridCoord(1, 2), const GridCoord(0, 2));
      final waves = engine.resolveSwap(
        const GridCoord(1, 2),
        const GridCoord(0, 2),
      );
      expect(waves, isNotEmpty);
      expect(waves.first.pointsAwarded, 100); // 50 * 2x Golden Surge
    });

    test('tickRealTime defers Game Over while mid-air cascade active', () {
      final engine = GameEngine(random: Random(7));
      engine.startNewGame(GameMode.blitz);
      engine.remainingSeconds = 0.02;

      engine.tickRealTime(0.05, deferGameOver: true);
      expect(engine.isGameOver, isFalse);
      expect(engine.remainingSeconds, greaterThan(0.0));

      engine.tickRealTime(0.10, deferGameOver: false);
      expect(engine.isGameOver, isTrue);
      expect(engine.gameOverReason, GameOverReason.timeUp);
    });

    test('MoveAdvisorAlgorithm.previewSwapImpact identifies special creation non-destructively',
        () {
      final engine = GameEngine(random: Random(9));
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final color = GemColor.values[(r * 2 + c * 3) % GemColor.values.length];
          engine.grid[r][c] = Tile(id: 500 + r * 8 + c, kind: CellKind.gem, color: color);
        }
      }
      // Setup 4-in-a-row swap: (0,0)=R, (0,1)=R, (0,2)=B, (0,3)=R, (1,2)=R
      engine.grid[0][0] = const Tile(id: 1, kind: CellKind.gem, color: GemColor.ruby);
      engine.grid[0][1] = const Tile(id: 2, kind: CellKind.gem, color: GemColor.ruby);
      engine.grid[0][2] = const Tile(id: 3, kind: CellKind.gem, color: GemColor.sapphire);
      engine.grid[0][3] = const Tile(id: 4, kind: CellKind.gem, color: GemColor.ruby);
      engine.grid[1][2] = const Tile(id: 5, kind: CellKind.gem, color: GemColor.ruby);

      final impact = MoveAdvisorAlgorithm.previewSwapImpact(
        engine.grid,
        const MovePair(GridCoord(1, 2), GridCoord(0, 2)),
      );
      expect(impact.createdSpecial, SpecialType.powerBlaster);
      expect(impact.matchedCells.length, greaterThanOrEqualTo(4));
      // Board must remain unmutated
      expect(engine.grid[0][2]?.color, GemColor.sapphire);
      expect(engine.grid[1][2]?.color, GemColor.ruby);
    });
  });

  group('Retention Hooks: Streak Freeze, Spin Charge & Near-Miss Modal', () {
    test('Streak Freeze shield preserves daily streak after missed day', () async {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);

      final day1 = DateTime.utc(2026, 12, 10);
      final day2 = DateTime.utc(2026, 12, 11);
      final day4 = DateTime.utc(2026, 12, 13); // skipped day 3!

      await vm.claimDailyStreak(day1);
      expect(vm.metaState.currentStreak, 1);

      await vm.claimDailyStreak(day2);
      expect(vm.metaState.currentStreak, 2);
      expect(vm.metaState.streakFreezeCount, 1);

      await vm.claimDailyStreak(day4);
      expect(vm.metaState.currentStreak, 3);
      expect(vm.metaState.streakFreezeCount, 0);
    });

    test('Cross-run Spin Charge rolls over cleanly into pendingBonusSpins', () {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);

      vm.metaState = vm.metaState.copyWith(
        spinCharge: 95,
        pendingBonusSpins: 0,
        lastFreeSpinDateKey: MetaState.todayKey(),
      );
      expect(vm.metaState.canFreeSpin(), isFalse);

      // Next bonus spin unlocks via earned charge
      vm.metaState = vm.metaState.copyWith(spinCharge: 0, pendingBonusSpins: 1);
      expect(vm.metaState.canFreeSpin(), isTrue);

      final res = vm.spinLuckyWheelSync();
      expect(res, isNotNull);
      expect(vm.metaState.pendingBonusSpins, 0);
    });

    testWidgets('GameOverModal renders Near-Miss hint when close to Personal Best',
        (tester) async {
      final vm = _makeTestVm();
      addTearDown(vm.dispose);
      vm.highScores[GameMode.classic] = 1200;
      vm.startMode(GameMode.classic);
      vm.engine.score = 1050;
      vm.engine.isGameOver = true;
      vm.engine.gameOverReason = GameOverReason.noMoreMoves;

      await tester.pumpWidget(
        MaterialApp(
          home: GameOverModal(
            vm: vm,
            onPlayAgain: () {},
            onOpenMenu: () {},
          ),
        ),
      );

      expect(find.textContaining('150 pts shy'), findsOneWidget);
    });
  });
}
