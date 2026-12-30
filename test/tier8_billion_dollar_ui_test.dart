import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/crash_shield_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/core/tactile_ui.dart';
import 'package:prism_cascade/ui/core/visual_assets.dart';
import 'package:prism_cascade/ui/features/expedition/expedition_board_screen.dart';
import 'package:prism_cascade/ui/features/expedition/minigame_modals.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/compact_hud.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/game_over_modal.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/menu_modal.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/splash_loading_overlay.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/title_screen.dart';
import 'package:prism_cascade/ui/features/meta/help_codex_modal.dart';
import 'package:prism_cascade/ui/features/meta/sticker_album_sheet.dart';
import 'package:prism_cascade/ui/features/meta/vault_quests_sheet.dart';
import 'package:prism_cascade/ui/features/social/social_friends_sheet.dart';

GameViewModel _makeVm() {
  final storage = StorageService();
  return GameViewModel(
    repository: GameRepository(storage: storage),
    audioService: AudioService(),
    crashShieldService: CrashShieldService(),
  );
}

void main() {
  group('Tier 8 — Tactile UI Core, Help Codex & Android Launcher Assets', () {
    testWidgets('TactileButton fires onPressed when enabled and ignores taps when disabled',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TactileButton(
                  key: const Key('enabled_tactile_btn'),
                  onPressed: () => taps++,
                  child: const GleamStrokeText('PLAY NOW'),
                ),
                TactileButton(
                  key: const Key('disabled_tactile_btn'),
                  enabled: false,
                  onPressed: () => taps += 100,
                  child: const GleamStrokeText('LOCKED'),
                ),
              ],
            ),
          ),
        ),
      );

      // GleamStrokeText preserves single Text widget finder guarantee
      expect(find.text('PLAY NOW'), findsOneWidget);
      expect(find.text('LOCKED'), findsOneWidget);

      await tester.tap(find.byKey(const Key('enabled_tactile_btn')));
      await tester.tap(find.byKey(const Key('disabled_tactile_btn')));
      await tester.pump();
      expect(taps, 1);
    });

    test('VisualAssets exposes synchronous UI sprite/tile/kenney getters safely',
        () {
      final va = VisualAssets.instance;
      expect(va.uiIcon('icon_crown'), isNull);
      expect(va.boardTile('pawn_explorer'), isNull);
      expect(va.kenneySprite('die_6'), isNull);
    });

    test('Android adaptive launcher drawables and mipmaps exist', () {
      const requiredPaths = [
        'assets/store/gleam_play_icon_512.png',
        'assets/ui/icons/icon_crown.png',
        'assets/ui/icons/icon_help.png',
        'assets/ui/board/pawn_explorer.png',
        'assets/ui/kenney/dice/die_1.png',
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_fg_art.png',
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_bg_art.png',
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml',
        'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      ];
      for (final p in requiredPaths) {
        expect(File(p).existsSync(), isTrue, reason: 'Missing asset: $p');
      }
    });

    testWidgets(
      'HelpCodexModal opens from Title, HUD, Menu, and Ruins Board and navigates all 4 tabs',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final vm = _makeVm();
        addTearDown(vm.dispose);
        vm.metaState = vm.metaState.copyWith(
          expedition: vm.metaState.expedition.copyWith(dice: 5),
        );

        await tester.pumpWidget(
          PrismCascadeApp(
            viewModel: vm,
            showLaunchSplash: false,
            showTitleScreen: true,
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // 1. Open Help Codex from Title top medallion & test all 4 tabs
        await tester.tap(find.byKey(const Key('title_help_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_help_modal')), findsOneWidget);
        expect(find.text('SPECIAL GEM FORGE RECIPES'), findsOneWidget);

        await tester.tap(find.text('Modes'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('6 CLASSIC & ARCADE MODES'), findsOneWidget);

        await tester.tap(find.text('Ruins Board'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('28-TILE ANCIENT RUINS EXPEDITION'), findsOneWidget);

        await tester.tap(find.text('Album & Raids'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('GLEAM CREDITS & LICENSES'), findsOneWidget);

        await tester.tap(find.byKey(const Key('help_close_btn')));
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.byKey(const Key('gleam_help_modal')), findsNothing);

        // 2. Open Help Codex from Ruins Board top medallion
        await tester.tap(find.byKey(const Key('title_board_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.byKey(const Key('board_help_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_help_modal')), findsOneWidget);
        await tester.tap(find.byKey(const Key('help_close_btn')));
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tap(find.byKey(const Key('board_close_btn')));
        await tester.pump(const Duration(milliseconds: 40));

        // 3. Play into gameplay -> open Help from HUD -> open Help from Menu
        await tester.tap(find.byKey(const Key('title_play_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.byKey(const Key('hud_help_button')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_help_modal')), findsOneWidget);
        await tester.tap(find.byKey(const Key('help_close_btn')));
        await tester.pump(const Duration(milliseconds: 40));

        await tester.tap(find.byKey(const Key('menu_button')));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.byKey(const Key('menu_help_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_help_modal')), findsOneWidget);
      },
    );
  });

  group('Tier 8 — Responsive Zero-Overflow Audits (360x780 & 844x390)', () {
    for (final size in const [Size(360, 780), Size(844, 390)]) {
      testWidgets('All overhauled UI screens & modals render cleanly at $size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _makeVm();
        addTearDown(vm.dispose);
        vm.initialize();
        vm.metaState = vm.metaState.copyWith(
          shards: 500,
          expedition: vm.metaState.expedition.copyWith(dice: 20, ruinCoins: 800),
          pendingStickerPacks: const [1],
        );

        Future<void> checkWidget(Widget widget) async {
          await tester.pumpWidget(MaterialApp(home: widget));
          await tester.pump(const Duration(milliseconds: 40));
          expect(tester.takeException(), isNull);
        }

        // Splash
        await checkWidget(
          Scaffold(body: SplashLoadingOverlay(onFinished: () {})),
        );
        // Title Screen
        await checkWidget(
          GleamTitleScreen(
            vm: vm,
            onPlayMode: (_) {},
            onPlayDaily: () {},
            onOpenHub: (_) {},
            onOpenMenu: () {},
            onOpenBoard: () {},
            onPlayCampaign: () {},
            onOpenAlbum: () {},
            onOpenSocial: () {},
            onOpenHelp: () {},
          ),
        );
        // HUD + Boosters
        await checkWidget(
          Scaffold(
            body: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CompactTopHud(
                    vm: vm,
                    onOpenMenu: () {},
                    onHint: () {},
                    onOpenHelp: () {},
                    isCompactSide: size.width > size.height,
                  ),
                  BoosterAndVaultBar(vm: vm, onOpenVault: () {}),
                ],
              ),
            ),
          ),
        );
        // Menu Modal
        await checkWidget(
          MenuModal(
            vm: vm,
            onClose: () {},
            onOpenHub: (_) {},
            onReturnToTitle: () {},
            onOpenHelp: () {},
          ),
        );
        // Hub tabs 0, 1, 2
        for (final tab in const [0, 1, 2]) {
          await checkWidget(
            VaultQuestsSheet(vm: vm, initialTab: tab, onClose: () {}),
          );
        }
        // Help Codex tabs 0..3
        for (final tab in const [0, 1, 2, 3]) {
          await checkWidget(
            HelpCodexModal(vm: vm, initialTab: tab, onClose: () {}),
          );
        }
        // GameOver with New High Score
        vm.startMode(GameMode.blitz);
        vm.engine.score = 2200;
        vm.engine.remainingSeconds = 0.05;
        vm.tick(0.1);
        expect(vm.engine.isGameOver, isTrue);
        await checkWidget(
          GameOverModal(vm: vm, onPlayAgain: () {}, onOpenMenu: () {}),
        );
        // Ruins Board (including post-roll state)
        await checkWidget(
          ExpeditionBoardScreen(
            vm: vm,
            onClose: () {},
            onPlayMatch3ForDice: () {},
            onOpenStickerAlbum: () {},
            onOpenSocialRaids: () {},
            onOpenHelp: () {},
          ),
        );
        await tester.tap(find.byKey(const Key('roll_dice_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        // Mini-games
        await checkWidget(
          Scaffold(body: VaultHeistModal(multiplier: 2, onComplete: (_) {})),
        );
        await checkWidget(
          Scaffold(body: CursedChestModal(multiplier: 2, onComplete: (_) {})),
        );
        // Sticker Album & Social Friends
        await checkWidget(StickerAlbumSheet(vm: vm, onClose: () {}));
        await checkWidget(SocialFriendsSheet(vm: vm, onClose: () {}));
      });
    }
  });
}
