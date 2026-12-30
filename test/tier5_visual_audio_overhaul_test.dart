import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/painters/backdrop_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/board_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/effects_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/gem_painter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioChannel = MethodChannel('com.prismcascade/audio');
  const storageChannel = MethodChannel('com.prismcascade/storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(audioChannel, null);
    messenger.setMockMethodCallHandler(storageChannel, null);
  });

  group('Tier 5 — Stereo Adaptive Music & Settings', () {
    test('PlayerSettings defaults musicEnabled=true and persists round-trip',
        () async {
      final store = <String, String>{};
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        final args = Map<String, Object?>.from(call.arguments as Map);
        if (call.method == 'getString') return store[args['key']];
        if (call.method == 'setString') {
          store[args['key'] as String] = args['value'] as String;
          return true;
        }
        return null;
      });

      final repo = GameRepository(storage: StorageService());
      final initial = await repo.loadSettings();
      expect(initial.musicEnabled, isTrue);

      await repo.saveSettings(initial.copyWith(musicEnabled: false));
      final loaded = await repo.loadSettings();
      expect(loaded.musicEnabled, isFalse);

      // Backward compatibility if legacy JSON lacks musicEnabled
      store['player_settings_v1'] = '{"sfxEnabled":true,"ambientEnabled":true}';
      final legacyLoaded = await repo.loadSettings();
      expect(legacyLoaded.musicEnabled, isTrue);
    });

    test(
        'AudioService.updateMusicState sanitizes payload and swallows missing/platform errors',
        () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        return null;
      });

      final audio = AudioService();
      await audio.updateMusicState(
        musicEnabled: true,
        mode: 'blitz',
        intensity: 1.8,
        speedMultiplier: 14,
        threatLevel: -0.2,
      );

      expect(calls.length, 1);
      expect(calls.single.method, 'setMusicState');
      expect(calls.single.arguments, <String, Object>{
        'musicEnabled': true,
        'mode': 'blitz',
        'intensity': 1.0,
        'speedMultiplier': 10,
        'threatLevel': 0.0,
        'musicVolume': 0.75,
      });

      // Safe mode suppresses platform invocation
      audio.safeMode = true;
      await audio.updateMusicState(
        musicEnabled: false,
        mode: 'zen',
        intensity: 0.4,
      );
      expect(calls.length, 1);

      // PlatformException swallowed
      audio.safeMode = false;
      messenger.setMockMethodCallHandler(audioChannel, (_) async {
        throw PlatformException(code: 'ERR', message: 'boom');
      });
      await audio.updateMusicState(musicEnabled: false, mode: '');
      expect(audio.musicEnabled, isFalse);
    });
  });

  group('Tier 5 — 2026 Gem, Backdrop, Board & Frosted Glass UI Overhaul', () {
    test(
        'GemRenderer renders all 7 colors x 4 skins x specials x lowFx without error',
        () {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, 512, 512));

      for (final skin in GemSkinId.values) {
        for (final color in GemColor.values) {
          for (final special in SpecialType.values) {
            for (final lowFx in const [false, true]) {
              GemRenderer.drawTile(
                canvas,
                tile: Tile(
                  id: 1,
                  kind: CellKind.gem,
                  color: color,
                  special: special,
                  isGoldenSurge: special == SpecialType.none,
                  bonusSeconds: color == GemColor.ruby ? 5 : 0,
                ),
                center: const Offset(64, 64),
                cellSize: 48,
                timeSec: 0.8,
                skin: skin,
                colorblindRunes: true,
                lowFx: lowFx,
              );
            }
          }
        }
      }
      final picture = recorder.endRecording();
      picture.dispose();
    });

    test('All 6 mode backdrops and 4 themes record clean Picture layers', () {
      final vm = GameViewModel(
        repository: GameRepository(storage: StorageService()),
        audioService: AudioService(),
      );
      addTearDown(vm.dispose);

      for (final mode in GameMode.values) {
        vm.startMode(mode);
        for (final theme in BoardThemeId.values) {
          vm.metaState = vm.metaState.copyWith(equippedTheme: theme);
          final rec = ui.PictureRecorder();
          final canvas = ui.Canvas(rec, const Rect.fromLTWH(0, 0, 400, 800));
          BackdropPainter(vm: vm).paint(canvas, const Size(400, 800));
          BoardFrameAndGridPainter(mode: mode, theme: theme)
              .paint(canvas, const Size(320, 320));
          EffectsPainter(vm: vm).paint(canvas, const Size(320, 320));
          rec.endRecording().dispose();
        }
      }
    });

    testWidgets(
        'Menu Adaptive Music toggle, Vault live cosmetic swatches & Lucky Wheel spin work cleanly on small phone and landscape',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final vm = GameViewModel(
        repository: GameRepository(storage: StorageService()),
        audioService: AudioService(),
      );

      await tester.pumpWidget(
        PrismCascadeApp(viewModel: vm, showLaunchSplash: true),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('gleam_splash_overlay')), findsOneWidget);
      await tester.tap(find.byKey(const Key('gleam_splash_overlay')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('gleam_splash_overlay')), findsNothing);

      // Open Menu -> toggle Adaptive Music -> persists cleanly
      await tester.tap(find.byKey(const Key('menu_button')));
      await tester.pump(const Duration(milliseconds: 40));
      final musicSwitch = find.text('Adaptive Music');
      expect(musicSwitch, findsOneWidget);
      await tester.tap(musicSwitch);
      await tester.pump(const Duration(milliseconds: 40));
      expect(vm.settings.musicEnabled, isFalse);

      // Open Gleam Hub -> Lucky Wheel spin + switch to Vault & Shop live previews
      await tester.tap(find.byKey(const Key('menu_open_hub_btn')));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byKey(const Key('gleam_hub_modal')), findsOneWidget);

      await tester.tap(find.text('Free Daily Spin'));
      await tester.pump(const Duration(milliseconds: 1000));

      await tester.tap(find.text('Vault & Shop'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('GEM SKINS'), findsOneWidget);
      expect(find.text('BOARD FRAMES & THEMES'), findsOneWidget);

      // Landscape 844x390 check with Vault open
      await tester.binding.setSurfaceSize(const Size(844, 390));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byKey(const Key('gleam_hub_modal')), findsOneWidget);

      // Close Hub cleanly
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byKey(const Key('gleam_hub_modal')), findsNothing);
    });
  });
}
