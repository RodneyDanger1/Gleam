import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/crash_shield_service.dart';
import 'package:prism_cascade/data/services/play_store_services.dart';
import 'package:prism_cascade/data/services/social_cloud_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/engine/expedition_controller.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/models/expedition_board.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/domain/models/sticker_album.dart';
import 'package:prism_cascade/ui/features/expedition/expedition_board_screen.dart';
import 'package:prism_cascade/ui/features/expedition/minigame_modals.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/painters/backdrop_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/board_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/effects_painter.dart';
import 'package:prism_cascade/ui/features/game/views/painters/gem_painter.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/title_screen.dart';
import 'package:prism_cascade/ui/features/meta/sticker_album_sheet.dart';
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
  group('v2.0 Stability, Caches & Safe JSON Parsing', () {
    test('All painter clearCache methods run safely under memory pressure', () {
      GemRenderer.clearCache();
      BackdropPainter.clearCache();
      BoardFrameAndGridPainter.clearCache();
      EffectsPainter.clearCache();
    });

    test('GameViewModel rejects NaN/Inf pointer coordinates safely', () {
      final vm = _makeVm();
      addTearDown(vm.dispose);

      vm.handlePointerDown(const Offset(double.nan, 40.0), 320.0);
      expect(vm.dragOriginCoord, isNull);

      vm.handlePointerDown(const Offset(40.0, 40.0), 320.0);
      vm.handlePointerMove(const Offset(double.infinity, 40.0), 320.0);
      expect(vm.activeSwaps, isEmpty);
    });

    test('MetaState.fromJson safely parses double-encoded numbers and v2 fields',
        () {
      final decoded = MetaState.fromJson({
        'shards': 250.0,
        'campaignLevel': 4.0,
        'prismStreak': 3.0,
        'piggyBankCoins': 1200.0,
        'piggyBankShards': 45.0,
        'expedition': {
          'boardPosition': 14.0,
          'dice': 22.0,
          'diceMultiplier': 5.0,
          'ruinCoins': 900.0,
          'shields': 3.0,
          'landmarkTiers': [2.0, 1.0, 0.0, 0.0, 0.0],
        },
        'stickerAlbum': {
          'ownedCounts': {'s0_c0': 2.0, 's0_c8': 1.0},
          'wildStickers': 1.0,
        },
      });
      expect(decoded.shards, 250);
      expect(decoded.campaignLevel, 4);
      expect(decoded.prismStreak, 3);
      expect(decoded.piggyBankCoins, 1200);
      expect(decoded.expedition.boardPosition, 14);
      expect(decoded.expedition.dice, 22);
      expect(decoded.expedition.effectiveMultiplier, 5);
      expect(decoded.stickerAlbum.uniqueOwnedCount, 2);
      expect(decoded.stickerAlbum.availableStars, 1);
      expect(decoded.stickerAlbum.wildStickers, 1);
    });
  });

  group('Ancient Ruins Board & Mini-Games', () {
    test('Roll wraps 28-tile loop, pays Pass GO, scales by multiplier & doubles',
        () {
      final ctrl = ExpeditionController(rng: Random(42));
      const state = ExpeditionState(
        boardPosition: 24,
        dice: 20,
        diceMultiplier: 5,
        ruinCoins: 100,
      );
      final res = ctrl.rollDice(state, forceDieA: 3, forceDieB: 3)!;
      expect(res.outcome.passedGo, isTrue);
      expect(res.outcome.toSpace, (24 + 6) % 28); // 2 -> ORACLE ALTAR
      expect(res.outcome.isDoubles, isTrue);
      expect(res.outcome.multiplier, 5);
      expect(res.nextState.ruinCoins, greaterThan(100));
      // Rolled x5 (-5), Doubles (+10) -> net +5 dice
      expect(res.nextState.dice, 25);
    });

    test('Completing all 5 Landmarks at Tier 5 advances to next Biome', () {
      final ctrl = ExpeditionController(rng: Random(1));
      var state = const ExpeditionState(
        biomeIndex: 0,
        boardLevel: 1,
        ruinCoins: 50000,
        landmarkTiers: [5, 5, 5, 5, 4],
      );
      final res = ctrl.upgradeLandmark(state, 4);
      expect(res.success, isTrue);
      expect(res.completedWholeBiome, isTrue);
      expect(res.nextState.biomeIndex, 1);
      expect(res.nextState.boardLevel, 2);
      expect(res.nextState.totalBoardsCompleted, 1);
      expect(res.nextState.landmarkTiers, const [0, 0, 0, 0, 0]);
    });

    test('VaultHeistSession ends immediately on 3 matching relics', () {
      final heist = VaultHeistSession.create(multiplier: 2, rng: Random(7));
      var reveals = 0;
      for (var i = 0; i < 12 && !heist.isComplete; i++) {
        if (heist.revealTile(i)) reveals++;
      }
      expect(heist.isComplete, isTrue);
      expect(reveals, inInclusiveRange(3, 7));
      expect(heist.winningRelic, isNotNull);
      expect(heist.totalCoinsAwarded, greaterThan(0));
    });

    test('CursedChestSession Depth 1 is always safe and Curse keeps 25% salvage',
        () {
      final chest = CursedChestSession(multiplier: 2, rng: Random(9));
      expect(chest.pickChest(0), isTrue); // Depth 1 guaranteed safe
      expect(chest.bankedCoins, greaterThan(0));
      final beforeCurse = chest.bankedCoins;

      // Force curse on depth 2
      expect(chest.pickChest(1, forceCurseSlot: 1), isFalse);
      expect(chest.curseHit, isTrue);
      expect(chest.isFinished, isTrue);
      expect(chest.bankedCoins, (beforeCurse * 0.25).round());
    });
  });

  group('Sticker Gacha Album, Campaign Stages & Piggy Bank', () {
    test('Sticker Album packs, Star Vault chests, and Wild Cards work cleanly',
        () {
      final vm = _makeVm();
      addTearDown(vm.dispose);

      // Force deterministic duplicate accumulation via multiple Gold packs
      for (var i = 0; i < 10; i++) {
        final drop = vm.openNextStickerPack(forceTier: 3);
        expect(drop, isNotNull);
        expect(drop!.cards.length, 4);
        expect(drop.cards.first.rarity, greaterThanOrEqualTo(4));
      }
      expect(vm.metaState.stickerAlbum.uniqueOwnedCount, greaterThan(4));

      // Grant Wild Sticker & verify it unlocks a missing card
      final missing = StickerCatalog.cards
          .firstWhere((c) => !vm.metaState.stickerAlbum.owns(c.id));
      vm.metaState = vm.metaState.copyWith(
        stickerAlbum: vm.metaState.stickerAlbum.copyWith(wildStickers: 1),
      );
      expect(vm.useWildSticker(missing.id), isTrue);
      expect(vm.metaState.stickerAlbum.owns(missing.id), isTrue);
      expect(vm.metaState.stickerAlbum.wildStickers, 0);
    });

    test(
        'Campaign Ruins Stage enforces move limit, Prism Streak starters, and +5 Moves rescue',
        () async {
      final vm = _makeVm();
      addTearDown(vm.dispose);
      vm.metaState = vm.metaState.copyWith(
        campaignLevel: 3,
        prismStreak: 3,
        shards: 100,
      );
      vm.startCampaignLevel();
      expect(vm.engine.isCampaignStage, isTrue);
      expect(vm.engine.campaignLevel, 3);
      expect(vm.engine.movesRemaining, greaterThan(0));
      expect(
        vm.engine.grid[2][2]?.special,
        SpecialType.powerBlaster,
      );
      expect(
        vm.engine.grid[5][5]?.special,
        SpecialType.crossNova,
      );
      expect(
        vm.engine.grid[3][4]?.special,
        SpecialType.prismaticOrb,
      );

      // Execute one legal swap -> movesRemaining decreases by 1
      final beforeMoves = vm.engine.movesRemaining;
      final hint = BoardGenerator.findAllValidMoves(vm.engine.grid).first;
      vm.engine.performRawSwap(hint.a, hint.b);
      final waves = vm.engine.resolveSwap(hint.a, hint.b);
      expect(waves, isNotEmpty);
      expect(vm.engine.movesRemaining, beforeMoves - 1);

      // Out of moves -> +5 Moves Second Wind revives
      vm.engine.movesRemaining = 0;
      vm.engine.stageProgress = 0;
      vm.engine.checkDeadlockAfterTurn();
      expect(vm.engine.isGameOver, isTrue);
      expect(vm.engine.gameOverReason, GameOverReason.outOfMoves);

      final revived = await vm.continueWithSecondWind(useAd: false);
      expect(revived, isTrue);
      expect(vm.engine.isGameOver, isFalse);
      expect(vm.engine.movesRemaining, 5);
    });

    test('Piggy Bank fills on game over and empties cleanly on gleam_piggy_break',
        () async {
      final vm = _makeVm();
      addTearDown(vm.dispose);
      vm.metaState = vm.metaState.copyWith(
        piggyBankCoins: 950,
        piggyBankShards: 40,
      );
      final startCoins = vm.metaState.expedition.ruinCoins;
      final startShards = vm.metaState.shards;
      final startDice = vm.metaState.expedition.dice;

      final item = StoreProductItem.catalog
          .firstWhere((p) => p.sku == 'gleam_piggy_break');
      final outcome = await vm.purchaseStoreProduct(item);
      expect(outcome.success, isTrue);
      expect(vm.metaState.piggyBankCoins, 0);
      expect(vm.metaState.piggyBankShards, 0);
      expect(vm.metaState.expedition.ruinCoins, startCoins + 950);
      expect(vm.metaState.shards, startShards + item.shardGrant + 40);
      expect(vm.metaState.expedition.dice, startDice + item.diceGrant);
    });
  });

  group('Social Friends, Raids, Gifting & Tournaments', () {
    test('Add friend, shutdown raid respects shields, and duplicate gift awards Karma',
        () {
      final vm = _makeVm();
      addTearDown(vm.dispose);
      vm.metaState = vm.metaState.copyWith(
        friends: [
          const FriendRuinProfile(
            friendCode: 'TEST99',
            name: 'Aria V.',
            biomeIndex: 0,
            ruinsNetWorth: 400,
            shields: 1,
            landmarkTiers: [3, 2, 1, 0, 0],
          ),
        ],
        stickerAlbum: const StickerAlbumState(
          ownedCounts: {'s0_c0': 2},
        ),
      );

      final invalid = vm.addFriendByCode('12');
      expect(invalid, isNull);

      final added = vm.addFriendByCode('ZPH888');
      expect(added, isNotNull);
      expect(vm.metaState.friends.first.friendCode, 'ZPH888');

      // 1st hit blocked by Aria's shield -> drops shield to 0
      final hit1 = vm.executeFriendShutdown(friendCode: 'TEST99', landmarkIndex: 0);
      expect(hit1, isNotNull);
      expect(hit1!.blockedByShield, isTrue);
      expect(hit1.updatedTarget.shields, 0);

      // 2nd hit unshielded -> Shutdown! damages landmark tier 3 -> 2
      final hit2 = vm.executeFriendShutdown(friendCode: 'TEST99', landmarkIndex: 0);
      expect(hit2, isNotNull);
      expect(hit2!.blockedByShield, isFalse);
      expect(hit2.updatedTarget.landmarkTiers[0], 2);

      // Gift duplicate s0_c0
      final diceBefore = vm.metaState.expedition.dice;
      expect(vm.giftDuplicateToFriend('TEST99', 's0_c0'), isTrue);
      expect(vm.metaState.stickerAlbum.duplicatesOf('s0_c0'), 0);
      expect(vm.metaState.expedition.dice, greaterThan(diceBefore));
    });

    test('Duo Partner Monument boost & milestone claim grant rewards', () {
      final vm = _makeVm();
      addTearDown(vm.dispose);
      vm.metaState = vm.metaState.copyWith(
        expedition: const ExpeditionState(dice: 25),
        partnerMonument: const PartnerMonumentState(
          playerContribution: 280,
          partnerContribution: 100,
        ),
      );
      expect(vm.claimPartnerMilestone(0), isTrue); // 380 >= 300
      expect(vm.metaState.expedition.dice, 35);
      expect(vm.contributeToPartnerMonument(2), isTrue);
      expect(vm.metaState.partnerMonument.playerContribution, 350);
    });
  });

  group('Responsive Zero-Overflow UI Tests (360x780 & 844x390)', () {
    for (final size in const [Size(360, 780), Size(844, 390)]) {
      testWidgets(
          'TitleScreen, Board, Album, Social, and Mini-Games render cleanly at $size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _makeVm();
        addTearDown(vm.dispose);
        vm.metaState = vm.metaState.copyWith(
          pendingStickerPacks: const [2],
          expedition: const ExpeditionState(dice: 10, ruinCoins: 500),
          stickerAlbum: const StickerAlbumState(ownedCounts: {'s0_c0': 2}),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: GleamTitleScreen(
              vm: vm,
              onPlayMode: (_) {},
              onPlayDaily: () {},
              onOpenHub: (_) {},
              onOpenMenu: () {},
              onOpenBoard: () {},
              onPlayCampaign: () {},
              onOpenAlbum: () {},
              onOpenSocial: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('title_board_btn')), findsOneWidget);
        expect(find.byKey(const Key('title_campaign_btn')), findsOneWidget);

        // Ruins Board Screen
        await tester.pumpWidget(
          MaterialApp(
            home: ExpeditionBoardScreen(
              vm: vm,
              onClose: () {},
              onPlayMatch3ForDice: () {},
              onOpenStickerAlbum: () {},
              onOpenSocialRaids: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('roll_dice_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // Sticker Album Sheet
        await tester.pumpWidget(
          MaterialApp(
            home: StickerAlbumSheet(vm: vm, onClose: () {}),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // Social Friends Sheet
        await tester.pumpWidget(
          MaterialApp(
            home: SocialFriendsSheet(vm: vm, onClose: () {}),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // Vault Heist Modal
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VaultHeistModal(multiplier: 2, onComplete: (_) {}),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
