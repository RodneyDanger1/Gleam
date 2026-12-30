import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/core/tactile_ui.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/compact_hud.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/game_over_modal.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/menu_modal.dart';

/// Recorded `playSound` invocation on `com.prismcascade/audio`.
class AudioPlaySoundCall {
  const AudioPlaySoundCall({
    required this.type,
    required this.cascadeStep,
  });

  final String type;
  final int cascadeStep;
}

/// Recorded `setConfig` invocation on `com.prismcascade/audio`.
class AudioSetConfigCall {
  const AudioSetConfigCall({
    required this.sfxEnabled,
    required this.ambientEnabled,
    required this.zenMode,
    required this.intensity,
  });

  final bool sfxEnabled;
  final bool ambientEnabled;
  final bool zenMode;
  final double intensity;
}

/// Recorded `setString` invocation on `com.prismcascade/storage`.
class StorageSetStringCall {
  const StorageSetStringCall({
    required this.key,
    required this.value,
  });

  final String key;
  final String value;
}

/// Mock handler for `com.prismcascade/audio` MethodChannel.
class MockAudioChannel {
  static const MethodChannel channel = MethodChannel('com.prismcascade/audio');

  final List<MethodCall> calls = <MethodCall>[];
  final List<AudioPlaySoundCall> playSoundCalls = <AudioPlaySoundCall>[];
  final List<AudioSetConfigCall> setConfigCalls = <AudioSetConfigCall>[];

  bool throwMissingPlugin = false;
  bool throwPlatformException = false;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handleMethodCall);
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    calls.add(call);
    final args =
        Map<Object?, Object?>.from(call.arguments as Map? ?? const {});

    if (call.method == 'playSound') {
      playSoundCalls.add(
        AudioPlaySoundCall(
          type: (args['type'] as String?) ?? '',
          cascadeStep: (args['cascadeStep'] as int?) ?? 0,
        ),
      );
    } else if (call.method == 'setConfig') {
      setConfigCalls.add(
        AudioSetConfigCall(
          sfxEnabled: (args['sfxEnabled'] as bool?) ?? true,
          ambientEnabled: (args['ambientEnabled'] as bool?) ?? false,
          zenMode: (args['zenMode'] as bool?) ?? false,
          intensity: ((args['intensity'] as num?) ?? 0.0).toDouble(),
        ),
      );
    }

    if (throwMissingPlugin) {
      throw MissingPluginException(
        'Mock MissingPluginException on com.prismcascade/audio',
      );
    }
    if (throwPlatformException) {
      throw PlatformException(
        code: 'MOCK_AUDIO_ERROR',
        message: 'Injected PlatformException on com.prismcascade/audio',
      );
    }

    return null;
  }

  void clearLogs() {
    calls.clear();
    playSoundCalls.clear();
    setConfigCalls.clear();
  }

  void dispose() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  }
}

/// Mock handler for `com.prismcascade/storage` MethodChannel backed by an
/// inspectable in-memory `Map<String, String>`.
class MockStorageChannel {
  static const MethodChannel channel =
      MethodChannel('com.prismcascade/storage');

  final Map<String, String> store = <String, String>{};
  final List<MethodCall> calls = <MethodCall>[];
  final List<String> getStringCalls = <String>[];
  final List<StorageSetStringCall> setStringCalls = <StorageSetStringCall>[];

  bool throwMissingPlugin = false;
  bool throwPlatformException = false;
  bool throwOnGet = false;
  bool throwOnSet = false;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handleMethodCall);
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    calls.add(call);
    final args =
        Map<Object?, Object?>.from(call.arguments as Map? ?? const {});

    if (call.method == 'getString') {
      final key = args['key'] as String;
      getStringCalls.add(key);

      if (throwMissingPlugin) {
        throw MissingPluginException(
          'Mock MissingPluginException on com.prismcascade/storage',
        );
      }
      if (throwPlatformException || throwOnGet) {
        throw PlatformException(
          code: 'MOCK_STORAGE_GET_ERROR',
          message: 'Injected storage getString error',
        );
      }
      return store[key];
    }

    if (call.method == 'setString') {
      final key = args['key'] as String;
      final value = args['value'] as String;
      setStringCalls.add(StorageSetStringCall(key: key, value: value));

      if (throwMissingPlugin) {
        throw MissingPluginException(
          'Mock MissingPluginException on com.prismcascade/storage',
        );
      }
      if (throwPlatformException || throwOnSet) {
        throw PlatformException(
          code: 'MOCK_STORAGE_SET_ERROR',
          message: 'Injected storage setString error',
        );
      }
      store[key] = value;
      return true;
    }

    return null;
  }

  void clearLogs() {
    calls.clear();
    getStringCalls.clear();
    setStringCalls.clear();
  }

  void dispose() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  }
}

/// Shared opaque-box E2E harness for Prism Cascade.
class PrismE2EHarness {
  PrismE2EHarness({
    MockAudioChannel? audioChannel,
    MockStorageChannel? storageChannel,
  })  : audioChannel = audioChannel ?? MockAudioChannel(),
        storageChannel = storageChannel ?? MockStorageChannel();

  final MockAudioChannel audioChannel;
  final MockStorageChannel storageChannel;

  late StorageService storage;
  late GameRepository repository;
  late AudioService audio;
  late GameViewModel vm;

  int _nextSeedTileId = 1000000;

  /// Mounts the real [PrismCascadeApp] inside [tester], configures the viewport,
  /// installs MethodChannel mocks, and advances 50ms so `initialize()` completes.
  Future<GameViewModel> mountApp(
    WidgetTester tester, {
    Size viewportSize = const Size(400, 800),
    Map<String, String>? initialStorage,
    bool markOnboardingSeen = true,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    audioChannel.clearLogs();
    storageChannel.clearLogs();
    storageChannel.store.clear();

    if (initialStorage != null) {
      storageChannel.store.addAll(initialStorage);
    }
    if (markOnboardingSeen &&
        !storageChannel.store.containsKey('player_settings_v1')) {
      storageChannel.store['player_settings_v1'] = jsonEncode(<String, Object>{
        'sfxEnabled': true,
        'ambientEnabled': false,
        'hasSeenOnboardingHand': true,
      });
    }

    audioChannel.install();
    storageChannel.install();
    addTearDown(dispose);

    storage = StorageService();
    repository = GameRepository(storage: storage);
    audio = AudioService();
    vm = GameViewModel(repository: repository, audioService: audio);

    await tester.pumpWidget(PrismCascadeApp(viewModel: vm));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    return vm;
  }

  /// Uninstalls MethodChannel mocks. Safe to invoke multiple times.
  void dispose() {
    audioChannel.dispose();
    storageChannel.dispose();
  }

  /// Advances real-time game state in bounded steps `<= 50ms`.
  ///
  /// Never calls `pumpAndSettle()` because `GameScreen` runs an unbounded
  /// `Ticker` that drops frames with `dt >= 0.2s` and clamps `tick(dt)` to 50ms.
  Future<void> pumpRealTime(
    WidgetTester tester,
    Duration total, {
    Duration step = const Duration(milliseconds: 40),
  }) async {
    assert(
      step > Duration.zero && step <= const Duration(milliseconds: 50),
      'step must be in (0ms, 50ms] so GameScreen & GameViewModel process every tick.',
    );
    var elapsed = Duration.zero;
    while (elapsed < total) {
      final remaining = total - elapsed;
      final dt = remaining < step ? remaining : step;
      await tester.pump(dt);
      elapsed += dt;
    }
  }

  /// Pumps in 40ms steps until `vm.isBoardFullyIdle` becomes true, plus one
  /// extra 40ms frame for final HUD/painter catch-up.
  Future<void> settleBoard(
    WidgetTester tester, {
    Duration maxWait = const Duration(seconds: 4),
  }) async {
    const step = Duration(milliseconds: 40);
    var elapsed = Duration.zero;
    while (!vm.isBoardFullyIdle && elapsed < maxWait) {
      await tester.pump(step);
      elapsed += step;
    }
    await tester.pump(step);
  }

  /// Returns the rendered global bounds of the 8x8 board surface.
  Rect boardRect(WidgetTester tester) => tester.getRect(boardFinder);

  /// Returns the exact screen center of board cell `(row, col)`.
  Offset cellCenter(WidgetTester tester, int row, int col) {
    final rect = boardRect(tester);
    final cellSize = rect.width / 8.0;
    return Offset(
      rect.left + (col + 0.5) * cellSize,
      rect.top + (row + 0.5) * cellSize,
    );
  }

  /// Performs a real pointer drag gesture from [from] toward [to] scaled by
  /// [frac] of a cell distance, stepping smoothly across [steps] frames.
  Future<void> swipeCells(
    WidgetTester tester,
    GridCoord from,
    GridCoord to, {
    double frac = 1.0,
    int steps = 4,
  }) async {
    final start = cellCenter(tester, from.row, from.col);
    final endFull = cellCenter(tester, to.row, to.col);
    final target = Offset.lerp(start, endFull, frac)!;
    final moveSteps = steps < 1 ? 1 : steps;

    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 1; i <= moveSteps; i++) {
      final pos = Offset.lerp(start, target, i / moveSteps)!;
      await gesture.moveTo(pos);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Taps a single cell on the board surface.
  Future<void> tapCell(WidgetTester tester, GridCoord cell) async {
    await tester.tapAt(cellCenter(tester, cell.row, cell.col));
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Performs a two-tap swap between [a] and [b].
  Future<void> tapTapSwap(
    WidgetTester tester,
    GridCoord a,
    GridCoord b,
  ) async {
    await tapCell(tester, a);
    await tapCell(tester, b);
  }

  /// Opens `MenuModal` via `Key('menu_button')`.
  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(menuButtonFinder);
    await tester.pump(const Duration(milliseconds: 40));
  }

  /// Closes `MenuModal` via its close button.
  Future<void> closeMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 40));
  }

  /// Selects [mode] in `MenuModal` (opening the menu first if closed).
  Future<void> selectMode(WidgetTester tester, GameMode mode) async {
    if (menuModalFinder.evaluate().isEmpty) {
      await openMenu(tester);
    }
    final modeFinder = modeCardFinder(mode);
    await tester.ensureVisible(modeFinder);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(modeFinder);
    await tester.pump(const Duration(milliseconds: 40));
  }

  /// Triggers `Restart` from `MenuModal` (opening the menu first if closed).
  Future<void> restartFromMenu(WidgetTester tester) async {
    if (menuModalFinder.evaluate().isEmpty) {
      await openMenu(tester);
    }
    final restartFinder = find.text('Restart');
    await tester.ensureVisible(restartFinder);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(restartFinder);
    await tester.pump(const Duration(milliseconds: 40));
  }

  /// Deterministically seeds the 8x8 board using public `Tile`, `GemColor`,
  /// `SpecialType`, and `CellKind` models.
  ///
  /// Each entry in [rows] may be space-delimited (`'R R S R T C E A'`) or compact
  /// (`'RRSRTCEA'`). Supported codes: `R`, `T`, `C`, `E`, `S`, `A`, `D`.
  void seedGrid(
    List<String> rows, {
    Map<GridCoord, SpecialType>? specials,
    Map<GridCoord, int>? bonusSeconds,
    Set<GridCoord>? dirt,
    Map<GridCoord, int>? stones,
    Set<GridCoord>? relics,
  }) {
    if (rows.length != 8) {
      throw ArgumentError.value(rows.length, 'rows', 'Expected 8 rows.');
    }
    const colorMap = <String, GemColor>{
      'R': GemColor.ruby,
      'T': GemColor.topaz,
      'C': GemColor.citrine,
      'E': GemColor.emerald,
      'S': GemColor.sapphire,
      'A': GemColor.amethyst,
      'D': GemColor.diamond,
    };

    vm.engine.grid = List<List<Tile?>>.generate(8, (r) {
      final line = rows[r].trim();
      final tokens = line.contains(RegExp(r'\s'))
          ? line.split(RegExp(r'\s+'))
          : line.split('');
      if (tokens.length != 8) {
        throw ArgumentError(
          'Row $r must have 8 cells, got ${tokens.length}: "$line".',
        );
      }

      return List<Tile?>.generate(8, (c) {
        final coord = GridCoord(r, c);
        if (dirt != null && dirt.contains(coord)) {
          return Tile(id: _nextSeedTileId++, kind: CellKind.dirt, hp: 1);
        }
        if (stones != null && stones.containsKey(coord)) {
          return Tile(
            id: _nextSeedTileId++,
            kind: CellKind.stone,
            hp: stones[coord]!,
          );
        }
        if (relics != null && relics.contains(coord)) {
          return Tile(id: _nextSeedTileId++, kind: CellKind.relic, hp: 1);
        }

        final code = tokens[c].toUpperCase();
        final color = colorMap[code];
        if (color == null) {
          throw ArgumentError('Unknown gem code "$code" at $coord.');
        }
        return Tile(
          id: _nextSeedTileId++,
          kind: CellKind.gem,
          color: color,
          special: specials?[coord] ?? SpecialType.none,
          bonusSeconds: bonusSeconds?[coord] ?? 0,
        );
      });
    });

    vm.selectedCell = null;
    vm.dragOriginCoord = null;
    vm.dragPreviewOffsetCells = Offset.zero;
    vm.hintMove = null;
    vm.idleHintMove = null;
    vm.boardRepaintNotifier.value++;
  }

  /// Finds any legal swap on the current board via `GameEngine.getHintMove()`
  /// or `BoardGenerator.findAllValidMoves`.
  MovePair? findAnyValidMove() {
    final advised = vm.engine.getHintMove();
    if (advised != null) return advised;
    final moves = BoardGenerator.findAllValidMoves(vm.engine.grid);
    return moves.isEmpty ? null : moves.first;
  }

  // --- Shared Widget Finders & Inspection Helpers ---

  Finder get boardFinder => find.byKey(const Key('game_board_surface'));
  Finder get menuButtonFinder => find.byKey(const Key('menu_button'));
  Finder get hintButtonFinder => find.byKey(const Key('hint_button'));
  Finder get hudFinder => find.byType(CompactTopHud);
  Finder get menuModalFinder => find.byType(MenuModal);
  Finder get gameOverModalFinder => find.byType(GameOverModal);

  Finder modeCardFinder(GameMode mode) => find.text(mode.title);

  /// Matches banner text (uses `findsAtLeastNWidgets(1)` semantics because
  /// `_CascadeBannerOverlay` stacks stroke + fill `Text` widgets).
  Finder bannerTextFinder(String text) => find.text(text);

  void expectBannerVisible(String text) {
    expect(bannerTextFinder(text), findsAtLeastNWidgets(1));
  }

  void expectBannerAbsent(String text) {
    expect(bannerTextFinder(text), findsNothing);
  }

  Finder switchTileFinder(String title) =>
      find.widgetWithText(GleamTactileSettingRow, title);

  Finder switchInsideTileFinder(String title) => find.descendant(
        of: switchTileFinder(title),
        matching: find.byType(GleamTactileSwitch),
      );

  bool readSwitchTileValue(WidgetTester tester, String title) =>
      tester.widget<GleamTactileSettingRow>(switchTileFinder(title)).value;
}
