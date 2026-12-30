import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/engine/board_generator.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/domain/models/gem_type.dart';
import 'package:prism_cascade/domain/models/meta_progression.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/core/gleam_brand_widgets.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';
import 'package:prism_cascade/ui/features/game/views/widgets/game_over_modal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioChannel = MethodChannel('com.prismcascade/audio');
  const storageChannel = MethodChannel('com.prismcascade/storage');
  const adsChannel = MethodChannel('com.prismcascade/ads');
  const billingChannel = MethodChannel('com.prismcascade/billing');
  const playGamesChannel = MethodChannel('com.prismcascade/play_games');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    messenger.setMockMethodCallHandler(audioChannel, (_) async => null);
    messenger.setMockMethodCallHandler(storageChannel, (_) async => null);
    messenger.setMockMethodCallHandler(adsChannel, (_) async => true);
    messenger.setMockMethodCallHandler(billingChannel, (_) async => null);
    messenger.setMockMethodCallHandler(playGamesChannel, (_) async => null);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(audioChannel, null);
    messenger.setMockMethodCallHandler(storageChannel, null);
    messenger.setMockMethodCallHandler(adsChannel, null);
    messenger.setMockMethodCallHandler(billingChannel, null);
    messenger.setMockMethodCallHandler(playGamesChannel, null);
  });

  GameViewModel makeVm() {
    return GameViewModel(
      repository: GameRepository(storage: StorageService()),
      audioService: AudioService(),
    );
  }

  group('Tier 6 — Meta Rewards, Streak Chests & Codex Math', () {
    test('ModeMasteryHelper computes 0..3 stars across all 6 modes', () {
      for (final mode in GameMode.values) {
        final t = ModeMasteryHelper.thresholdsFor(mode);
        expect(ModeMasteryHelper.starsFor(mode, 0), 0);
        expect(ModeMasteryHelper.starsFor(mode, t[0]), 1);
        expect(ModeMasteryHelper.starsFor(mode, t[1]), 2);
        expect(ModeMasteryHelper.starsFor(mode, t[2]), 3);
      }
    });

    test(
        'MetaState persists colorClears, claimedColorMilestones, and claimedSeasonTiers',
        () {
      final original = const MetaState().copyWith(
        colorClears: const {GemColor.ruby: 125, GemColor.sapphire: 540},
        claimedColorMilestones: const {'ruby_0'},
        claimedSeasonTiers: const {1, 2},
      );
      final roundTrip = MetaState.fromJson(original.toJson());
      expect(roundTrip.colorClearCount(GemColor.ruby), 125);
      expect(roundTrip.colorClearCount(GemColor.sapphire), 540);
      expect(roundTrip.claimedColorMilestones, contains('ruby_0'));
      expect(roundTrip.claimedSeasonTiers, containsAll([1, 2]));
    });

    test(
        'claimSeasonTier grants shards, boosters, bonus spins, and prevents duplicate claims',
        () async {
      final vm = makeVm();
      addTearDown(vm.dispose);

      // Give enough XP to reach >= Lv.3 (250 XP per level)
      vm.metaState = vm.metaState.copyWith(xp: 5000);
      expect(vm.metaState.level, greaterThanOrEqualTo(3));

      final beforeShards = vm.metaState.shards;
      final beforeHammers = vm.metaState.boosterCount(BoosterType.hammer);
      final beforeSpins = vm.metaState.pendingBonusSpins;

      final r1 = await vm.claimSeasonTier(1);
      final r2 = await vm.claimSeasonTier(2);
      final r3 = await vm.claimSeasonTier(3);
      expect(r1, 25);
      expect(r2, 30);
      expect(r3, 25);
      expect(vm.metaState.shards, beforeShards + 80);
      expect(vm.metaState.boosterCount(BoosterType.hammer), beforeHammers + 1);
      expect(vm.metaState.pendingBonusSpins, beforeSpins + 1);

      expect(await vm.claimSeasonTier(2), 0);
      expect(await vm.claimSeasonTier(99), 0);
    });

    test('claimColorMastery grants tiered shard rewards when threshold met',
        () async {
      final vm = makeVm();
      addTearDown(vm.dispose);

      vm.metaState = vm.metaState.copyWith(
        colorClears: const {GemColor.ruby: 110},
      );
      final before = vm.metaState.shards;
      expect(await vm.claimColorMastery(GemColor.ruby, 0), 25);
      expect(vm.metaState.shards, before + 25);
      expect(vm.metaState.claimedColorMilestones, contains('ruby_0'));
      expect(await vm.claimColorMastery(GemColor.ruby, 0), 0);
      expect(await vm.claimColorMastery(GemColor.ruby, 1), 0);
    });

    test('Daily streak Day 3 & Day 7 chests award extra boosters and freeze',
        () async {
      final vm = makeVm();
      addTearDown(vm.dispose);

      final now = DateTime.now().toUtc();
      final yesterday = now.subtract(const Duration(days: 1));
      final yKey =
          '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

      vm.metaState = vm.metaState.copyWith(
        currentStreak: 2,
        lastClaimDateKey: yKey,
      );
      final hammersBefore = vm.metaState.boosterCount(BoosterType.hammer);
      final day3Reward = await vm.claimDailyStreak();
      expect(day3Reward, greaterThan(0));
      expect(vm.metaState.currentStreak, 3);
      expect(vm.metaState.boosterCount(BoosterType.hammer), hammersBefore + 1);

      vm.metaState = vm.metaState.copyWith(
        currentStreak: 6,
        lastClaimDateKey: yKey,
      );
      final wandsBefore = vm.metaState.boosterCount(BoosterType.novaWand);
      final freezesBefore = vm.metaState.streakFreezeCount;
      await vm.claimDailyStreak();
      expect(vm.metaState.currentStreak, 7);
      expect(vm.metaState.boosterCount(BoosterType.novaWand), wandsBefore + 1);
      expect(vm.metaState.streakFreezeCount, freezesBefore + 1);
    });

    test('Real valid swap increments colorClears + flowStreak and decays after idle',
        () {
      final vm = makeVm();
      addTearDown(vm.dispose);
      vm.initialize();

      final moves = BoardGenerator.findAllValidMoves(vm.engine.grid);
      expect(moves, isNotEmpty);
      final move = moves.first;
      final cellSize = 40.0;
      Offset centerOf(int r, int c) =>
          Offset((c + 0.5) * cellSize, (r + 0.5) * cellSize);

      vm.handlePointerDown(centerOf(move.a.row, move.a.col), cellSize * 8);
      vm.handlePointerUp();
      vm.handlePointerDown(centerOf(move.b.row, move.b.col), cellSize * 8);
      vm.handlePointerUp();

      // Drive swap + cascade waves through first resting state
      var ticks = 0;
      while (!vm.isBoardFullyIdle && ticks < 100) {
        vm.tick(0.04);
        ticks++;
      }

      expect(vm.flowStreak, greaterThanOrEqualTo(1));
      final totalColorCleared =
          vm.metaState.colorClears.values.fold<int>(0, (a, b) => a + b);
      expect(totalColorCleared, greaterThanOrEqualTo(3));

      // Advance > 3.2s without matching (clampedDt caps dt at 0.05s) so flowTimer decays to 0
      for (var i = 0; i < 80; i++) {
        vm.tick(0.05);
      }
      expect(vm.flowStreak, 0);
    });
  });

  group('Tier 6 — Title Sanctuary, Brand Crest & Hub Integration', () {
    testWidgets(
      'Splash -> GleamTitleScreen -> Play -> Menu -> Title Screen round-trip without overflow on phone and landscape',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        final vm = makeVm();

        await tester.pumpWidget(
          PrismCascadeApp(
            viewModel: vm,
            showLaunchSplash: true,
            showTitleScreen: true,
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('gleam_splash_overlay')), findsOneWidget);

        // Dismiss splash into interactive Title Screen
        await tester.tap(find.byKey(const Key('gleam_splash_overlay')));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byKey(const Key('gleam_title_screen')), findsOneWidget);
        expect(find.byType(GleamBrandEmblem), findsOneWidget);

        // Open Hub from Title Screen & claim Season Tier Lv.1 + Ruby Codex
        vm.metaState = vm.metaState.copyWith(
          xp: 1200,
          colorClears: const {GemColor.ruby: 120},
        );
        await tester.tap(find.text('Quests'));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_hub_modal')), findsOneWidget);
        expect(find.textContaining('SEASON JOURNEY'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('season_claim_1')));
        await tester.tap(find.byKey(const Key('season_claim_1')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(vm.metaState.claimedSeasonTiers, contains(1));

        await tester.tap(find.text('Vault & Shop'));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.text('7-COLOR CRYSTAL CODEX'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('codex_claim_ruby')));
        await tester.tap(find.byKey(const Key('codex_claim_ruby')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(vm.metaState.claimedColorMilestones, contains('ruby_0'));

        // Close Hub back to Title Screen
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_title_screen')), findsOneWidget);

        // Play Classic from Title Screen CTA
        await tester.tap(find.byKey(const Key('title_play_btn')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('gleam_title_screen')), findsNothing);
        expect(find.byKey(const Key('game_board_surface')), findsOneWidget);

        // Open Menu & return to Title Screen cleanly
        await tester.tap(find.byKey(const Key('menu_button')));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.byKey(const Key('menu_title_screen_btn')));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_title_screen')), findsOneWidget);

        // Verify compact landscape 844x390 renders Title Screen cleanly without overflow
        await tester.binding.setSurfaceSize(const Size(844, 390));
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('gleam_title_screen')), findsOneWidget);
      },
    );

    testWidgets(
      'GameOverModal displays populated Run Rewards Strip cleanly on small phone and landscape',
      (WidgetTester tester) async {
        final vm = makeVm();
        vm.initialize();
        vm.startMode(GameMode.blitz);
        vm.engine.score = 1800;
        vm.engine.remainingSeconds = 0.05;
        vm.tick(0.1);
        expect(vm.engine.isGameOver, isTrue);
        expect(vm.runLpEarned, greaterThanOrEqualTo(10));
        expect(vm.runShardsEarned, greaterThanOrEqualTo(2));

        await tester.binding.setSurfaceSize(const Size(360, 780));
        await tester.pumpWidget(
          MaterialApp(
            home: GameOverModal(
              vm: vm,
              onPlayAgain: () {},
              onOpenMenu: () {},
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('game_over_rewards_strip')), findsOneWidget);
        expect(find.text('+${vm.runLpEarned} LP'), findsOneWidget);
        expect(find.text('+${vm.runShardsEarned}✦'), findsOneWidget);

        await tester.binding.setSurfaceSize(const Size(844, 390));
        await tester.pump();
        expect(find.byKey(const Key('game_over_rewards_strip')), findsOneWidget);
      },
    );
  });
}
