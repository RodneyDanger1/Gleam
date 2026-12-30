import 'dart:math';

import '../models/expedition_board.dart';

class RollOutcome {
  const RollOutcome({
    required this.dieA,
    required this.dieB,
    required this.steps,
    required this.isDoubles,
    required this.multiplier,
    required this.fromSpace,
    required this.toSpace,
    required this.passedGo,
    required this.landedSpace,
    required this.coinsDelta,
    required this.diceDelta,
    required this.shardsDelta,
    required this.shieldsDelta,
    required this.stickerPackTier,
    required this.opensVaultHeist,
    required this.opensCursedChest,
    required this.opensRaidTarget,
    required this.headline,
    required this.detail,
  });

  final int dieA;
  final int dieB;
  final int steps;
  final bool isDoubles;
  final int multiplier;
  final int fromSpace;
  final int toSpace;
  final bool passedGo;
  final RuinBoardSpace landedSpace;
  final int coinsDelta;
  final int diceDelta;
  final int shardsDelta;
  final int shieldsDelta;
  final int stickerPackTier;
  final bool opensVaultHeist;
  final bool opensCursedChest;
  final bool opensRaidTarget;
  final String headline;
  final String detail;
}

enum VaultRelicKind { emeraldUrn, rubyCrown, solarIdol }

extension VaultRelicInfo on VaultRelicKind {
  String get title => switch (this) {
        VaultRelicKind.emeraldUrn => 'Emerald Urn',
        VaultRelicKind.rubyCrown => 'Ruby Crown',
        VaultRelicKind.solarIdol => 'Solar Idol',
      };

  int get baseCoins => switch (this) {
        VaultRelicKind.emeraldUrn => 320,
        VaultRelicKind.rubyCrown => 550,
        VaultRelicKind.solarIdol => 900,
      };

  int get baseShards => switch (this) {
        VaultRelicKind.emeraldUrn => 12,
        VaultRelicKind.rubyCrown => 22,
        VaultRelicKind.solarIdol => 38,
      };

  int get stickerPackTier => switch (this) {
        VaultRelicKind.emeraldUrn => 1,
        VaultRelicKind.rubyCrown => 2,
        VaultRelicKind.solarIdol => 3,
      };
}

class VaultHeistSession {
  VaultHeistSession._({
    required this.board,
    required this.revealed,
    required this.multiplier,
  });

  factory VaultHeistSession.create({
    required int multiplier,
    Random? rng,
  }) {
    final random = rng ?? Random();
    final deck = <VaultRelicKind>[
      for (var i = 0; i < 4; i++) VaultRelicKind.emeraldUrn,
      for (var i = 0; i < 4; i++) VaultRelicKind.rubyCrown,
      for (var i = 0; i < 4; i++) VaultRelicKind.solarIdol,
    ]..shuffle(random);
    return VaultHeistSession._(
      board: List<VaultRelicKind>.unmodifiable(deck),
      revealed: List<bool>.filled(12, false),
      multiplier: max(1, multiplier),
    );
  }

  final List<VaultRelicKind> board;
  final List<bool> revealed;
  final int multiplier;
  VaultRelicKind? winningRelic;

  bool get isComplete => winningRelic != null;

  int countRevealed(VaultRelicKind kind) {
    var count = 0;
    for (var i = 0; i < 12; i++) {
      if (revealed[i] && board[i] == kind) count++;
    }
    return count;
  }

  int get totalCoinsAwarded =>
      winningRelic == null ? 0 : winningRelic!.baseCoins * multiplier;

  int get totalShardsAwarded => winningRelic == null
      ? 0
      : winningRelic!.baseShards +
          (multiplier > 1 ? min(14, (sqrt(multiplier) * 2.2).round()) : 0);

  int get packTierAwarded => winningRelic?.stickerPackTier ?? 0;

  bool revealTile(int index) {
    if (isComplete || index < 0 || index >= 12 || revealed[index]) {
      return false;
    }
    revealed[index] = true;
    final kind = board[index];
    if (countRevealed(kind) >= 3) {
      winningRelic = kind;
    }
    return true;
  }
}

class CursedChestSession {
  CursedChestSession({
    required this.multiplier,
    Random? rng,
  }) : _rng = rng ?? Random();

  final int multiplier;
  final Random _rng;

  static const int maxDepth = 5;
  int currentDepth = 0; // 0..4 while active
  int bankedCoins = 0;
  int bankedDice = 0;
  int bestPackTier = 0;
  int? lastPickedIndex;
  int? lastCurseIndex;
  bool curseHit = false;
  bool cashedOut = false;

  bool get isFinished => curseHit || cashedOut || currentDepth >= maxDepth;

  double get hazardChance => currentDepth == 0 ? 0.0 : 1.0 / 3.0;

  /// Picks one of three chests at the current depth (`0`, `1`, or `2`).
  bool pickChest(int choiceIndex, {int? forceCurseSlot}) {
    if (isFinished || choiceIndex < 0 || choiceIndex >= 3) return false;
    lastPickedIndex = choiceIndex;

    final int curseSlot;
    if (currentDepth == 0) {
      // Depth 1 is always a guaranteed win to hook excitement safely.
      curseSlot = -1;
    } else if (forceCurseSlot != null) {
      curseSlot = forceCurseSlot;
    } else {
      curseSlot = _rng.nextInt(3);
    }
    lastCurseIndex = curseSlot;

    if (choiceIndex == curseSlot) {
      curseHit = true;
      bankedCoins = (bankedCoins * 0.25).round(); // Consolation salvage 25%
      bankedDice = 0;
      bestPackTier = 0;
      return false;
    }

    const tierCoins = [140, 240, 400, 680, 1200];
    const tierDice = [2, 3, 4, 6, 10];
    bankedCoins += tierCoins[currentDepth] * multiplier;
    bankedDice += tierDice[currentDepth];
    if (currentDepth >= 2) bestPackTier = max(bestPackTier, 1);
    if (currentDepth >= 4) bestPackTier = max(bestPackTier, 3);
    currentDepth++;
    if (currentDepth >= maxDepth) {
      cashedOut = true;
    }
    return true;
  }

  void cashOut() {
    if (isFinished || bankedCoins <= 0) return;
    cashedOut = true;
  }
}

class LandmarkUpgradeResult {
  const LandmarkUpgradeResult({
    required this.success,
    required this.wasRepair,
    required this.newTier,
    required this.shardsEarned,
    required this.completedWholeBiome,
    required this.nextState,
  });

  final bool success;
  final bool wasRepair;
  final int newTier;
  final int shardsEarned;
  final bool completedWholeBiome;
  final ExpeditionState nextState;
}

class ExpeditionController {
  ExpeditionController({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;

  ({ExpeditionState nextState, RollOutcome outcome})? rollDice(
    ExpeditionState state, {
    int? forceDieA,
    int? forceDieB,
  }) {
    if (state.dice <= 0) return null;
    final mult = state.effectiveMultiplier;
    final dieA = (forceDieA ?? (_rng.nextInt(6) + 1)).clamp(1, 6);
    final dieB = (forceDieB ?? (_rng.nextInt(6) + 1)).clamp(1, 6);
    final steps = dieA + dieB;
    final isDoubles = dieA == dieB;

    final from = state.boardPosition;
    final rawTo = from + steps;
    final passedGo = rawTo >= ExpeditionBoardCatalog.trackLength && from != 0;
    final to = rawTo % ExpeditionBoardCatalog.trackLength;
    final space = ExpeditionBoardCatalog.spaceAt(to);

    final doubleMult = state.doubleCoinsRolls > 0 ? 2 : 1;
    var coinsDelta = passedGo ? (250 * mult * doubleMult) : 0;
    var diceDelta = -mult + (isDoubles ? 2 * mult : 0);
    var shardsDelta = 0;
    var shieldsDelta = 0;
    var packTier = 0;
    var opensHeist = false;
    var opensChest = false;
    var opensRaid = false;
    var nextDoubleRolls = max(0, state.doubleCoinsRolls - 1);
    final nextDamaged = Set<int>.from(state.damagedLandmarks);
    var headline = space.title;
    var detail = '';

    switch (space.type) {
      case RuinSpaceType.sanctuaryStart:
        coinsDelta += space.baseReward * mult * doubleMult;
        shardsDelta += 10;
        detail = 'Landed on Sun Sanctum! +$coinsDelta Coins & +10 Shards';
      case RuinSpaceType.coinCache:
        final gained = space.baseReward * mult * doubleMult;
        coinsDelta += gained;
        detail = 'Unearthed +$gained Ruin Coins${doubleMult > 1 ? ' (2× Active!)' : ''}';
      case RuinSpaceType.diceShrine:
        final rolledDice = space.baseReward * mult;
        diceDelta += rolledDice;
        detail = '+$rolledDice Bonus Dice energized from the shrine!';
      case RuinSpaceType.shieldBastion:
        if (state.shields < ExpeditionBoardCatalog.maxShields) {
          shieldsDelta = 1;
          detail = 'Aegis Shield restored! Landmarks protected.';
        } else {
          final overflowDice = max(1, mult);
          final overflowCoins = 90 * mult * doubleMult;
          diceDelta += overflowDice;
          coinsDelta += overflowCoins;
          detail = 'Shields Full! +$overflowDice Dice & +$overflowCoins Coins';
        }
      case RuinSpaceType.vaultHeist:
        opensHeist = true;
        detail = 'Pick 3 matching relics inside the Temple Vault!';
      case RuinSpaceType.cursedChest:
        opensChest = true;
        detail = 'Dare deeper chests or bank your treasure safely!';
      case RuinSpaceType.raidGate:
        opensRaid = true;
        detail = 'Target a rival ruin for a Shutdown or Heist strike!';
      case RuinSpaceType.stickerPackTile:
        packTier = max(1, space.baseReward);
        final packShards =
            6 + (mult > 1 ? (sqrt(mult) * 1.8).round() : 0);
        shardsDelta += packShards;
        detail = 'Unlocked a Relic Sticker Pack + $packShards✦!';
      case RuinSpaceType.landmarkCorner:
        final roll = _rng.nextInt(3);
        if (roll == 0) {
          nextDoubleRolls += 3;
          coinsDelta += 180 * mult * doubleMult;
          headline = 'FATE: SOLAR MINTAGE';
          detail = '2× Coin Blessing for 3 rolls + ${180 * mult * doubleMult} Coins!';
        } else if (roll == 1 && nextDamaged.isNotEmpty) {
          nextDamaged.clear();
          diceDelta += 4 * mult;
          headline = 'FATE: ARTISAN MEND';
          detail = 'All damaged landmarks repaired + ${4 * mult} Dice!';
        } else {
          packTier = 2;
          diceDelta += 3 * mult;
          headline = 'FATE: PRISM BLESSING';
          detail = 'Emerald Relic Pack + ${3 * mult} Dice!';
        }
    }

    if (isDoubles) {
      detail = 'DOUBLES (+${2 * mult} Dice)! $detail';
    } else if (passedGo && space.type != RuinSpaceType.sanctuaryStart) {
      detail = 'Passed Sanctum (+${250 * mult * doubleMult} Coins)! $detail';
    }

    final nextState = state.copyWith(
      boardPosition: to,
      dice: max(0, state.dice + diceDelta),
      ruinCoins: max(0, state.ruinCoins + coinsDelta),
      shields: (state.shields + shieldsDelta)
          .clamp(0, ExpeditionBoardCatalog.maxShields),
      damagedLandmarks: nextDamaged,
      doubleCoinsRolls: nextDoubleRolls,
      ruinsNetWorth: state.ruinsNetWorth + (passedGo ? 15 : 3),
    );

    return (
      nextState: nextState,
      outcome: RollOutcome(
        dieA: dieA,
        dieB: dieB,
        steps: steps,
        isDoubles: isDoubles,
        multiplier: mult,
        fromSpace: from,
        toSpace: to,
        passedGo: passedGo,
        landedSpace: space,
        coinsDelta: coinsDelta,
        diceDelta: diceDelta,
        shardsDelta: shardsDelta,
        shieldsDelta: shieldsDelta,
        stickerPackTier: packTier,
        opensVaultHeist: opensHeist,
        opensCursedChest: opensChest,
        opensRaidTarget: opensRaid,
        headline: headline,
        detail: detail,
      ),
    );
  }

  LandmarkUpgradeResult upgradeLandmark(
    ExpeditionState state,
    int index, {
    bool rushDiscount = false,
  }) {
    if (index < 0 || index >= 5) {
      return LandmarkUpgradeResult(
        success: false,
        wasRepair: false,
        newTier: 0,
        shardsEarned: 0,
        completedWholeBiome: false,
        nextState: state,
      );
    }

    final biome = state.currentBiome;
    final def = biome.landmarks[index];
    final currentTier = state.landmarkTiers[index];
    final isDamaged = state.damagedLandmarks.contains(index);

    if (isDamaged) {
      final rawCost = def.repairCost(currentTier, state.boardLevel);
      final cost = rushDiscount ? max(1, (rawCost * 3) ~/ 4) : rawCost;
      if (state.ruinCoins < cost) {
        return LandmarkUpgradeResult(
          success: false,
          wasRepair: true,
          newTier: currentTier,
          shardsEarned: 0,
          completedWholeBiome: false,
          nextState: state,
        );
      }
      final nextDamaged = Set<int>.from(state.damagedLandmarks)..remove(index);
      final nextState = state.copyWith(
        ruinCoins: state.ruinCoins - cost,
        damagedLandmarks: nextDamaged,
        ruinsNetWorth: state.ruinsNetWorth + 15,
      );
      return LandmarkUpgradeResult(
        success: true,
        wasRepair: true,
        newTier: currentTier,
        shardsEarned: 8,
        completedWholeBiome: nextState.isBoardComplete,
        nextState: nextState,
      );
    }

    if (currentTier >= 5) {
      return LandmarkUpgradeResult(
        success: false,
        wasRepair: false,
        newTier: currentTier,
        shardsEarned: 0,
        completedWholeBiome: state.isBoardComplete,
        nextState: state,
      );
    }

    final baseCost = def.costForTier(currentTier, state.boardLevel);
    final cost = rushDiscount ? max(1, (baseCost * 3) ~/ 4) : baseCost;
    if (state.ruinCoins < cost) {
      return LandmarkUpgradeResult(
        success: false,
        wasRepair: false,
        newTier: currentTier,
        shardsEarned: 0,
        completedWholeBiome: false,
        nextState: state,
      );
    }

    final nextTiers = List<int>.from(state.landmarkTiers);
    nextTiers[index] = currentTier + 1;
    var nextState = state.copyWith(
      ruinCoins: state.ruinCoins - cost,
      landmarkTiers: nextTiers,
      ruinsNetWorth: state.ruinsNetWorth + def.netWorthPerTier,
    );

    final completed = nextState.isBoardComplete;
    var shardsEarned = 10 + currentTier * 3;
    if (completed) {
      shardsEarned += 60;
      nextState = nextState.copyWith(
        biomeIndex: (nextState.biomeIndex + 1) % ExpeditionBoardCatalog.biomes.length,
        boardLevel: nextState.boardLevel + 1,
        dice: nextState.dice + 15,
        ruinCoins: nextState.ruinCoins + 450,
        landmarkTiers: const [0, 0, 0, 0, 0],
        damagedLandmarks: const <int>{},
        ruinsNetWorth: nextState.ruinsNetWorth + 120,
        totalBoardsCompleted: nextState.totalBoardsCompleted + 1,
      );
    }

    return LandmarkUpgradeResult(
      success: true,
      wasRepair: false,
      newTier: currentTier + 1,
      shardsEarned: shardsEarned,
      completedWholeBiome: completed,
      nextState: nextState,
    );
  }
}
