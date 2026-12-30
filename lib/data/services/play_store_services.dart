import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'crash_shield_service.dart';

import '../../domain/models/game_mode.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

class StoreProductItem {
  const StoreProductItem({
    required this.sku,
    required this.title,
    required this.description,
    required this.fallbackPrice,
    required this.shardGrant,
    this.hammerGrant = 0,
    this.shuffleGrant = 0,
    this.wandGrant = 0,
    this.diceGrant = 0,
    this.coinGrant = 0,
    this.packTierGrant = 0,
    this.packCountGrant = 1,
    this.wildStickerGrant = 0,
    this.grantsVipAdFree = false,
    this.grantsRoyalPass = false,
    this.isStarterBundle = false,
    this.isPiggyBankBreak = false,
    this.highlightTag,
  });

  final String sku;
  final String title;
  final String description;
  final String fallbackPrice;
  final int shardGrant;
  final int hammerGrant;
  final int shuffleGrant;
  final int wandGrant;
  final int diceGrant;
  final int coinGrant;
  final int packTierGrant;
  final int packCountGrant;
  final int wildStickerGrant;
  final bool grantsVipAdFree;
  final bool grantsRoyalPass;
  final bool isStarterBundle;
  final bool isPiggyBankBreak;
  final String? highlightTag;

  static const List<StoreProductItem> catalog = [
    StoreProductItem(
      sku: 'gleam_starter_bundle',
      title: 'Gleam Starter Bundle',
      description: '250 Shards + 12 Dice + 2 Hammers + 2 Shuffles + 1 Nova Wand',
      fallbackPrice: '\$1.99',
      shardGrant: 250,
      hammerGrant: 2,
      shuffleGrant: 2,
      wandGrant: 1,
      diceGrant: 12,
      coinGrant: 600,
      packTierGrant: 2,
      isStarterBundle: true,
      highlightTag: '80% VALUE',
    ),
    StoreProductItem(
      sku: 'gleam_vip_ad_free',
      title: 'Explorer VIP Pass',
      description: 'Ad-Free Continues + 150 Shards + 15 Dice + 1 Gold Pack',
      fallbackPrice: '\$3.99',
      shardGrant: 150,
      diceGrant: 15,
      packTierGrant: 3,
      grantsVipAdFree: true,
      highlightTag: 'MOST POPULAR',
    ),
    StoreProductItem(
      sku: 'gleam_royal_pass',
      title: 'Royal Season Pass',
      description: 'Unlock 2× Royal Season Chests, +10% Coins & Royal Dice Set',
      fallbackPrice: '\$4.99',
      shardGrant: 180,
      diceGrant: 30,
      coinGrant: 1500,
      packTierGrant: 3,
      grantsRoyalPass: true,
      highlightTag: 'SEASON VIP',
    ),
    StoreProductItem(
      sku: 'gleam_piggy_break',
      title: 'Break Piggy Bank',
      description: 'Claim all banked Ruin Coins & Shards + 25 Bonus Dice',
      fallbackPrice: '\$2.99',
      shardGrant: 40,
      diceGrant: 25,
      isPiggyBankBreak: true,
      highlightTag: '3× BANKED',
    ),
    StoreProductItem(
      sku: 'gleam_shards_120',
      title: 'Crystal Pouch',
      description: '120 Gleam Shards + 6 Ruin Dice',
      fallbackPrice: '\$0.99',
      shardGrant: 120,
      diceGrant: 6,
    ),
    StoreProductItem(
      sku: 'gleam_dice_80',
      title: 'Expedition Dice Cache',
      description: '80 Board Dice + 1,200 Coins + 1 Emerald Relic Pack',
      fallbackPrice: '\$4.99',
      shardGrant: 80,
      diceGrant: 80,
      coinGrant: 1200,
      packTierGrant: 2,
      highlightTag: 'ROLLS + PACK',
    ),
    StoreProductItem(
      sku: 'gleam_shards_450',
      title: 'Prismatic Chest',
      description: '450 Gleam Shards + 35 Dice + 1 Nova Wand',
      fallbackPrice: '\$4.99',
      shardGrant: 450,
      wandGrant: 1,
      diceGrant: 35,
      highlightTag: '+25% BONUS',
    ),
    StoreProductItem(
      sku: 'gleam_shards_1200',
      title: 'Sovereign Vault',
      description: '1,200 Shards + 90 Dice + 3 Full Boosters + 1 Gold Pack',
      fallbackPrice: '\$9.99',
      shardGrant: 1200,
      hammerGrant: 3,
      shuffleGrant: 3,
      wandGrant: 3,
      diceGrant: 90,
      coinGrant: 3500,
      packTierGrant: 3,
    ),
    StoreProductItem(
      sku: 'gleam_ruins_crown_2499',
      title: 'Pharaoh Coffer',
      description: '3,500 Shards + 220 Dice + 12,000 Coins + 2 Gold Packs',
      fallbackPrice: '\$24.99',
      shardGrant: 3500,
      hammerGrant: 5,
      shuffleGrant: 5,
      wandGrant: 4,
      diceGrant: 220,
      coinGrant: 12000,
      packTierGrant: 3,
      packCountGrant: 2,
      highlightTag: 'HOT BUNDLE',
    ),
    StoreProductItem(
      sku: 'gleam_sovereign_9999',
      title: 'Eternity Treasury',
      description: '16,000 Shards + 1,000 Dice + 65,000 Coins + 5 Gold Packs + 1 Wild Card',
      fallbackPrice: '\$99.99',
      shardGrant: 16000,
      hammerGrant: 12,
      shuffleGrant: 12,
      wandGrant: 10,
      diceGrant: 1000,
      coinGrant: 65000,
      packTierGrant: 3,
      packCountGrant: 5,
      wildStickerGrant: 1,
      highlightTag: 'BEST VALUE',
    ),
  ];
}

enum RewardPlacement {
  secondWindContinue,
  vaultFreeShards,
  wheelBonusSpin,
}

class PurchaseOutcome {
  const PurchaseOutcome({
    required this.success,
    required this.usedSandboxFallback,
    required this.message,
  });

  final bool success;
  final bool usedSandboxFallback;
  final String message;
}

/// Hybrid Google Play Billing service with automatic local sandbox fallback
/// when running outside Play Store / headless tests.
class BillingService {
  BillingService({this.allowSandboxFallback = true});

  final bool allowSandboxFallback;
  bool _initialized = false;
  bool _storeAvailable = false;
  final Map<String, ProductDetails> _liveProducts = {};
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  void Function(String sku)? _onVerifiedPurchase;

  bool get isStoreConnected => _storeAvailable;

  String displayPriceFor(StoreProductItem item) =>
      _liveProducts[item.sku]?.price ?? item.fallbackPrice;

  Future<void> initialize({
    required void Function(String sku) onVerifiedPurchase,
    bool safeMode = false,
  }) async {
    _onVerifiedPurchase = onVerifiedPurchase;
    if (_initialized) return;
    _initialized = true;
    if (safeMode || kIsWeb || _isFlutterTest) return;

    try {
      final available = await InAppPurchase.instance
          .isAvailable()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      _storeAvailable = available;
      if (!available) return;

      _purchaseSub = InAppPurchase.instance.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object e, StackTrace st) {
          CrashShieldService.reportSilentError(e, st);
        },
      );

      final skus = StoreProductItem.catalog.map((e) => e.sku).toSet();
      final response = await InAppPurchase.instance
          .queryProductDetails(skus)
          .timeout(const Duration(seconds: 6));
      for (final p in response.productDetails) {
        _liveProducts[p.id] = p;
      }
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
      _storeAvailable = false;
    }
  }

  void _handlePurchaseUpdates(List<PurchaseDetails> purchases) {
    for (final details in purchases) {
      if (details.status == PurchaseStatus.purchased ||
          details.status == PurchaseStatus.restored) {
        try {
          _onVerifiedPurchase?.call(details.productID);
        } catch (e, st) {
          CrashShieldService.reportSilentError(e, st);
        }
        if (details.pendingCompletePurchase) {
          InAppPurchase.instance.completePurchase(details).catchError(
            (Object e, StackTrace st) => CrashShieldService.reportSilentError(e, st),
          );
        }
      }
    }
  }

  Future<PurchaseOutcome> purchase(StoreProductItem item) async {
    final live = _liveProducts[item.sku];
    if (_storeAvailable && live != null) {
      try {
        final param = PurchaseParam(productDetails: live);
        final launched = await (item.grantsVipAdFree ||
                    item.grantsRoyalPass ||
                    item.isStarterBundle
                ? InAppPurchase.instance.buyNonConsumable(purchaseParam: param)
                : InAppPurchase.instance.buyConsumable(purchaseParam: param))
            .timeout(const Duration(seconds: 8), onTimeout: () => false);
        return PurchaseOutcome(
          success: launched,
          usedSandboxFallback: false,
          message: launched
              ? 'Opening Google Play checkout...'
              : 'Play checkout canceled.',
        );
      } catch (_) {}
    }

    if (allowSandboxFallback) {
      return PurchaseOutcome(
        success: true,
        usedSandboxFallback: true,
        message: 'Unlocked ${item.title} (Sandbox Mode)',
      );
    }

    return const PurchaseOutcome(
      success: false,
      usedSandboxFallback: false,
      message: 'Google Play Billing unavailable.',
    );
  }

  Future<void> restorePurchases() async {
    if (!_storeAvailable) return;
    try {
      await InAppPurchase.instance
          .restorePurchases()
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  void dispose() {
    _purchaseSub?.cancel();
  }
}

/// Hybrid AdMob Rewarded Ad service (zero forced mid-game ads) using
/// official Google Test Rewarded Unit ID until replaced for production release.
class AdService {
  // Google official Android Rewarded Test Ad Unit ID
  static const String androidTestRewardedUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  bool _initialized = false;
  bool _safeMode = false;
  RewardedAd? _rewardedAd;
  bool _loading = false;

  Future<void> initialize({bool safeMode = false}) async {
    _safeMode = safeMode;
    if (_initialized || safeMode || kIsWeb || _isFlutterTest) return;
    _initialized = true;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (_safeMode) return;
      await MobileAds.instance
          .initialize()
          .timeout(const Duration(seconds: 6));
      preloadRewardedAd();
    } catch (_) {
      _initialized = false;
    }
  }

  void preloadRewardedAd() {
    if (!_initialized || _safeMode || _loading || _rewardedAd != null) return;
    _loading = true;
    try {
      RewardedAd.load(
        adUnitId: androidTestRewardedUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _loading = false;
          },
          onAdFailedToLoad: (_) {
            _rewardedAd = null;
            _loading = false;
          },
        ),
      );
    } catch (_) {
      _loading = false;
    }
  }

  Future<bool> showRewardedAd(
    RewardPlacement placement, {
    required bool vipAdFree,
  }) async {
    if (vipAdFree || _safeMode) return true;

    final ad = _rewardedAd;
    if (ad != null && !_isFlutterTest) {
      final completer = Completer<bool>();
      var earned = false;
      try {
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (a) {
            try {
              a.dispose();
            } catch (_) {}
            _rewardedAd = null;
            preloadRewardedAd();
            if (!completer.isCompleted) completer.complete(earned);
          },
          onAdFailedToShowFullScreenContent: (a, _) {
            try {
              a.dispose();
            } catch (_) {}
            _rewardedAd = null;
            preloadRewardedAd();
            if (!completer.isCompleted) completer.complete(true);
          },
        );
        await ad
            .show(
              onUserEarnedReward: (_, _) {
                earned = true;
              },
            )
            .timeout(const Duration(seconds: 6));
        return await completer.future
            .timeout(const Duration(seconds: 90), onTimeout: () => earned);
      } catch (_) {
        try {
          ad.dispose();
        } catch (_) {}
        _rewardedAd = null;
      }
    }

    // Offline / headless / Safe-Mode fallback rewards cleanly while keeping ad hook ready
    preloadRewardedAd();
    return true;
  }

  void dispose() {
    try {
      _rewardedAd?.dispose();
    } catch (_) {}
    _rewardedAd = null;
  }
}

/// Hybrid Google Play Games Services wrapper for cloud leaderboards & achievements.
class PlayGamesService {
  /// Enable via `--dart-define=PLAY_GAMES_CONFIGURED=true` once the Play
  /// Console Game Project `APP_ID` is added to AndroidManifest.xml.
  static const bool playGamesConfigured = bool.fromEnvironment(
    'PLAY_GAMES_CONFIGURED',
    defaultValue: false,
  );

  bool isSignedIn = false;

  static const Map<GameMode, String> leaderboardIds = {
    GameMode.classic: 'CgkI_gleam_classic_lb',
    GameMode.blitz: 'CgkI_gleam_blitz_lb',
    GameMode.zen: 'CgkI_gleam_zen_lb',
    GameMode.excavation: 'CgkI_gleam_excavation_lb',
    GameMode.iceDefense: 'CgkI_gleam_ice_lb',
    GameMode.cardMatch: 'CgkI_gleam_royal_lb',
  };

  Future<bool> signInSilently({bool safeMode = false}) async {
    if (safeMode || kIsWeb || _isFlutterTest || !playGamesConfigured) {
      return false;
    }
    try {
      await GamesServices.signIn().timeout(const Duration(seconds: 6));
      isSignedIn = true;
      return true;
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
      isSignedIn = false;
      return false;
    }
  }

  Future<void> submitScore(GameMode mode, int score) async {
    if (!playGamesConfigured || !isSignedIn || score <= 0 || _isFlutterTest) {
      return;
    }
    final lbId = leaderboardIds[mode];
    if (lbId == null) return;
    try {
      await GamesServices.submitScore(
        score: Score(androidLeaderboardID: lbId, value: score),
      ).timeout(const Duration(seconds: 6));
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  Future<void> unlockAchievement(String achievementId) async {
    if (!playGamesConfigured || !isSignedIn || _isFlutterTest) return;
    try {
      await GamesServices.unlock(
        achievement: Achievement(androidID: 'ach_$achievementId'),
      ).timeout(const Duration(seconds: 6));
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  Future<bool> showLeaderboards() async {
    if (_isFlutterTest || !playGamesConfigured) return false;
    try {
      if (!isSignedIn) {
        await signInSilently();
      }
      await GamesServices.showLeaderboards()
          .timeout(const Duration(seconds: 6));
      return true;
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
      return false;
    }
  }

  Future<bool> showAchievements() async {
    if (_isFlutterTest || !playGamesConfigured) return false;
    try {
      if (!isSignedIn) {
        await signInSilently();
      }
      await GamesServices.showAchievements()
          .timeout(const Duration(seconds: 6));
      return true;
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
      return false;
    }
  }
}
