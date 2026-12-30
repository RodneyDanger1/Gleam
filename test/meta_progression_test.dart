import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/repositories/meta_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/play_store_services.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/game_controller.dart';
import 'package:prism_cascade/domain/engine/match_detector.dart';
import 'package:prism_cascade/domain/models/game_events.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/grid_coord.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/splash_loading_overlay.dart';

class _InMemoryStorage extends StorageService {
  final Map<String, String> _map = {};

  @override
  Future<String?> getString(String key) async => _map[key];

  @override
  Future<void> setString(String key, String value) async {
    _map[key] = value;
  }
}

class _SilentAudioService extends AudioService {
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

List<List<Tile?>> _gridFromTokens(List<String> rows) {
  GemColor colorOf(String ch) => switch (ch) {
        'R' => GemColor.ruby,
        'T' => GemColor.topaz,
        'C' => GemColor.citrine,
        'E' => GemColor.emerald,
        'S' => GemColor.sapphire,
        'A' => GemColor.amethyst,
        _ => GemColor.diamond,
      };
  var id = 9000;
  return List.generate(8, (r) {
    final parts = rows[r].trim().split(RegExp(r'\s+'));
    return List.generate(
      8,
      (c) => Tile(id: id++, color: colorOf(parts[c]), kind: CellKind.gem),
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<String> deadlockBase = [
    'R T C E S A D R',
    'E S A D R T C E',
    'T C E S A D R T',
    'A D R T C E S A',
    'C E S A D R T C',
    'D R T C E S A D',
    'S A D R T C E S',
    'R T C E S A D R',
  ];

  group('Gleam 2x2 Quad Detection & Daily Challenge Determinism', () {
    test('MatchDetector detects 2x2 quad as prismSeeker and engine spawns it on swap', () {
      final rows = List<String>.from(deadlockBase);
      rows[0] = 'R R C E S A D R';
      rows[1] = 'R T S D C A E R';
      rows[2] = 'T R E S A D R T';

      final engine = GameEngine()..startNewGame(GameMode.classic);
      engine.grid = _gridFromTokens(rows);

      final a = const GridCoord(1, 1);
      final b = const GridCoord(2, 1);
      expect(engine.canSwap(a, b), isTrue);
      engine.performRawSwap(a, b);

      final clusters = MatchDetector.findMatches(engine.grid);
      expect(clusters.length, 1);
      expect(clusters.first.formation, MatchFormation.quad2x2);

      final waves = engine.resolveSwap(a, b, cascadeStepOverride: 0);
      expect(waves, isNotEmpty);
      expect(waves.first.pointsAwarded, greaterThanOrEqualTo(100));
      final spawned = waves.first.spawnedSpecials.values.toList();
      expect(spawned, isNotEmpty);
      expect(spawned.first.special, SpecialType.prismSeeker);
    });

    test('startDailyChallenge generates identical board for same UTC day', () {
      final date = DateTime.utc(2026, 12, 25);
      final e1 = GameEngine()..startDailyChallenge(date);
      final e2 = GameEngine()..startDailyChallenge(date);

      expect(e1.isDailyChallenge, isTrue);
      expect(e1.dailyChallengeKey, '2026-12-25');
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          expect(e1.grid[r][c]?.color, e2.grid[r][c]?.color);
        }
      }
    });
  });

  group('Gleam Meta Progression, Boosters, Vault, Wheel & Second Wind', () {
    late _InMemoryStorage storage;
    late GameViewModel vm;

    setUp(() async {
      storage = _InMemoryStorage();
      vm = GameViewModel(
        repository: GameRepository(storage: storage),
        metaRepository: MetaRepository(storage: storage),
        audioService: _SilentAudioService(),
        billingService: BillingService(allowSandboxFallback: true),
        adService: AdService(),
        playGamesService: PlayGamesService(),
      );
      await vm.initialize();
    });

    tearDown(() {
      vm.dispose();
    });

    test('Daily Streak awards shards once per day and increments streak', () async {
      final before = vm.metaState.shards;
      final d1 = DateTime.utc(2026, 12, 25);
      final awarded = await vm.claimDailyStreak(d1);
      expect(awarded, MetaState.dailyStreakShards.first);
      expect(vm.metaState.currentStreak, 1);
      expect(vm.metaState.shards, before + awarded);

      // Same-day repeat is rejected
      final secondTry = await vm.claimDailyStreak(d1);
      expect(secondTry, 0);

      // Next consecutive UTC day increments streak to 2
      final d2 = DateTime.utc(2026, 12, 26);
      final day2Award = await vm.claimDailyStreak(d2);
      expect(day2Award, MetaState.dailyStreakShards[1]);
      expect(vm.metaState.currentStreak, 2);
    });

    test('Skins & Themes unlock, equip, and persist across MetaRepository', () async {
      vm.metaState = vm.metaState.copyWith(shards: 500);
      expect(await vm.buySkin(GemSkinId.royalCrown), isTrue);
      expect(vm.metaState.equippedSkin, GemSkinId.royalCrown);
      expect(vm.metaState.unlockedSkins.contains(GemSkinId.royalCrown), isTrue);

      expect(await vm.buyTheme(BoardThemeId.imperialGold), isTrue);
      expect(vm.metaState.equippedTheme, BoardThemeId.imperialGold);

      final reloaded = await MetaRepository(storage: storage).loadMetaState();
      expect(reloaded.equippedSkin, GemSkinId.royalCrown);
      expect(reloaded.equippedTheme, BoardThemeId.imperialGold);
    });

    test('Crystal Hammer, Nova Wand, and Prism Shuffle boosters modify board safely', () async {
      vm.engine.startNewGame(GameMode.classic);
      vm.engine.grid = _gridFromTokens(deadlockBase);

      // Nova Wand upgrades (2,2) to Power-Blaster
      final wandBefore = vm.metaState.boosterCount(BoosterType.novaWand);
      expect(vm.activateBooster(BoosterType.novaWand), isTrue);
      expect(vm.armedBooster, BoosterType.novaWand);

      vm.handlePointerDown(const Offset(100, 100), 320, pointerId: 1);
      vm.handlePointerUp(pointerId: 1, localPos: const Offset(100, 100));
      expect(vm.engine.grid[2][2]?.special, SpecialType.powerBlaster);
      expect(vm.metaState.boosterCount(BoosterType.novaWand), wandBefore - 1);

      // Shuffle keeps specials while generating playable board
      final shufBefore = vm.metaState.boosterCount(BoosterType.shuffle);
      expect(vm.activateBooster(BoosterType.shuffle), isTrue);
      expect(vm.metaState.boosterCount(BoosterType.shuffle), shufBefore - 1);
      expect(vm.engine.validMovesCached, greaterThan(0));
    });

    test('Starter Bundle Sandbox IAP & Second Wind Revive work cleanly', () async {
      final starter = StoreProductItem.catalog.first;
      final out = await vm.purchaseStoreProduct(starter);
      expect(out.success, isTrue);
      expect(vm.metaState.starterPackPurchased, isTrue);
      expect(vm.metaState.shards, greaterThanOrEqualTo(60 + starter.shardGrant));

      // Duplicate starter bundle is prevented
      final out2 = await vm.purchaseStoreProduct(starter);
      expect(out2.success, isFalse);

      // Put engine into GameOver noMoreMoves and revive with Shards
      vm.engine.grid = _gridFromTokens(deadlockBase);
      vm.engine.checkDeadlockAfterTurn();
      expect(vm.engine.isGameOver, isTrue);

      final shardsBefore = vm.metaState.shards;
      expect(await vm.continueWithSecondWind(useAd: false), isTrue);
      expect(vm.engine.isGameOver, isFalse);
      expect(vm.metaState.shards, shardsBefore - GameViewModel.secondWindShardCost);
      expect(vm.engine.validMovesCached, greaterThan(0));
    });

    test('Lucky Wheel & Leagues build rivals cleanly', () {
      final d = DateTime.utc(2026, 12, 25);
      final reward = vm.spinLuckyWheelSync(d);
      expect(reward, isNotNull);
      expect(vm.spinLuckyWheelSync(d), isNull);

      final rivals = vm.metaState.buildLeagueRivals();
      expect(rivals.any((r) => r.isPlayer), isTrue);
      expect(rivals.length, 5);
    });
  });

  group('Gleam Splash & Hub Modal UI', () {
    testWidgets('SplashLoadingOverlay renders GLEAM and dismisses on tap', (tester) async {
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SplashLoadingOverlay(
              onFinished: () => finished = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('gleam_splash_overlay')), findsOneWidget);
      expect(find.text('GLEAM'), findsOneWidget);

      await tester.tap(find.byKey(const Key('gleam_splash_overlay')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(finished, isTrue);
    });

    testWidgets('Opening Vault & Quests modal allows tab switching and free shard collection', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('prism_cascade/audio'),
        (_) async => null,
      );

      final storage = _InMemoryStorage();
      final vm = GameViewModel(
        repository: GameRepository(storage: storage),
        metaRepository: MetaRepository(storage: storage),
        audioService: _SilentAudioService(),
        billingService: BillingService(allowSandboxFallback: true),
        adService: AdService(),
        playGamesService: PlayGamesService(),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(PrismCascadeApp(viewModel: vm));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'initial mount overflow');

      final vaultBtn = find.byKey(const Key('open_vault_button'));
      expect(vaultBtn, findsOneWidget);
      await tester.tap(vaultBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: 'Vault tab overflow');

      expect(find.byKey(const Key('gleam_hub_modal')), findsOneWidget);
      expect(find.byKey(const Key('vault_free_shards_btn')), findsOneWidget);

      final initialShards = vm.metaState.shards;
      await tester.tap(find.byKey(const Key('vault_free_shards_btn')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(vm.metaState.shards, initialShards + 25);

      // Switch to Play Hub and Leagues tabs
      await tester.tap(find.text('Play Hub'));
      await tester.pump();
      expect(find.text('DAILY MISSIONS'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Play Hub tab overflow');

      await tester.tap(find.text('Leagues'));
      await tester.pump();
      expect(find.text('DIVISION RIVALS STANDINGS'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Leagues tab overflow');
    });

    testWidgets(
      'PrismCascadeApp cold launch (showLaunchSplash: true) dismisses splash and exposes playable board',
      (tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('prism_cascade/audio'),
          (_) async => null,
        );

        final storage = _InMemoryStorage();
        final vm = GameViewModel(
          repository: GameRepository(storage: storage),
          metaRepository: MetaRepository(storage: storage),
          audioService: _SilentAudioService(),
          billingService: BillingService(allowSandboxFallback: true),
          adService: AdService(),
          playGamesService: PlayGamesService(),
        );

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          PrismCascadeApp(viewModel: vm, showLaunchSplash: true),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byKey(const Key('gleam_splash_overlay')), findsOneWidget);
        expect(find.text('GLEAM'), findsOneWidget);

        // Advance past holdDuration (950ms) + fade out (260ms)
        await tester.pump(const Duration(milliseconds: 1000));
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byKey(const Key('gleam_splash_overlay')), findsNothing);
        expect(find.byKey(const Key('game_board_surface')), findsOneWidget);
        expect(vm.isBoardFullyIdle, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
