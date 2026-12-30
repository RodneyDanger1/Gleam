import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/repositories/meta_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/crash_shield_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/campaign_blueprint.dart';
import 'package:prism_cascade/domain/engine/expedition_controller.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/models/expedition_board.dart';
import 'package:prism_cascade/domain/models/game_events.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/ui/core/visual_assets.dart';
import 'package:prism_cascade/ui/features/expedition/expedition_board_screen.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/game_over_modal.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/title_screen.dart';
import 'package:prism_cascade/ui/features/meta/help_codex_modal.dart';
import 'package:prism_cascade/ui/features/meta/vault_quests_sheet.dart';
import 'package:prism_cascade/ui/features/social/social_friends_sheet.dart';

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
}

GameViewModel _makeTestVm() {
  final storage = _MemStorage();
  return GameViewModel(
    repository: GameRepository(storage: storage),
    metaRepository: MetaRepository(storage: storage),
    audioService: _QuietAudio(),
    crashShieldService: CrashShieldService(),
  );
}

List<List<Tile?>> _safeGrid() {
  const cols = GemColor.values;
  var id = 1000;
  return List.generate(8, (r) {
    return List.generate(8, (c) {
      // Latin-like non-matching checkerboard across 7 colors
      return Tile(
        id: id++,
        kind: CellKind.gem,
        color: cols[(r * 2 + c) % cols.length],
      );
    });
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tier 9 — Project Lumina v3.0.0 Engine & Obstacles', () {
    test('chainLock blocks direct swap and unlocks cleanly via hammer or match', () {
      final engine = GameEngine()..startCampaignLevel(1);
      engine.grid = _safeGrid();
      engine.grid[3][3] = const Tile(
        id: 50001,
        kind: CellKind.chainLock,
        color: GemColor.ruby,
        hp: 1,
      );

      expect(
        engine.canSwap(const GridCoord(3, 3), const GridCoord(3, 4)),
        isFalse,
      );

      final waves = engine.applyCrystalHammer(const GridCoord(3, 3));
      expect(waves, isNotEmpty);
      final after = engine.grid[3][3];
      expect(after, isNotNull);
      expect(after!.kind, CellKind.gem);
      expect(
        waves.any(
          (w) => w.events.any(
            (e) => e is SoundEffectEvent && e.type == SoundEffectType.chainUnlock,
          ),
        ),
        isTrue,
      );
    });

    test('mirrorPrism deflects cross beams on adjacent match and increments obstacle count', () {
      final engine = GameEngine()..startCampaignLevel(5);
      engine.grid = _safeGrid();
      engine.grid[3][2] = const Tile(
        id: 51001,
        kind: CellKind.mirrorPrism,
        color: GemColor.diamond,
        hp: 1,
      );
      // Set horizontal 3-match at row 3 cols 3..5 triggered by swap (3,3)<->(2,3)
      engine.grid[2][3] = const Tile(id: 51002, kind: CellKind.gem, color: GemColor.topaz);
      engine.grid[3][3] = const Tile(id: 51003, kind: CellKind.gem, color: GemColor.emerald);
      engine.grid[3][4] = const Tile(id: 51004, kind: CellKind.gem, color: GemColor.topaz);
      engine.grid[3][5] = const Tile(id: 51005, kind: CellKind.gem, color: GemColor.topaz);

      const a = GridCoord(2, 3);
      const b = GridCoord(3, 3);
      expect(engine.canSwap(a, b), isTrue);
      engine.performRawSwap(a, b);
      final waves = engine.resolveSwap(a, b);

      expect(engine.campaignObstaclesCleared, greaterThanOrEqualTo(1));
      expect(
        waves.any(
          (w) => w.events.any(
            (e) =>
                e is SoundEffectEvent &&
                e.type == SoundEffectType.mirrorDeflect,
          ),
        ),
        isTrue,
      );
    });

    test('magmaCore hatches into powerBlaster after 2 adjacent hits', () {
      final engine = GameEngine()..startCampaignLevel(4);
      engine.grid = _safeGrid();
      engine.grid[4][4] = const Tile(
        id: 52001,
        kind: CellKind.magmaCore,
        color: GemColor.ruby,
        hp: 2,
      );

      final w1 = engine.applyCrystalHammer(const GridCoord(4, 4));
      expect(w1, isNotEmpty);
      expect(engine.grid[4][4]?.kind, CellKind.magmaCore);
      expect(engine.grid[4][4]?.hp, 1);

      final w2 = engine.applyCrystalHammer(const GridCoord(4, 4));
      expect(w2, isNotEmpty);
      expect(engine.campaignObstaclesCleared, greaterThanOrEqualTo(1));
      expect(engine.grid[4][4]?.kind, CellKind.gem);
      expect(engine.grid[4][4]?.special, SpecialType.powerBlaster);
      expect(
        w2.any(
          (w) => w.events.any(
            (e) => e is SoundEffectEvent && e.type == SoundEffectType.magmaHatch,
          ),
        ),
        isTrue,
      );
    });

    test('CampaignStageBlueprint diversity, BonusTime finale, and Streak Rescue work cleanly', () async {
      final bps = [for (var i = 1; i <= 12; i++) CampaignStageBlueprint.forLevel(i)];
      expect(bps.any((b) => b.objectiveKind == CampaignObjectiveKind.colorQuota), isTrue);
      expect(bps.any((b) => b.objectiveKind == CampaignObjectiveKind.chainRescue), isTrue);
      expect(bps.any((b) => b.isBoss), isTrue);

      final vm = _makeTestVm();
      vm.metaState = vm.metaState.copyWith(shards: 100, prismStreak: 3);
      vm.startCampaignLevel(1);
      vm.engine.stageProgress = vm.engine.stageTarget;
      vm.engine.movesRemaining = 4;
      expect(vm.engine.isCampaignObjectiveMet, isTrue);

      final move = vm.engine.getHintMove()!;
      vm.attemptSwap(move.a, move.b);
      var sawBonusBanner = vm.activeBanner?.text == 'BONUS TIME!';
      for (var i = 0; i < 60 && !sawBonusBanner; i++) {
        vm.tick(0.05);
        if (vm.activeBanner?.text == 'BONUS TIME!') {
          sawBonusBanner = true;
        }
      }
      expect(sawBonusBanner, isTrue);

      // Test Campaign loss + Streak Rescue
      vm.startCampaignLevel(2);
      vm.lostStreakCount = 3;
      final beforeShards = vm.metaState.shards;
      final rescued = await vm.rescueCampaignStreakWithShards();
      expect(rescued, isTrue);
      expect(vm.lostStreakCount, 0);
      expect(vm.metaState.shards, beforeShards - GameViewModel.streakRescueShardCost);
      expect(vm.metaState.prismStreak, greaterThanOrEqualTo(3));
    });

    test('ExpeditionController caps multiplier shard escalation & MetaState v3 migration is backwards compatible', () {
      final session = VaultHeistSession.create(multiplier: 20);
      for (var i = 0; i < 12 && !session.isComplete; i++) {
        session.revealTile(i);
      }
      expect(session.isComplete, isTrue);
      expect(
        session.totalShardsAwarded,
        lessThanOrEqualTo(session.winningRelic!.baseShards + 14),
      );

      final ctrl = ExpeditionController();
      const baseState = ExpeditionState(
        boardPosition: 0,
        dice: 100,
        diceMultiplier: 20,
      );
      for (final spaceIdx in [0, 7, 14, 21]) {
        final sp = ExpeditionBoardCatalog.spaceAt(spaceIdx);
        expect(sp.title, isNotEmpty);
      }
      final roll = ctrl.rollDice(baseState, forceDieA: 3, forceDieB: 4);
      expect(roll, isNotNull);

      // Legacy v1/v2 map migration test
      final migrated = MetaState.fromJson({
        'shards': 250,
        'xp': 900,
        'equippedSkin': 'royalCrown',
        'unlockedSkins': ['classicMineral', 'royalCrown'],
      });
      expect(migrated.shards, 250);
      expect(migrated.equippedSkin, GemSkinId.royalCrown);
      expect(migrated.equippedPawn, PawnSkinId.explorer);
      expect(migrated.equippedDiceSkin, DiceSkinId.ivoryClassic);
      expect(migrated.equippedVfxTheme, VfxThemeId.crystalShards);
      expect(migrated.equippedAvatar, AvatarId.astralMage);
      expect(migrated.equippedTitle, PlayerTitleId.gemInitiate);
      expect(migrated.equippedBackdrop, SanctuaryBackdropId.twilight);
      expect(migrated.royalPassOwned, isFalse);
      expect(migrated.hasCosmeticResonance, isFalse);

      final fullSet = migrated.copyWith(
        unlockedSkins: {...migrated.unlockedSkins, GemSkinId.astralNebula},
        equippedSkin: GemSkinId.astralNebula,
        unlockedThemes: {...migrated.unlockedThemes, BoardThemeId.jadeTemple},
        equippedTheme: BoardThemeId.jadeTemple,
        unlockedPawns: {...migrated.unlockedPawns, PawnSkinId.scarab},
        equippedPawn: PawnSkinId.scarab,
        unlockedDiceSkins: {
          ...migrated.unlockedDiceSkins,
          DiceSkinId.obsidianEmber,
        },
        equippedDiceSkin: DiceSkinId.obsidianEmber,
      );
      final roundTrip = MetaState.fromJson(fullSet.toJson());
      expect(roundTrip.equippedSkin, GemSkinId.astralNebula);
      expect(roundTrip.equippedTheme, BoardThemeId.jadeTemple);
      expect(roundTrip.equippedPawn, PawnSkinId.scarab);
      expect(roundTrip.hasCosmeticResonance, isTrue);
    });
  });

  group('Tier 9 — v3.0.0 UI & Layout Audits (360x780 & 844x390)', () {
    for (final size in const [Size(360, 780), Size(844, 390)]) {
      testWidgets(
        '6-Axis Atelier, Guild Vault, Prize Drop, Board finite step & GameOver v3 render cleanly at $size',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final vm = _makeTestVm();
          vm.metaState = vm.metaState.copyWith(
            shards: 1200,
            xp: 1200,
            royalPassOwned: true,
            prizeDropTokens: 50,
            guildStars: 70,
            piggyBankCoins: 1200,
            piggyBankShards: 35,
            landmarkRushUntilEpochMs:
                DateTime.now().millisecondsSinceEpoch + 300000,
            expedition: vm.metaState.expedition.copyWith(
              dice: 15,
              ruinCoins: 2400,
              damagedLandmarks: {0},
            ),
          );

          expect(VisualAssets.instance.shockwaveRefractProgram, isNull);
          expect(VisualAssets.instance.waterProgram, isNull);
          expect(VisualAssets.instance.gradientBorderProgram, isNull);

          // 1. Gleam Hub Play Hub + Prize Drop + Royal Pass + All 6 Atelier Axes
          await tester.pumpWidget(
            MaterialApp(
              home: VaultQuestsSheet(vm: vm, initialTab: 0, onClose: () {}),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('prize_drop_peg_btn')), findsOneWidget);
          await tester.ensureVisible(find.byKey(const Key('prize_drop_peg_btn')));
          await tester.tap(find.byKey(const Key('prize_drop_peg_btn')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Vault & Shop'));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.text('GEM SKINS'), findsOneWidget);
          expect(find.text('BOARD FRAMES & THEMES'), findsOneWidget);
          expect(find.byKey(const Key('piggy_shatter_btn')), findsOneWidget);
          for (var axis = 0; axis < 6; axis++) {
            final chip = find.byKey(Key('atelier_axis_$axis'));
            expect(chip, findsOneWidget);
            await tester.ensureVisible(chip);
            await tester.tap(chip);
            await tester.pump(const Duration(milliseconds: 30));
            expect(tester.takeException(), isNull);
          }

          // 2. Social Friends Revenge Raid + Guild Vault
          await tester.pumpWidget(
            MaterialApp(
              home: SocialFriendsSheet(vm: vm, onClose: () {}),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Tourney & Duo'));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byKey(const Key('guild_vault_tier_0')), findsOneWidget);
          await tester.tap(find.byKey(const Key('guild_vault_tier_0')));
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);

          // 3. Expedition Board finite pawn stepping settle check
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
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('roll_dice_btn')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 4. Title Screen, GameOver Streak Rescue & Help Codex v3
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
                onOpenHelp: () {},
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);

          vm.startCampaignLevel(1);
          vm.lostStreakCount = 2;
          vm.engine.isGameOver = true;
          vm.engine.gameOverReason = GameOverReason.outOfMoves;
          await tester.pumpWidget(
            MaterialApp(
              home: GameOverModal(vm: vm, onPlayAgain: () {}, onOpenMenu: () {}),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('streak_rescue_btn')), findsOneWidget);

          await tester.pumpWidget(
            MaterialApp(
              home: HelpCodexModal(vm: vm, initialTab: 3, onClose: () {}),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.textContaining('3.0.0'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
