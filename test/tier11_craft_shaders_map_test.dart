import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/repositories/meta_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/crash_shield_service.dart';
import 'package:prism_cascade/data/services/haptic_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/campaign_blueprint.dart';
import 'package:prism_cascade/domain/models/game_events.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/domain/models/sticker_album.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/compact_hud.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/menu_modal.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/title_screen.dart';
import 'package:prism_cascade/ui/features/meta/campaign_map_modal.dart';
import 'package:prism_cascade/ui/features/meta/sticker_album_sheet.dart';

class _MemStorage extends StorageService {
  final Map<String, String> _data = {};

  @override
  Future<String?> getString(String key) async => _data[key];

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }
}

class _QuietAudio extends AudioService {
  @override
  Future<void> playSound(SoundEffectType type, {int cascadeStep = 0}) async {}

  @override
  Future<void> updateConfig({
    required bool sfxEnabled,
    required bool ambientEnabled,
    required bool zenMode,
    double intensity = 0.0,
    double? sfxVolume,
    double? ambientVolume,
  }) async {}

  @override
  Future<void> updateMusicState({
    required bool musicEnabled,
    required String mode,
    double intensity = 0.0,
    int speedMultiplier = 1,
    double threatLevel = 0.0,
    String? theme,
    bool? menuDucked,
    double? musicVolume,
  }) async {}
}

class _RecordingHaptics extends HapticService {
  final List<GleamHapticPattern> patterns = [];

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<void> setStrength(int strength) async {}

  @override
  Future<void> play(GleamHapticPattern pattern) async {
    patterns.add(pattern);
  }
}

GameViewModel _makeTestVm({_MemStorage? storage}) {
  final store = storage ?? _MemStorage();
  return GameViewModel(
    repository: GameRepository(storage: store),
    metaRepository: MetaRepository(storage: store),
    audioService: _QuietAudio(),
    hapticService: _RecordingHaptics(),
    crashShieldService: CrashShieldService(),
  );
}

void main() {
  group('Tier 11 — v3.5.0 Craft, Audio Mixer, World Map & Album Inspector', () {
    test(
        'MetaState campaignStars & claimedCampaignStarChests JSON round-trip & claimableCount',
        () {
      const base = MetaState(
        campaignLevel: 8,
        campaignStars: {1: 3, 2: 3, 3: 3, 4: 3, 5: 3, 6: 2},
        claimedCampaignStarChests: {15},
      );
      expect(base.starsForStage(1), 3);
      expect(base.starsForStage(6), 2);
      expect(base.starsForStage(99), 0);
      expect(base.totalCampaignStars, 17);
      final json = base.toJson();
      final decoded = MetaState.fromJson(json);
      expect(decoded.campaignLevel, 8);
      expect(decoded.campaignStars, {1: 3, 2: 3, 3: 3, 4: 3, 5: 3, 6: 2});
      expect(decoded.claimedCampaignStarChests, {15});
      expect(decoded.totalCampaignStars, 17);

      // Reaching 30 stars makes threshold 30 claimable.
      final atThirty = decoded.copyWith(
        campaignStars: {
          ...decoded.campaignStars,
          6: 3,
          7: 3,
          8: 3,
          9: 3,
          10: 3,
          11: 3,
        },
      );
      expect(atThirty.totalCampaignStars, 33);
      expect(atThirty.claimableCount, greaterThan(decoded.claimableCount));
    });

    test('PlayerSettings mixer & haptics round-trip + legacy fallback',
        () async {
      final storage = _MemStorage();
      final repo = GameRepository(storage: storage);

      // Legacy settings without v3.5.0 fields should load safely with defaults.
      await storage.setString(
        'player_settings_v1',
        jsonEncode({'sfxEnabled': false, 'ambientEnabled': true}),
      );
      final legacy = await repo.loadSettings();
      expect(legacy.sfxEnabled, isFalse);
      expect(legacy.ambientEnabled, isTrue);
      expect(legacy.sfxVolume, 0.85);
      expect(legacy.musicVolume, 0.75);
      expect(legacy.hapticStrength, 2);

      // Save updated mixer values and verify reload.
      await repo.saveSettings(
        legacy.copyWith(
          sfxVolume: 0.42,
          musicVolume: 0.64,
          hapticStrength: 1,
        ),
      );
      final reloaded = await repo.loadSettings();
      expect(reloaded.sfxVolume, closeTo(0.42, 0.0001));
      expect(reloaded.musicVolume, closeTo(0.64, 0.0001));
      expect(reloaded.hapticStrength, 1);
    });

    test(
        'GameViewModel.claimCampaignStarChest & save backup round-trip preserve state',
        () async {
      final vm = _makeTestVm();
      await vm.initialize();

      // Not enough stars -> returns false
      expect(vm.claimCampaignStarChest(15), isFalse);

      // Grant 16 stars in metaState -> threshold 15 succeeds once (+25 shards, +4 dice)
      final startShards = vm.metaState.shards;
      final startDice = vm.metaState.expedition.dice;
      vm.metaState = vm.metaState.copyWith(
        campaignLevel: 7,
        campaignStars: {1: 3, 2: 3, 3: 3, 4: 3, 5: 3, 6: 1},
      );
      expect(vm.claimCampaignStarChest(15), isTrue);
      expect(vm.claimCampaignStarChest(15), isFalse); // no double-claim
      expect(vm.metaState.shards, startShards + 25);
      expect(vm.metaState.expedition.dice, startDice + 4);
      expect(vm.metaState.claimedCampaignStarChests, contains(15));

      // Adjust mixer & campaign state, export backup, mutate, then import backup back.
      await vm.setSfxVolume(0.35);
      await vm.setMusicVolume(0.50);
      await vm.setHapticStrength(1);
      final backupJson = vm.exportSaveBackupJson();
      expect(backupJson, contains('"app":"gleam"'));

      await vm.setSfxVolume(1.0);
      await vm.setHapticStrength(2);
      vm.metaState = vm.metaState.copyWith(shards: 0, campaignLevel: 1);

      expect(await vm.importSaveBackupJson('not json'), isFalse);
      expect(await vm.importSaveBackupJson(backupJson), isTrue);
      expect(vm.settings.sfxVolume, closeTo(0.35, 0.01));
      expect(vm.settings.musicVolume, closeTo(0.50, 0.01));
      expect(vm.settings.hapticStrength, 1);
      expect(vm.metaState.campaignLevel, 7);
      expect(vm.metaState.shards, startShards + 25);
      expect(vm.metaState.claimedCampaignStarChests, contains(15));
    });

    testWidgets(
        'MenuModal 3-tab navigation, volume controls, haptic chips & backup restore render cleanly',
        (WidgetTester tester) async {
      for (final size in const [Size(360, 780), Size(844, 390)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final vm = _makeTestVm();
        await vm.initialize();
        var closed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MenuModal(
                vm: vm,
                onClose: () => closed = true,
                onOpenCampaignMap: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.text('Modes'), findsOneWidget);
        expect(find.text('Audio & Feel'), findsOneWidget);
        expect(find.text('Codex & Data'), findsOneWidget);

        // Switch to Audio & Feel tab
        await tester.tap(find.text('Audio & Feel'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('music_volume_slider')), findsOneWidget);
        expect(find.byKey(const Key('sfx_volume_slider')), findsOneWidget);
        expect(find.byKey(const Key('haptic_strength_1')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('haptic_strength_1')));
        await tester.tap(find.byKey(const Key('haptic_strength_1')));
        await tester.pump(const Duration(milliseconds: 30));
        expect(vm.settings.hapticStrength, 1);

        // Switch to Codex & Data tab
        await tester.tap(find.text('Codex & Data'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('SAVE BACKUP & RESTORE'), findsOneWidget);
        expect(find.byKey(const Key('export_save_backup_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('toggle_import_backup_btn')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Verify TactileCloseButton 1x1 Icons.close_rounded anchor closes MenuModal
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump(const Duration(milliseconds: 30));
        expect(closed, isTrue);
      }
    });

    testWidgets(
        'CampaignMapModal chapter switching, chests, locked vs unlocked launch & close',
        (WidgetTester tester) async {
      for (final size in const [Size(360, 780), Size(844, 390)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final vm = _makeTestVm();
        await vm.initialize();
        vm.metaState = vm.metaState.copyWith(
          campaignLevel: 3,
          campaignStars: {
            1: 3,
            2: 3,
            3: 3,
            4: 3,
            5: 3,
          }, // 15 total stars
        );
        int? launchedStage;
        var closed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CampaignMapModal(
                key: ValueKey('campaign_${size.width}'),
                vm: vm,
                onClose: () => closed = true,
                onPlayStage: (lvl) => launchedStage = lvl,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // Claim 15-star chest from bottom bar (if unclaimed yet)
        if (!vm.metaState.claimedCampaignStarChests.contains(15)) {
          final chest15 = find.byKey(const Key('campaign_chest_15'));
          expect(chest15, findsOneWidget);
          await tester.tap(chest15);
          await tester.pump(const Duration(milliseconds: 40));
          expect(vm.metaState.claimedCampaignStarChests, contains(15));
        }

        // Unlocked stage 2 -> launches stage 2 on REPLAY/PLAY STAGE tap
        await tester.ensureVisible(find.byKey(const Key('campaign_node_2')));
        await tester.tap(find.byKey(const Key('campaign_node_2')));
        await tester.pump(const Duration(milliseconds: 30));
        await tester
            .ensureVisible(find.byKey(const Key('campaign_map_launch_btn')));
        await tester.tap(find.byKey(const Key('campaign_map_launch_btn')));
        await tester.pump(const Duration(milliseconds: 30));
        expect(launchedStage, 2);

        // Switch to Chapter II (locked since campaignLevel == 3)
        await tester.tap(find.byKey(const Key('campaign_chapter_1')));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('LOCKED'), findsOneWidget);
        expect(
          find.textContaining(
            CampaignStageBlueprint.forLevel(11).title.toUpperCase(),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump(const Duration(milliseconds: 30));
        expect(closed, isTrue);
      }
    });

    testWidgets(
        'StickerAlbumSheet opens 3D tilt _StickerInspectDialog & dismisses cleanly',
        (WidgetTester tester) async {
      final vm = _makeTestVm();
      await vm.initialize();
      final firstCard = StickerCatalog.cardsInSet(0).first;
      vm.metaState = vm.metaState.copyWith(
        stickerAlbum: StickerAlbumState(
          ownedCounts: {firstCard.id: 2},
          wildStickers: 1,
        ),
      );

      for (final size in const [Size(360, 780), Size(844, 390)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StickerAlbumSheet(
                key: ValueKey('album_${size.width}'),
                vm: vm,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final tile = find.byKey(Key('sticker_tile_${firstCard.id}'));
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(find.byKey(const Key('sticker_inspect_dialog')), findsOneWidget);
        final tiltPad = find.byKey(const Key('sticker_inspect_tilt_pad'));
        expect(tiltPad, findsOneWidget);

        await tester.drag(tiltPad, const Offset(36, -22));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        // Close dialog via TactileCloseButton anchor inside dialog
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('sticker_inspect_dialog')),
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        expect(find.byKey(const Key('sticker_inspect_dialog')), findsNothing);
      }
    });

    testWidgets(
        'CompactTopHud shows Card-Match tactical seek hint & Title Screen exposes Campaign Map button',
        (WidgetTester tester) async {
      final vm = _makeTestVm();
      await vm.initialize();
      vm.startMode(GameMode.cardMatch);
      vm.engine.currentHand.addAll([GemColor.ruby, GemColor.ruby]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CompactTopHud(
              vm: vm,
              onOpenMenu: () {},
              onHint: () {},
              onOpenHelp: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('card_match_seek_badge')), findsOneWidget);
      expect(find.text('SEEK RUBY ×3'), findsOneWidget);
      expect(tester.takeException(), isNull);

      var mapOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GleamTitleScreen(
              vm: vm,
              onPlayMode: (_) {},
              onPlayDaily: () {},
              onOpenHub: (_) {},
              onOpenMenu: () {},
              onOpenBoard: () {},
              onPlayCampaign: () {},
              onOpenCampaignMap: () => mapOpened = true,
              onOpenAlbum: () {},
              onOpenSocial: () {},
              onOpenHelp: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      final mapBtn = find.byKey(const Key('title_campaign_map_btn'));
      expect(mapBtn, findsOneWidget);
      await tester.ensureVisible(mapBtn);
      await tester.tap(mapBtn);
      await tester.pump(const Duration(milliseconds: 30));
      expect(mapOpened, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
