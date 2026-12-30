import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';

class _InMemoryStorageService extends StorageService {
  final Map<String, String> data = {};

  @override
  Future<String?> getString(String key) async => data[key];

  @override
  Future<bool> setString(String key, String value) async {
    data[key] = value;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.prismcascade/audio'),
      (_) async => null,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.prismcascade/audio'),
      null,
    );
  });

  GameViewModel createVm() {
    final storage = _InMemoryStorageService();
    return GameViewModel(
      repository: GameRepository(storage: storage),
      audioService: AudioService(),
    );
  }

  List<List<Tile?>> deadlockGrid() {
    const rows = [
      'R T C E S A D R',
      'C E S A D R T C',
      'S A D R T C E S',
      'D R T C E S A D',
      'T C E S A D R T',
      'E S A D R T C E',
      'A D R T C E S A',
      'R T C E S A D R',
    ];
    const map = {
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
      final parts = rows[r].split(' ');
      return List.generate(8, (c) {
        return Tile(id: id++, kind: CellKind.gem, color: map[parts[c]]!);
      });
    });
  }

  group('GameViewModel M3 Physics & Input Guards', () {
    test('ignores secondary multi-touch pointer and completes primary drag', () async {
      final vm = createVm();
      await vm.initialize();
      const boardSize = 320.0;
      const cs = boardSize / 8.0;

      // Primary down at (2, 2) with pointerId = 1
      vm.handlePointerDown(
        const Offset(2.5 * cs, 2.5 * cs),
        boardSize,
        pointerId: 1,
      );
      expect(vm.dragOriginCoord, const GridCoord(2, 2));

      // Secondary pointer down at (5, 5) with pointerId = 2 -> ignored
      vm.handlePointerDown(
        const Offset(5.5 * cs, 5.5 * cs),
        boardSize,
        pointerId: 2,
      );
      expect(vm.dragOriginCoord, const GridCoord(2, 2));

      // Secondary pointer up -> ignored
      vm.handlePointerUp(pointerId: 2);
      expect(vm.dragOriginCoord, const GridCoord(2, 2));

      // Primary pointer cancel clears drag without selecting cell
      vm.handlePointerCancel(pointerId: 1);
      expect(vm.dragOriginCoord, isNull);
      expect(vm.selectedCell, isNull);
    });

    test('suppresses accidental tap selection when drag excursion > 0.15 * cellSize', () async {
      final vm = createVm();
      await vm.initialize();
      const boardSize = 320.0;
      const cs = boardSize / 8.0;

      vm.handlePointerDown(const Offset(3.5 * cs, 3.5 * cs), boardSize, pointerId: 1);
      // 45-degree diagonal drag of ~0.28 cells (> 0.15 * cellSize)
      vm.handlePointerMove(
        Offset(3.5 * cs + cs * 0.22, 3.5 * cs + cs * 0.22),
        boardSize,
        pointerId: 1,
      );
      vm.handlePointerUp(pointerId: 1);
      expect(vm.selectedCell, isNull);
      expect(vm.dragOriginCoord, isNull);
    });

    test('blocks pointer input during stageTransitionPause and isPaused', () async {
      final vm = createVm();
      await vm.initialize();
      const boardSize = 320.0;
      const cs = boardSize / 8.0;

      vm.stageTransitionPause = 0.5;
      vm.handlePointerDown(const Offset(2.5 * cs, 2.5 * cs), boardSize, pointerId: 1);
      expect(vm.dragOriginCoord, isNull);

      vm.stageTransitionPause = 0.0;
      vm.handlePointerDown(const Offset(2.5 * cs, 2.5 * cs), boardSize, pointerId: 1);
      expect(vm.dragOriginCoord, const GridCoord(2, 2));

      vm.setPaused(true);
      expect(vm.dragOriginCoord, isNull);
      expect(vm.dragPreviewOffsetCells, Offset.zero);
    });

    test('decouples landingBounce from fallingTiles readiness & updates cameraShakeNotifier', () async {
      final vm = createVm();
      await vm.initialize();
      vm.engine.grid = deadlockGrid();

      final tile = vm.engine.grid[5][2]!;
      vm.fallingTiles[tile.id] = FallingTileAnim(
        tileId: tile.id,
        col: 2,
        currentRow: 4.5,
        targetRow: 5,
      );

      // Pump gravity ticks until tile lands
      for (var i = 0; i < 15 && vm.fallingTiles.isNotEmpty; i++) {
        vm.tick(0.03);
      }
      expect(vm.fallingTiles, isEmpty);
      expect(vm.landingBounces.containsKey(tile.id), isTrue);

      // Advance past 55ms landing bounce duration
      vm.tick(0.04);
      vm.tick(0.04);
      expect(vm.landingBounces, isEmpty);

      // Camera shake notification and reset on startMode
      vm.cameraShakeRemaining = 0.25;
      vm.cameraShakeIntensity = 5.0;
      vm.tick(0.02);
      expect(vm.cameraShakeNotifier.value, isNot(Offset.zero));
      vm.startMode(GameMode.classic);
      expect(vm.cameraShakeOffset, Offset.zero);
      expect(vm.cameraShakeNotifier.value, Offset.zero);
      expect(vm.cameraShakeIntensity, 0.0);
    });

    test('isNewHighScore strictly checks score > _bestScoreBeforeRun (no tie/zero badge)', () async {
      final vm = createVm();
      await vm.initialize();

      expect(vm.isNewHighScore, isFalse);

      vm.engine.score = 500;
      expect(vm.isNewHighScore, isTrue);

      // Switching / restarting after beating record snapshots 500 as _bestScoreBeforeRun
      vm.startMode(GameMode.classic);
      expect(vm.highScores[GameMode.classic], 500);

      vm.engine.score = 500; // exact tie
      expect(vm.isNewHighScore, isFalse);

      vm.engine.score = 600; // beaten again
      expect(vm.isNewHighScore, isTrue);
    });
  });
}
