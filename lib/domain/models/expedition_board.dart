import 'dart:math';

import 'package:material_ui/material_ui.dart';

enum RuinSpaceType {
  sanctuaryStart,
  coinCache,
  diceShrine,
  shieldBastion,
  vaultHeist,
  cursedChest,
  raidGate,
  stickerPackTile,
  landmarkCorner,
}

class RuinBoardSpace {
  const RuinBoardSpace({
    required this.index,
    required this.title,
    required this.type,
    required this.accent,
    this.baseReward = 0,
  });

  final int index;
  final String title;
  final RuinSpaceType type;
  final Color accent;
  final int baseReward;

  bool get isCorner => index % 7 == 0;
}

class LandmarkDef {
  const LandmarkDef({
    required this.index,
    required this.name,
    required this.subtitle,
    required this.baseCost,
    required this.netWorthPerTier,
  });

  final int index;
  final String name;
  final String subtitle;
  final int baseCost;
  final int netWorthPerTier;

  int costForTier(int currentTier, int boardLevel) {
    final tierScale = 1.0 + currentTier * 0.55;
    final boardScale = 1.0 + (boardLevel - 1) * 0.25;
    return ((baseCost * tierScale * boardScale) / 25).round() * 25;
  }

  int repairCost(int currentTier, int boardLevel) =>
      max(50, (costForTier(max(0, currentTier - 1), boardLevel) * 0.45).round());
}

class RuinBiome {
  const RuinBiome({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.spritePath,
    required this.accent,
    required this.landmarks,
  });

  final int id;
  final String title;
  final String subtitle;
  final String spritePath;
  final Color accent;
  final List<LandmarkDef> landmarks;
}

class ExpeditionBoardCatalog {
  ExpeditionBoardCatalog._();

  static const int trackLength = 28;
  static const int maxShields = 3;
  static const List<int> allowedMultipliers = [1, 2, 5, 10, 20];

  static const List<RuinBoardSpace> spaces = [
    RuinBoardSpace(
      index: 0,
      title: 'SUN SANCTUM',
      type: RuinSpaceType.sanctuaryStart,
      accent: Color(0xFFFFD54F),
      baseReward: 300,
    ),
    RuinBoardSpace(
      index: 1,
      title: 'AMBER CACHE',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFFFFB74D),
      baseReward: 140,
    ),
    RuinBoardSpace(
      index: 2,
      title: 'ORACLE ALTAR',
      type: RuinSpaceType.stickerPackTile,
      accent: Color(0xFFEA80FC),
      baseReward: 1,
    ),
    RuinBoardSpace(
      index: 3,
      title: 'AEGIS PILLAR',
      type: RuinSpaceType.shieldBastion,
      accent: Color(0xFF40E0FF),
      baseReward: 1,
    ),
    RuinBoardSpace(
      index: 4,
      title: 'RIVAL RUIN',
      type: RuinSpaceType.raidGate,
      accent: Color(0xFFFF5252),
      baseReward: 220,
    ),
    RuinBoardSpace(
      index: 5,
      title: 'DICE SHRINE',
      type: RuinSpaceType.diceShrine,
      accent: Color(0xFF00E676),
      baseReward: 3,
    ),
    RuinBoardSpace(
      index: 6,
      title: 'GOLD BASIN',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFFFFD54F),
      baseReward: 180,
    ),
    RuinBoardSpace(
      index: 7,
      title: 'VAULT HEIST',
      type: RuinSpaceType.vaultHeist,
      accent: Color(0xFFFFCA28),
      baseReward: 400,
    ),
    RuinBoardSpace(
      index: 8,
      title: 'JADE URN',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFF69F0AE),
      baseReward: 160,
    ),
    RuinBoardSpace(
      index: 9,
      title: 'CURSED CHEST',
      type: RuinSpaceType.cursedChest,
      accent: Color(0xFFCE93D8),
      baseReward: 250,
    ),
    RuinBoardSpace(
      index: 10,
      title: 'BASTION ARCH',
      type: RuinSpaceType.shieldBastion,
      accent: Color(0xFF40E0FF),
      baseReward: 1,
    ),
    RuinBoardSpace(
      index: 11,
      title: 'GILDED COFFER',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFFFFB300),
      baseReward: 200,
    ),
    RuinBoardSpace(
      index: 12,
      title: 'CHRONO DICE',
      type: RuinSpaceType.diceShrine,
      accent: Color(0xFF00E676),
      baseReward: 4,
    ),
    RuinBoardSpace(
      index: 13,
      title: 'RELIC FOLIO',
      type: RuinSpaceType.stickerPackTile,
      accent: Color(0xFFEA80FC),
      baseReward: 2,
    ),
    RuinBoardSpace(
      index: 14,
      title: 'FATE ALTAR',
      type: RuinSpaceType.landmarkCorner,
      accent: Color(0xFF40C4FF),
      baseReward: 250,
    ),
    RuinBoardSpace(
      index: 15,
      title: 'EMERALD CACHE',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFF00E676),
      baseReward: 175,
    ),
    RuinBoardSpace(
      index: 16,
      title: 'RIVAL GATE',
      type: RuinSpaceType.raidGate,
      accent: Color(0xFFFF5252),
      baseReward: 260,
    ),
    RuinBoardSpace(
      index: 17,
      title: 'WARDEN STONE',
      type: RuinSpaceType.shieldBastion,
      accent: Color(0xFF40E0FF),
      baseReward: 1,
    ),
    RuinBoardSpace(
      index: 18,
      title: 'PHANTOM CRYPT',
      type: RuinSpaceType.cursedChest,
      accent: Color(0xFFAB47BC),
      baseReward: 300,
    ),
    RuinBoardSpace(
      index: 19,
      title: 'SAPPHIRE POOL',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFF40C4FF),
      baseReward: 220,
    ),
    RuinBoardSpace(
      index: 20,
      title: 'SKY DICE',
      type: RuinSpaceType.diceShrine,
      accent: Color(0xFF00E676),
      baseReward: 5,
    ),
    RuinBoardSpace(
      index: 21,
      title: 'TEMPLE HEIST',
      type: RuinSpaceType.vaultHeist,
      accent: Color(0xFFFFD54F),
      baseReward: 500,
    ),
    RuinBoardSpace(
      index: 22,
      title: 'MYTHIC SEAL',
      type: RuinSpaceType.stickerPackTile,
      accent: Color(0xFFEA80FC),
      baseReward: 2,
    ),
    RuinBoardSpace(
      index: 23,
      title: 'RUBY MINT',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFFFF5252),
      baseReward: 240,
    ),
    RuinBoardSpace(
      index: 24,
      title: 'SHUTDOWN KEY',
      type: RuinSpaceType.raidGate,
      accent: Color(0xFFFF7043),
      baseReward: 280,
    ),
    RuinBoardSpace(
      index: 25,
      title: 'TITAN SHIELD',
      type: RuinSpaceType.shieldBastion,
      accent: Color(0xFF40E0FF),
      baseReward: 1,
    ),
    RuinBoardSpace(
      index: 26,
      title: 'PRISM DICE',
      type: RuinSpaceType.diceShrine,
      accent: Color(0xFF00E676),
      baseReward: 5,
    ),
    RuinBoardSpace(
      index: 27,
      title: 'TREASURE ARCH',
      type: RuinSpaceType.coinCache,
      accent: Color(0xFFFFD54F),
      baseReward: 260,
    ),
  ];

  static const List<RuinBiome> biomes = [
    RuinBiome(
      id: 0,
      title: 'Sunlit Agora',
      subtitle: 'Gilded marble colonnades & solar fountains',
      spritePath: 'assets/sprites/landmark_agora.png',
      accent: Color(0xFFFFD54F),
      landmarks: [
        LandmarkDef(
          index: 0,
          name: 'Marble Colonnade',
          subtitle: 'Pillared archway of the dawn',
          baseCost: 200,
          netWorthPerTier: 25,
        ),
        LandmarkDef(
          index: 1,
          name: 'Solar Obelisk',
          subtitle: 'Carved spire catching noon rays',
          baseCost: 250,
          netWorthPerTier: 30,
        ),
        LandmarkDef(
          index: 2,
          name: 'Golden Fountain',
          subtitle: 'Aether basin brimming with prism water',
          baseCost: 300,
          netWorthPerTier: 35,
        ),
        LandmarkDef(
          index: 3,
          name: 'Lyceum Rotunda',
          subtitle: 'Scholarly dome inlaid with topaz',
          baseCost: 350,
          netWorthPerTier: 40,
        ),
        LandmarkDef(
          index: 4,
          name: 'Helios Sanctuary',
          subtitle: 'Grand temple crowning the agora',
          baseCost: 425,
          netWorthPerTier: 55,
        ),
      ],
    ),
    RuinBiome(
      id: 1,
      title: 'Sunken Observatory',
      subtitle: 'Coral astrolabes & submerged sapphire arches',
      spritePath: 'assets/sprites/landmark_observatory.png',
      accent: Color(0xFF40E0FF),
      landmarks: [
        LandmarkDef(
          index: 0,
          name: 'Tidal Aqueduct',
          subtitle: 'Bioluminescent channel gate',
          baseCost: 275,
          netWorthPerTier: 35,
        ),
        LandmarkDef(
          index: 1,
          name: 'Coral Astrolabe',
          subtitle: 'Brass rings tracking deep currents',
          baseCost: 325,
          netWorthPerTier: 40,
        ),
        LandmarkDef(
          index: 2,
          name: 'Starlight Dome',
          subtitle: 'Submerged crystal lens vault',
          baseCost: 375,
          netWorthPerTier: 45,
        ),
        LandmarkDef(
          index: 3,
          name: 'Pearl Orrery',
          subtitle: 'Spinning lunar mechanism',
          baseCost: 450,
          netWorthPerTier: 55,
        ),
        LandmarkDef(
          index: 4,
          name: 'Leviathan Vault',
          subtitle: 'Ancient sea-king treasury',
          baseCost: 550,
          netWorthPerTier: 70,
        ),
      ],
    ),
    RuinBiome(
      id: 2,
      title: 'Obsidian Ziggurat',
      subtitle: 'Basalt steps, emerald vines & magma braziers',
      spritePath: 'assets/sprites/landmark_ziggurat.png',
      accent: Color(0xFF00E676),
      landmarks: [
        LandmarkDef(
          index: 0,
          name: 'Basalt Causeway',
          subtitle: 'Carved volcanic stone bridge',
          baseCost: 350,
          netWorthPerTier: 45,
        ),
        LandmarkDef(
          index: 1,
          name: 'Ember Brazier',
          subtitle: 'Eternal ruby flame pedestal',
          baseCost: 425,
          netWorthPerTier: 55,
        ),
        LandmarkDef(
          index: 2,
          name: 'Jade Canopy',
          subtitle: 'Overgrown emerald monolith',
          baseCost: 500,
          netWorthPerTier: 65,
        ),
        LandmarkDef(
          index: 3,
          name: 'Jaguar Spire',
          subtitle: 'Guardian statue of obsidian',
          baseCost: 600,
          netWorthPerTier: 75,
        ),
        LandmarkDef(
          index: 4,
          name: 'Crown Pyre',
          subtitle: 'Apex altar of the ziggurat',
          baseCost: 725,
          netWorthPerTier: 95,
        ),
      ],
    ),
    RuinBiome(
      id: 3,
      title: 'Astral Citadel',
      subtitle: 'Floating violet monoliths & star-forged bridges',
      spritePath: 'assets/sprites/landmark_citadel.png',
      accent: Color(0xFFEA80FC),
      landmarks: [
        LandmarkDef(
          index: 0,
          name: 'Nebula Bridge',
          subtitle: 'Suspended amethyst span',
          baseCost: 450,
          netWorthPerTier: 60,
        ),
        LandmarkDef(
          index: 1,
          name: 'Prism Pylon',
          subtitle: 'Levitation crystal conduit',
          baseCost: 550,
          netWorthPerTier: 75,
        ),
        LandmarkDef(
          index: 2,
          name: 'Star Cloister',
          subtitle: 'Orbital sanctuary colonnade',
          baseCost: 650,
          netWorthPerTier: 85,
        ),
        LandmarkDef(
          index: 3,
          name: 'Void Monolith',
          subtitle: 'Humming harmonic obelisk',
          baseCost: 775,
          netWorthPerTier: 100,
        ),
        LandmarkDef(
          index: 4,
          name: 'Eternity Crown',
          subtitle: 'Celestial heart of Gleam',
          baseCost: 925,
          netWorthPerTier: 125,
        ),
      ],
    ),
  ];

  static RuinBiome biomeAt(int biomeIndex) =>
      biomes[biomeIndex.abs() % biomes.length];

  static RuinBoardSpace spaceAt(int index) =>
      spaces[((index % trackLength) + trackLength) % trackLength];
}

class ExpeditionState {
  const ExpeditionState({
    this.boardPosition = 0,
    this.biomeIndex = 0,
    this.boardLevel = 1,
    this.dice = 15,
    this.diceMultiplier = 1,
    this.ruinCoins = 600,
    this.shields = 2,
    this.landmarkTiers = const [0, 0, 0, 0, 0],
    this.damagedLandmarks = const <int>{},
    this.doubleCoinsRolls = 0,
    this.ruinsNetWorth = 100,
    this.totalBoardsCompleted = 0,
  });

  final int boardPosition;
  final int biomeIndex;
  final int boardLevel;
  final int dice;
  final int diceMultiplier;
  final int ruinCoins;
  final int shields;
  final List<int> landmarkTiers;
  final Set<int> damagedLandmarks;
  final int doubleCoinsRolls;
  final int ruinsNetWorth;
  final int totalBoardsCompleted;

  RuinBiome get currentBiome => ExpeditionBoardCatalog.biomeAt(biomeIndex);
  RuinBoardSpace get currentSpace => ExpeditionBoardCatalog.spaceAt(boardPosition);

  int get effectiveMultiplier {
    for (var i = ExpeditionBoardCatalog.allowedMultipliers.length - 1; i >= 0; i--) {
      final m = ExpeditionBoardCatalog.allowedMultipliers[i];
      if (m <= diceMultiplier && m <= max(1, dice)) {
        return m;
      }
    }
    return 1;
  }

  bool get isBoardComplete {
    if (landmarkTiers.length < 5) return false;
    for (var i = 0; i < 5; i++) {
      if (landmarkTiers[i] < 5 || damagedLandmarks.contains(i)) return false;
    }
    return true;
  }

  int get builtStepsTotal =>
      landmarkTiers.fold<int>(0, (sum, tier) => sum + tier.clamp(0, 5));

  ExpeditionState copyWith({
    int? boardPosition,
    int? biomeIndex,
    int? boardLevel,
    int? dice,
    int? diceMultiplier,
    int? ruinCoins,
    int? shields,
    List<int>? landmarkTiers,
    Set<int>? damagedLandmarks,
    int? doubleCoinsRolls,
    int? ruinsNetWorth,
    int? totalBoardsCompleted,
  }) {
    return ExpeditionState(
      boardPosition: boardPosition ?? this.boardPosition,
      biomeIndex: biomeIndex ?? this.biomeIndex,
      boardLevel: boardLevel ?? this.boardLevel,
      dice: dice ?? this.dice,
      diceMultiplier: diceMultiplier ?? this.diceMultiplier,
      ruinCoins: ruinCoins ?? this.ruinCoins,
      shields: shields ?? this.shields,
      landmarkTiers: landmarkTiers ?? this.landmarkTiers,
      damagedLandmarks: damagedLandmarks ?? this.damagedLandmarks,
      doubleCoinsRolls: doubleCoinsRolls ?? this.doubleCoinsRolls,
      ruinsNetWorth: ruinsNetWorth ?? this.ruinsNetWorth,
      totalBoardsCompleted: totalBoardsCompleted ?? this.totalBoardsCompleted,
    );
  }

  Map<String, Object?> toJson() => {
        'boardPosition': boardPosition,
        'biomeIndex': biomeIndex,
        'boardLevel': boardLevel,
        'dice': dice,
        'diceMultiplier': diceMultiplier,
        'ruinCoins': ruinCoins,
        'shields': shields,
        'landmarkTiers': landmarkTiers,
        'damagedLandmarks': damagedLandmarks.toList(),
        'doubleCoinsRolls': doubleCoinsRolls,
        'ruinsNetWorth': ruinsNetWorth,
        'totalBoardsCompleted': totalBoardsCompleted,
      };

  static int _asInt(Object? v, int fallback, {int minVal = 0}) {
    if (v is int && v >= minVal) return v;
    if (v is num && v.isFinite && v >= minVal) return v.toInt();
    return fallback;
  }

  static ExpeditionState fromJson(Map<String, dynamic> map) {
    final rawTiers = map['landmarkTiers'];
    final tiers = <int>[0, 0, 0, 0, 0];
    if (rawTiers is List) {
      for (var i = 0; i < 5 && i < rawTiers.length; i++) {
        tiers[i] = _asInt(rawTiers[i], 0).clamp(0, 5);
      }
    }
    final rawDamaged = map['damagedLandmarks'];
    final damaged = <int>{};
    if (rawDamaged is List) {
      for (final d in rawDamaged) {
        final idx = _asInt(d, -1, minVal: 0);
        if (idx >= 0 && idx < 5 && tiers[idx] > 0) damaged.add(idx);
      }
    }
    final rawMult = _asInt(map['diceMultiplier'], 1, minVal: 1);
    final safeMult = ExpeditionBoardCatalog.allowedMultipliers.contains(rawMult)
        ? rawMult
        : 1;
    return ExpeditionState(
      boardPosition:
          _asInt(map['boardPosition'], 0) % ExpeditionBoardCatalog.trackLength,
      biomeIndex: _asInt(map['biomeIndex'], 0),
      boardLevel: _asInt(map['boardLevel'], 1, minVal: 1),
      dice: _asInt(map['dice'], 15),
      diceMultiplier: safeMult,
      ruinCoins: _asInt(map['ruinCoins'], 600),
      shields: _asInt(map['shields'], 2).clamp(0, ExpeditionBoardCatalog.maxShields),
      landmarkTiers: tiers,
      damagedLandmarks: damaged,
      doubleCoinsRolls: _asInt(map['doubleCoinsRolls'], 0),
      ruinsNetWorth: _asInt(map['ruinsNetWorth'], 100),
      totalBoardsCompleted: _asInt(map['totalBoardsCompleted'], 0),
    );
  }
}
