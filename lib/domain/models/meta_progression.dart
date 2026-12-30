import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/services/social_cloud_service.dart';
import 'expedition_board.dart';
import 'game_mode.dart';
import 'gem_type.dart';
import 'sticker_album.dart';

enum GemSkinId {
  classicMineral,
  royalCrown,
  cyberHolo,
  moltenCore,
  astralNebula,
  sakuraPorcelain,
}

extension GemSkinInfo on GemSkinId {
  String get title => switch (this) {
        GemSkinId.classicMineral => 'Mineral Facets',
        GemSkinId.royalCrown => 'Royal Crown Cut',
        GemSkinId.cyberHolo => 'Cyber Holo-Glass',
        GemSkinId.moltenCore => 'Molten Ember Cut',
        GemSkinId.astralNebula => 'Astral Nebula Cut',
        GemSkinId.sakuraPorcelain => 'Sakura Porcelain',
      };

  String get subtitle => switch (this) {
        GemSkinId.classicMineral => 'Classic crisp jeweler refraction',
        GemSkinId.royalCrown => 'Filigree gold rims & crown tables',
        GemSkinId.cyberHolo => 'Luminous neon prism circuit lines',
        GemSkinId.moltenCore => 'Dark obsidian edge & glowing core',
        GemSkinId.astralNebula => 'Starlight galaxy core & cosmic flecks',
        GemSkinId.sakuraPorcelain => 'Pearlescent porcelain lacquer & gold inlay',
      };

  int get shardCost => switch (this) {
        GemSkinId.classicMineral => 0,
        GemSkinId.royalCrown => 120,
        GemSkinId.cyberHolo => 200,
        GemSkinId.moltenCore => 280,
        GemSkinId.astralNebula => 360,
        GemSkinId.sakuraPorcelain => 420,
      };
}

enum BoardThemeId {
  cosmicObsidian,
  imperialGold,
  frostspire,
  neonPrism,
  jadeTemple,
  pharaohSands,
}

extension BoardThemeInfo on BoardThemeId {
  String get title => switch (this) {
        BoardThemeId.cosmicObsidian => 'Cosmic Obsidian',
        BoardThemeId.imperialGold => 'Imperial Sanctuary',
        BoardThemeId.frostspire => 'Glacier Frostspire',
        BoardThemeId.neonPrism => 'Neon Cyber-Prism',
        BoardThemeId.jadeTemple => 'Sunken Jade Temple',
        BoardThemeId.pharaohSands => 'Pharaoh Solar Sands',
      };

  String get subtitle => switch (this) {
        BoardThemeId.cosmicObsidian => 'Deep nebula slate & astral silver',
        BoardThemeId.imperialGold => 'Burnished temple gold & royal velvet',
        BoardThemeId.frostspire => 'Glacial sapphire ice & aurora mist',
        BoardThemeId.neonPrism => 'Synth cyan titanium & hyper-glow',
        BoardThemeId.jadeTemple => 'Moss-carved emerald stone & lagoon sheen',
        BoardThemeId.pharaohSands => 'Warm sandstone reliefs & lapis inlays',
      };

  int get shardCost => switch (this) {
        BoardThemeId.cosmicObsidian => 0,
        BoardThemeId.imperialGold => 150,
        BoardThemeId.frostspire => 220,
        BoardThemeId.neonPrism => 320,
        BoardThemeId.jadeTemple => 400,
        BoardThemeId.pharaohSands => 480,
      };

  List<Color> get frameGradient => switch (this) {
        BoardThemeId.cosmicObsidian => const [
            Color(0xFFA7BFE8),
            Color(0xFF28375A),
            Color(0xFF7B93BA),
          ],
        BoardThemeId.imperialGold => const [
            Color(0xFFFFE082),
            Color(0xFF6D4C11),
            Color(0xFFFFB300),
          ],
        BoardThemeId.frostspire => const [
            Color(0xFFE0F7FA),
            Color(0xFF1F4E79),
            Color(0xFF40C4FF),
          ],
        BoardThemeId.neonPrism => const [
            Color(0xFF18FFFF),
            Color(0xFF291447),
            Color(0xFFE040FB),
          ],
        BoardThemeId.jadeTemple => const [
            Color(0xFF80CBC4),
            Color(0xFF114B43),
            Color(0xFF26A69A),
          ],
        BoardThemeId.pharaohSands => const [
            Color(0xFFFFE082),
            Color(0xFF4A2E14),
            Color(0xFF1E88E5),
          ],
      };

  Color get filigreeColor => switch (this) {
        BoardThemeId.cosmicObsidian => const Color(0xFF64B5F6),
        BoardThemeId.imperialGold => const Color(0xFFFFD54F),
        BoardThemeId.frostspire => const Color(0xFF80DEEA),
        BoardThemeId.neonPrism => const Color(0xFFEA80FC),
        BoardThemeId.jadeTemple => const Color(0xFF64FFDA),
        BoardThemeId.pharaohSands => const Color(0xFFFFCA28),
      };

  Color get cellDark => switch (this) {
        BoardThemeId.cosmicObsidian => const Color(0xD9121829),
        BoardThemeId.imperialGold => const Color(0xD91B1426),
        BoardThemeId.frostspire => const Color(0xD90E1C30),
        BoardThemeId.neonPrism => const Color(0xD9130D24),
        BoardThemeId.jadeTemple => const Color(0xD90B2120),
        BoardThemeId.pharaohSands => const Color(0xD9201712),
      };

  Color get cellLight => switch (this) {
        BoardThemeId.cosmicObsidian => const Color(0xD91E263D),
        BoardThemeId.imperialGold => const Color(0xD929203A),
        BoardThemeId.frostspire => const Color(0xD9172D4B),
        BoardThemeId.neonPrism => const Color(0xD922163E),
        BoardThemeId.jadeTemple => const Color(0xD9123331),
        BoardThemeId.pharaohSands => const Color(0xD930231A),
      };
}

enum PawnSkinId {
  explorer,
  scarab,
  owl,
  drone,
  crown,
}

extension PawnSkinInfo on PawnSkinId {
  String get title => switch (this) {
        PawnSkinId.explorer => 'Astral Compass Scout',
        PawnSkinId.scarab => 'Royal Gold Scarab',
        PawnSkinId.owl => 'Jade Owl Idol',
        PawnSkinId.drone => 'Holo Prism Drone',
        PawnSkinId.crown => 'Sovereign Crown',
      };

  String get spriteKey => switch (this) {
        PawnSkinId.explorer => 'pawn_explorer',
        PawnSkinId.scarab => 'pawn_scarab',
        PawnSkinId.owl => 'pawn_owl',
        PawnSkinId.drone => 'pawn_drone',
        PawnSkinId.crown => 'pawn_crown',
      };

  Color get glowColor => switch (this) {
        PawnSkinId.explorer => const Color(0xFFFFD54F),
        PawnSkinId.scarab => const Color(0xFF40E0FF),
        PawnSkinId.owl => const Color(0xFF69F0AE),
        PawnSkinId.drone => const Color(0xFFEA80FC),
        PawnSkinId.crown => const Color(0xFFFF5252),
      };

  int get shardCost => switch (this) {
        PawnSkinId.explorer => 0,
        PawnSkinId.scarab => 140,
        PawnSkinId.owl => 220,
        PawnSkinId.drone => 300,
        PawnSkinId.crown => 450,
      };
}

enum DiceSkinId {
  ivoryClassic,
  royalGold,
  frostSapphire,
  obsidianEmber,
  prismaticHolo,
}

extension DiceSkinInfo on DiceSkinId {
  String get title => switch (this) {
        DiceSkinId.ivoryClassic => 'Ivory Classic',
        DiceSkinId.royalGold => 'Burnished Royal Gold',
        DiceSkinId.frostSapphire => 'Frostspire Sapphire',
        DiceSkinId.obsidianEmber => 'Obsidian Molten',
        DiceSkinId.prismaticHolo => 'Prismatic Holo Die',
      };

  Color get faceTint => switch (this) {
        DiceSkinId.ivoryClassic => const Color(0xFFFFFFFF),
        DiceSkinId.royalGold => const Color(0xFFFFD54F),
        DiceSkinId.frostSapphire => const Color(0xFF80D8FF),
        DiceSkinId.obsidianEmber => const Color(0xFFFF8A65),
        DiceSkinId.prismaticHolo => const Color(0xFFEA80FC),
      };

  int get shardCost => switch (this) {
        DiceSkinId.ivoryClassic => 0,
        DiceSkinId.royalGold => 110,
        DiceSkinId.frostSapphire => 180,
        DiceSkinId.obsidianEmber => 250,
        DiceSkinId.prismaticHolo => 360,
      };
}

enum VfxThemeId {
  crystalShards,
  stardustNova,
  royalConfetti,
  arcaneRunes,
}

extension VfxThemeInfo on VfxThemeId {
  String get title => switch (this) {
        VfxThemeId.crystalShards => 'Crystal Shards',
        VfxThemeId.stardustNova => 'Stardust Nova',
        VfxThemeId.royalConfetti => 'Royal Gold Confetti',
        VfxThemeId.arcaneRunes => 'Arcane Glyph Sparks',
      };

  int get shardCost => switch (this) {
        VfxThemeId.crystalShards => 0,
        VfxThemeId.stardustNova => 160,
        VfxThemeId.royalConfetti => 240,
        VfxThemeId.arcaneRunes => 340,
      };
}

enum AvatarId {
  astralMage,
  rubyQueen,
  relicHunter,
  sunPharaoh,
  clockworkAlchemist,
  frostWarden,
  jadeRogue,
  prismEmpress,
}

extension AvatarInfo on AvatarId {
  String get title => switch (this) {
        AvatarId.astralMage => 'Astral Mage',
        AvatarId.rubyQueen => 'Ruby Queen',
        AvatarId.relicHunter => 'Relic Hunter',
        AvatarId.sunPharaoh => 'Sun Pharaoh',
        AvatarId.clockworkAlchemist => 'Clockwork Alchemist',
        AvatarId.frostWarden => 'Frost Warden',
        AvatarId.jadeRogue => 'Jade Shadow',
        AvatarId.prismEmpress => 'Prism Empress',
      };

  String get spriteKey => 'avatar_$index';

  int get shardCost => switch (this) {
        AvatarId.astralMage => 0,
        AvatarId.rubyQueen => 90,
        AvatarId.relicHunter => 130,
        AvatarId.sunPharaoh => 180,
        AvatarId.clockworkAlchemist => 220,
        AvatarId.frostWarden => 270,
        AvatarId.jadeRogue => 320,
        AvatarId.prismEmpress => 420,
      };
}

enum PlayerTitleId {
  gemInitiate,
  prismAlchemist,
  vaultBreaker,
  cascadeSovereign,
  relicArchon,
}

extension PlayerTitleInfo on PlayerTitleId {
  String get title => switch (this) {
        PlayerTitleId.gemInitiate => 'Gem Explorer',
        PlayerTitleId.prismAlchemist => 'Prism Alchemist',
        PlayerTitleId.vaultBreaker => 'Vault Breaker',
        PlayerTitleId.cascadeSovereign => 'Cascade Sovereign',
        PlayerTitleId.relicArchon => 'Relic Archon',
      };

  int get shardCost => switch (this) {
        PlayerTitleId.gemInitiate => 0,
        PlayerTitleId.prismAlchemist => 80,
        PlayerTitleId.vaultBreaker => 160,
        PlayerTitleId.cascadeSovereign => 260,
        PlayerTitleId.relicArchon => 380,
      };
}

enum SanctuaryBackdropId {
  twilight,
  jadeTemple,
  solarSands,
  island,
}

extension SanctuaryBackdropInfo on SanctuaryBackdropId {
  String get title => switch (this) {
        SanctuaryBackdropId.twilight => 'Twilight Temple',
        SanctuaryBackdropId.jadeTemple => 'Sunken Jade Falls',
        SanctuaryBackdropId.solarSands => 'Pharaoh Observatory',
        SanctuaryBackdropId.island => 'Floating Sanctuary',
      };

  String get assetKey => switch (this) {
        SanctuaryBackdropId.twilight => 'ruins_twilight',
        SanctuaryBackdropId.jadeTemple => 'ruins_jade_temple',
        SanctuaryBackdropId.solarSands => 'ruins_solar_sands',
        SanctuaryBackdropId.island => 'ruins_board_island',
      };

  int get shardCost => switch (this) {
        SanctuaryBackdropId.twilight => 0,
        SanctuaryBackdropId.jadeTemple => 150,
        SanctuaryBackdropId.solarSands => 240,
        SanctuaryBackdropId.island => 120,
      };
}

class PrizeDropMilestone {
  const PrizeDropMilestone({
    required this.stage,
    required this.tokensRequired,
    required this.title,
    this.rewardDice = 0,
    this.rewardShards = 0,
    this.rewardCoins = 0,
    this.rewardPackTier = 0,
  });

  final int stage;
  final int tokensRequired;
  final String title;
  final int rewardDice;
  final int rewardShards;
  final int rewardCoins;
  final int rewardPackTier;

  static const List<PrizeDropMilestone> catalog = [
    PrizeDropMilestone(
      stage: 0,
      tokensRequired: 20,
      title: 'Sparkling Dice Drop',
      rewardDice: 8,
      rewardCoins: 350,
    ),
    PrizeDropMilestone(
      stage: 1,
      tokensRequired: 45,
      title: 'Relic Pouch',
      rewardShards: 35,
      rewardPackTier: 1,
    ),
    PrizeDropMilestone(
      stage: 2,
      tokensRequired: 80,
      title: 'Emerald Cache',
      rewardDice: 16,
      rewardShards: 55,
      rewardPackTier: 2,
    ),
    PrizeDropMilestone(
      stage: 3,
      tokensRequired: 130,
      title: 'Prism Jackpot Vault',
      rewardDice: 32,
      rewardShards: 120,
      rewardCoins: 1800,
      rewardPackTier: 3,
    ),
  ];
}

class GuildVaultTier {
  const GuildVaultTier({
    required this.tierIndex,
    required this.starsRequired,
    required this.title,
    required this.rewardCoins,
    required this.rewardShards,
    required this.rewardDice,
  });

  final int tierIndex;
  final int starsRequired;
  final String title;
  final int rewardCoins;
  final int rewardShards;
  final int rewardDice;

  static const List<GuildVaultTier> catalog = [
    GuildVaultTier(
      tierIndex: 0,
      starsRequired: 25,
      title: 'Bronze Guild Coffer',
      rewardCoins: 450,
      rewardShards: 20,
      rewardDice: 6,
    ),
    GuildVaultTier(
      tierIndex: 1,
      starsRequired: 60,
      title: 'Sapphire Guild Locker',
      rewardCoins: 950,
      rewardShards: 45,
      rewardDice: 12,
    ),
    GuildVaultTier(
      tierIndex: 2,
      starsRequired: 120,
      title: 'Sovereign Guild Vault',
      rewardCoins: 2400,
      rewardShards: 95,
      rewardDice: 24,
    ),
  ];
}

enum BoosterType {
  hammer,
  shuffle,
  novaWand,
}

extension BoosterInfo on BoosterType {
  String get title => switch (this) {
        BoosterType.hammer => 'Crystal Hammer',
        BoosterType.shuffle => 'Prism Shuffle',
        BoosterType.novaWand => 'Nova Wand',
      };

  String get shortLabel => switch (this) {
        BoosterType.hammer => 'Hammer',
        BoosterType.shuffle => 'Shuffle',
        BoosterType.novaWand => 'Wand',
      };

  String get description => switch (this) {
        BoosterType.hammer => 'Smash any single crystal or rock on tap.',
        BoosterType.shuffle => 'Reshuffle the board while keeping specials.',
        BoosterType.novaWand =>
          'Step-upgrade any crystal: Blaster -> Cross-Nova -> Super-Nova.',
      };

  int get shardCost => switch (this) {
        BoosterType.hammer => 35,
        BoosterType.shuffle => 25,
        BoosterType.novaWand => 45,
      };
}

enum MissionType {
  clearGems,
  triggerSpecials,
  reachCascade3,
  formQuadsOrLines,
  earnPoints,
}

class DailyMission {
  const DailyMission({
    required this.id,
    required this.type,
    required this.title,
    required this.target,
    required this.progress,
    required this.rewardShards,
    required this.claimed,
  });

  final String id;
  final MissionType type;
  final String title;
  final int target;
  final int progress;
  final int rewardShards;
  final bool claimed;

  bool get isComplete => progress >= target;
  double get ratio => (progress / max(1, target)).clamp(0.0, 1.0);

  DailyMission copyWith({
    int? progress,
    bool? claimed,
  }) {
    return DailyMission(
      id: id,
      type: type,
      title: title,
      target: target,
      progress: progress ?? this.progress,
      rewardShards: rewardShards,
      claimed: claimed ?? this.claimed,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'target': target,
        'progress': progress,
        'rewardShards': rewardShards,
        'claimed': claimed,
      };

  static DailyMission fromJson(Map<String, dynamic> map) {
    final typeName = map['type'] as String? ?? MissionType.clearGems.name;
    final type = MissionType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => MissionType.clearGems,
    );
    return DailyMission(
      id: map['id'] as String? ?? 'm_${type.name}',
      type: type,
      title: map['title'] as String? ?? 'Crystal Collector',
      target: (map['target'] as int?) ?? 40,
      progress: (map['progress'] as int?) ?? 0,
      rewardShards: (map['rewardShards'] as int?) ?? 20,
      claimed: (map['claimed'] as bool?) ?? false,
    );
  }
}

class LeagueDivision {
  const LeagueDivision({
    required this.index,
    required this.name,
    required this.minPoints,
    required this.accentColor,
  });

  final int index;
  final String name;
  final int minPoints;
  final Color accentColor;

  static const List<LeagueDivision> tiers = [
    LeagueDivision(
      index: 0,
      name: 'Bronze Facet',
      minPoints: 0,
      accentColor: Color(0xFFCD7F32),
    ),
    LeagueDivision(
      index: 1,
      name: 'Silver Shard',
      minPoints: 250,
      accentColor: Color(0xFFB0C4DE),
    ),
    LeagueDivision(
      index: 2,
      name: 'Gold Crown',
      minPoints: 700,
      accentColor: Color(0xFFFFD54F),
    ),
    LeagueDivision(
      index: 3,
      name: 'Emerald Vanguard',
      minPoints: 1400,
      accentColor: Color(0xFF00E676),
    ),
    LeagueDivision(
      index: 4,
      name: 'Sapphire Paragon',
      minPoints: 2500,
      accentColor: Color(0xFF40C4FF),
    ),
    LeagueDivision(
      index: 5,
      name: 'Diamond Sovereign',
      minPoints: 4200,
      accentColor: Color(0xFFE1F5FE),
    ),
    LeagueDivision(
      index: 6,
      name: 'Gleam Legend',
      minPoints: 7000,
      accentColor: Color(0xFFEA80FC),
    ),
  ];

  static LeagueDivision forPoints(int points) {
    LeagueDivision current = tiers.first;
    for (final t in tiers) {
      if (points >= t.minPoints) {
        current = t;
      }
    }
    return current;
  }

  static LeagueDivision? nextAfter(LeagueDivision current) {
    if (current.index + 1 >= tiers.length) return null;
    return tiers[current.index + 1];
  }
}

class RivalEntry {
  const RivalEntry({
    required this.name,
    required this.points,
    required this.isPlayer,
    required this.division,
  });

  final String name;
  final int points;
  final bool isPlayer;
  final LeagueDivision division;
}

class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.rewardShards,
    required this.targetValue,
    required this.statSelector,
  });

  final String id;
  final String title;
  final String description;
  final int rewardShards;
  final int targetValue;
  final int Function(PlayerStats stats) statSelector;

  static final List<AchievementDef> catalog = [
    AchievementDef(
      id: 'first_spark',
      title: 'First Spark',
      description: 'Play your first round of Gleam.',
      rewardShards: 15,
      targetValue: 1,
      statSelector: (s) => s.gamesPlayed,
    ),
    AchievementDef(
      id: 'gem_artisan',
      title: 'Gem Artisan',
      description: 'Shatter 250 crystals across all modes.',
      rewardShards: 30,
      targetValue: 250,
      statSelector: (s) => s.totalGemsCleared,
    ),
    AchievementDef(
      id: 'crystal_tycoon',
      title: 'Crystal Sovereign',
      description: 'Shatter 1,500 crystals across all modes.',
      rewardShards: 75,
      targetValue: 1500,
      statSelector: (s) => s.totalGemsCleared,
    ),
    AchievementDef(
      id: 'nova_smith',
      title: 'Nova Smith',
      description: 'Forge 15 special power-up crystals.',
      rewardShards: 35,
      targetValue: 15,
      statSelector: (s) => s.totalSpecialsForged,
    ),
    AchievementDef(
      id: 'chain_alchemist',
      title: 'Chain Alchemist',
      description: 'Trigger a 3× cascade combo.',
      rewardShards: 30,
      targetValue: 3,
      statSelector: (s) => s.maxCascade,
    ),
    AchievementDef(
      id: 'unstoppable_storm',
      title: 'Prismatic Storm',
      description: 'Trigger a 5× cascade combo.',
      rewardShards: 80,
      targetValue: 5,
      statSelector: (s) => s.maxCascade,
    ),
    AchievementDef(
      id: 'stage_climber',
      title: 'Stage Conqueror',
      description: 'Clear 5 progressive stages.',
      rewardShards: 50,
      targetValue: 5,
      statSelector: (s) => s.stagesCleared,
    ),
    AchievementDef(
      id: 'quad_hunter',
      title: 'Quad Tactician',
      description: 'Complete 20 four-gem or 2×2 matches.',
      rewardShards: 40,
      targetValue: 20,
      statSelector: (s) => s.totalQuadsFormed,
    ),
  ];
}

class PlayerStats {
  const PlayerStats({
    this.totalScore = 0,
    this.totalGemsCleared = 0,
    this.totalSpecialsForged = 0,
    this.maxCascade = 1,
    this.stagesCleared = 0,
    this.gamesPlayed = 0,
    this.totalQuadsFormed = 0,
  });

  final int totalScore;
  final int totalGemsCleared;
  final int totalSpecialsForged;
  final int maxCascade;
  final int stagesCleared;
  final int gamesPlayed;
  final int totalQuadsFormed;

  PlayerStats copyWith({
    int? totalScore,
    int? totalGemsCleared,
    int? totalSpecialsForged,
    int? maxCascade,
    int? stagesCleared,
    int? gamesPlayed,
    int? totalQuadsFormed,
  }) {
    return PlayerStats(
      totalScore: totalScore ?? this.totalScore,
      totalGemsCleared: totalGemsCleared ?? this.totalGemsCleared,
      totalSpecialsForged: totalSpecialsForged ?? this.totalSpecialsForged,
      maxCascade: maxCascade ?? this.maxCascade,
      stagesCleared: stagesCleared ?? this.stagesCleared,
      gamesPlayed: gamesPlayed ?? this.gamesPlayed,
      totalQuadsFormed: totalQuadsFormed ?? this.totalQuadsFormed,
    );
  }

  Map<String, Object> toJson() => {
        'totalScore': totalScore,
        'totalGemsCleared': totalGemsCleared,
        'totalSpecialsForged': totalSpecialsForged,
        'maxCascade': maxCascade,
        'stagesCleared': stagesCleared,
        'gamesPlayed': gamesPlayed,
        'totalQuadsFormed': totalQuadsFormed,
      };

  static PlayerStats fromJson(Map<String, dynamic> map) {
    return PlayerStats(
      totalScore: (map['totalScore'] as int?) ?? 0,
      totalGemsCleared: (map['totalGemsCleared'] as int?) ?? 0,
      totalSpecialsForged: (map['totalSpecialsForged'] as int?) ?? 0,
      maxCascade: max(1, (map['maxCascade'] as int?) ?? 1),
      stagesCleared: (map['stagesCleared'] as int?) ?? 0,
      gamesPlayed: (map['gamesPlayed'] as int?) ?? 0,
      totalQuadsFormed: (map['totalQuadsFormed'] as int?) ?? 0,
    );
  }
}

class SeasonRewardTier {
  const SeasonRewardTier({
    required this.levelRequired,
    required this.title,
    required this.rewardShards,
    this.boosterReward,
    this.bonusSpinReward = 0,
    this.streakFreezeReward = 0,
  });

  final int levelRequired;
  final String title;
  final int rewardShards;
  final BoosterType? boosterReward;
  final int bonusSpinReward;
  final int streakFreezeReward;

  static const List<SeasonRewardTier> catalog = [
    SeasonRewardTier(
      levelRequired: 1,
      title: 'Prism Spark',
      rewardShards: 25,
    ),
    SeasonRewardTier(
      levelRequired: 2,
      title: 'Refraction Cache',
      rewardShards: 30,
      boosterReward: BoosterType.hammer,
    ),
    SeasonRewardTier(
      levelRequired: 3,
      title: 'Fortune Token',
      rewardShards: 25,
      bonusSpinReward: 1,
    ),
    SeasonRewardTier(
      levelRequired: 5,
      title: 'Lattice Shift',
      rewardShards: 45,
      boosterReward: BoosterType.shuffle,
    ),
    SeasonRewardTier(
      levelRequired: 7,
      title: 'Frost Shield',
      rewardShards: 50,
      streakFreezeReward: 1,
    ),
    SeasonRewardTier(
      levelRequired: 9,
      title: 'Nova Forge',
      rewardShards: 60,
      boosterReward: BoosterType.novaWand,
    ),
    SeasonRewardTier(
      levelRequired: 12,
      title: 'Royal Sovereign',
      rewardShards: 120,
      bonusSpinReward: 1,
    ),
    SeasonRewardTier(
      levelRequired: 15,
      title: 'Ascendant Crown',
      rewardShards: 200,
      boosterReward: BoosterType.novaWand,
      bonusSpinReward: 1,
    ),
  ];
}

class ColorMasteryCatalog {
  static const List<int> targets = [100, 500, 2000];
  static const List<int> rewards = [25, 65, 160];

  static String milestoneKey(GemColor color, int tierIndex) =>
      '${color.name}_$tierIndex';
}

class ModeMasteryHelper {
  static List<int> thresholdsFor(GameMode mode) => switch (mode) {
        GameMode.classic => const [2500, 8000, 20000],
        GameMode.blitz => const [3000, 8500, 18000],
        GameMode.zen => const [2000, 7500, 15000],
        GameMode.excavation => const [2500, 7000, 15000],
        GameMode.iceDefense => const [2500, 7500, 16000],
        GameMode.cardMatch => const [3000, 9000, 20000],
      };

  static int starsFor(GameMode mode, int bestScore) {
    final t = thresholdsFor(mode);
    var stars = 0;
    for (final v in t) {
      if (bestScore >= v) stars++;
    }
    return stars;
  }
}

class MetaState {
  const MetaState({
    this.shards = 60,
    this.xp = 0,
    this.leaguePoints = 0,
    this.currentStreak = 0,
    this.lastClaimDateKey = '',
    this.lastFreeSpinDateKey = '',
    this.lastDailyChallengeKey = '',
    this.dailyChallengeBestScore = 0,
    this.spinCharge = 0,
    this.pendingBonusSpins = 0,
    this.streakFreezeCount = 1,
    this.vipAdFree = false,
    this.royalPassOwned = false,
    this.starterPackPurchased = false,
    this.unlockedSkins = const {GemSkinId.classicMineral},
    this.equippedSkin = GemSkinId.classicMineral,
    this.unlockedThemes = const {BoardThemeId.cosmicObsidian},
    this.equippedTheme = BoardThemeId.cosmicObsidian,
    this.unlockedPawns = const {PawnSkinId.explorer},
    this.equippedPawn = PawnSkinId.explorer,
    this.unlockedDiceSkins = const {DiceSkinId.ivoryClassic},
    this.equippedDiceSkin = DiceSkinId.ivoryClassic,
    this.unlockedVfxThemes = const {VfxThemeId.crystalShards},
    this.equippedVfxTheme = VfxThemeId.crystalShards,
    this.unlockedAvatars = const {AvatarId.astralMage},
    this.equippedAvatar = AvatarId.astralMage,
    this.unlockedTitles = const {PlayerTitleId.gemInitiate},
    this.equippedTitle = PlayerTitleId.gemInitiate,
    this.unlockedBackdrops = const {SanctuaryBackdropId.twilight},
    this.equippedBackdrop = SanctuaryBackdropId.twilight,
    this.boosters = const {
      BoosterType.hammer: 2,
      BoosterType.shuffle: 2,
      BoosterType.novaWand: 1,
    },
    this.stats = const PlayerStats(),
    this.missionDateKey = '',
    this.missions = const [],
    this.claimedAchievements = const {},
    this.colorClears = const {},
    this.claimedColorMilestones = const {},
    this.claimedSeasonTiers = const {},
    this.claimedRoyalTiers = const {},
    this.expedition = const ExpeditionState(),
    this.stickerAlbum = const StickerAlbumState(),
    this.pendingStickerPacks = const [],
    this.campaignLevel = 1,
    this.campaignStars = const {},
    this.claimedCampaignStarChests = const {},
    this.prismStreak = 0,
    this.piggyBankCoins = 0,
    this.piggyBankShards = 0,
    this.friendCode = '',
    this.friends = const [],
    this.tournamentPoints = 0,
    this.partnerMonument = const PartnerMonumentState(),
    this.prizeDropTokens = 0,
    this.prizeDropClaimedStage = 0,
    this.guildStars = 12,
    this.claimedGuildTiers = const {},
    this.landmarkRushUntilEpochMs = 0,
  });

  final int shards;
  final int xp;
  final int leaguePoints;
  final int currentStreak;
  final String lastClaimDateKey;
  final String lastFreeSpinDateKey;
  final String lastDailyChallengeKey;
  final int dailyChallengeBestScore;
  final int spinCharge; // 0..99 cross-run Lucky Wheel charge
  final int pendingBonusSpins; // Earned full wheel charges
  final int streakFreezeCount; // Protects Daily Streak if a day is missed
  final bool vipAdFree;
  final bool royalPassOwned;
  final bool starterPackPurchased;
  final Set<GemSkinId> unlockedSkins;
  final GemSkinId equippedSkin;
  final Set<BoardThemeId> unlockedThemes;
  final BoardThemeId equippedTheme;
  final Set<PawnSkinId> unlockedPawns;
  final PawnSkinId equippedPawn;
  final Set<DiceSkinId> unlockedDiceSkins;
  final DiceSkinId equippedDiceSkin;
  final Set<VfxThemeId> unlockedVfxThemes;
  final VfxThemeId equippedVfxTheme;
  final Set<AvatarId> unlockedAvatars;
  final AvatarId equippedAvatar;
  final Set<PlayerTitleId> unlockedTitles;
  final PlayerTitleId equippedTitle;
  final Set<SanctuaryBackdropId> unlockedBackdrops;
  final SanctuaryBackdropId equippedBackdrop;
  final Map<BoosterType, int> boosters;
  final PlayerStats stats;
  final String missionDateKey;
  final List<DailyMission> missions;
  final Set<String> claimedAchievements;
  final Map<GemColor, int> colorClears;
  final Set<String> claimedColorMilestones;
  final Set<int> claimedSeasonTiers;
  final Set<int> claimedRoyalTiers;
  final ExpeditionState expedition;
  final StickerAlbumState stickerAlbum;
  final List<int> pendingStickerPacks;
  final int campaignLevel;
  final Map<int, int> campaignStars;
  final Set<int> claimedCampaignStarChests;
  final int prismStreak;
  final int piggyBankCoins;
  final int piggyBankShards;
  final String friendCode;
  final List<FriendRuinProfile> friends;
  final int tournamentPoints;
  final PartnerMonumentState partnerMonument;
  final int prizeDropTokens;
  final int prizeDropClaimedStage;
  final int guildStars;
  final Set<int> claimedGuildTiers;
  final int landmarkRushUntilEpochMs;

  static const int piggyBankCoinCap = 2500;
  static const int piggyBankShardCap = 250;

  int get level => (xp ~/ 250) + 1;
  int get xpInCurrentLevel => xp % 250;
  double get levelProgress => (xpInCurrentLevel / 250.0).clamp(0.0, 1.0);
  double get spinChargeRatio => (spinCharge / 100.0).clamp(0.0, 1.0);
  LeagueDivision get division => LeagueDivision.forPoints(leaguePoints);
  int colorClearCount(GemColor c) => colorClears[c] ?? 0;
  int starsForStage(int stage) => (campaignStars[stage] ?? 0).clamp(0, 3);
  int get totalCampaignStars =>
      campaignStars.values.fold<int>(0, (sum, s) => sum + s.clamp(0, 3));

  bool isLandmarkRushActive([DateTime? now]) {
    final ms = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return landmarkRushUntilEpochMs > ms;
  }

  /// Purely cosmetic prestige synergy when all 4 showcase slots are customized
  /// beyond starter equipment (zero Ranked gameplay advantage).
  bool get hasCosmeticResonance =>
      equippedSkin != GemSkinId.classicMineral &&
      equippedTheme != BoardThemeId.cosmicObsidian &&
      equippedPawn != PawnSkinId.explorer &&
      equippedDiceSkin != DiceSkinId.ivoryClassic;

  String get rankTitle {
    if (equippedTitle != PlayerTitleId.gemInitiate) {
      return equippedTitle.title;
    }
    if (level >= 25) return 'Grand Radiance';
    if (level >= 15) return 'Nova Architect';
    if (level >= 8) return 'Prism Alchemist';
    if (level >= 4) return 'Facet Seeker';
    return 'Gem Initiate';
  }

  static String todayKey([DateTime? now]) {
    final dt = (now ?? DateTime.now()).toUtc();
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  bool canClaimDailyReward([DateTime? now]) =>
      lastClaimDateKey != todayKey(now);

  bool canFreeSpin([DateTime? now]) =>
      lastFreeSpinDateKey != todayKey(now) || pendingBonusSpins > 0;

  int get claimableCount {
    var count = canClaimDailyReward() ? 1 : 0;
    if (pendingBonusSpins > 0) count++;
    for (final m in missions) {
      if (m.isComplete && !m.claimed) count++;
    }
    for (final a in AchievementDef.catalog) {
      if (!claimedAchievements.contains(a.id) &&
          a.statSelector(stats) >= a.targetValue) {
        count++;
      }
    }
    for (final tier in SeasonRewardTier.catalog) {
      if (level >= tier.levelRequired &&
          !claimedSeasonTiers.contains(tier.levelRequired)) {
        count++;
      }
      if (royalPassOwned &&
          level >= tier.levelRequired &&
          !claimedRoyalTiers.contains(tier.levelRequired)) {
        count++;
      }
    }
    for (final pm in PrizeDropMilestone.catalog) {
      if (pm.stage >= prizeDropClaimedStage &&
          prizeDropTokens >= pm.tokensRequired) {
        count++;
      }
    }
    for (final color in GemColor.values) {
      final cleared = colorClearCount(color);
      for (var t = 0; t < ColorMasteryCatalog.targets.length; t++) {
        if (cleared >= ColorMasteryCatalog.targets[t] &&
            !claimedColorMilestones
                .contains(ColorMasteryCatalog.milestoneKey(color, t))) {
          count++;
        }
      }
    }
    for (final req in const [15, 30, 45]) {
      if (totalCampaignStars >= req &&
          !claimedCampaignStarChests.contains(req)) {
        count++;
      }
    }
    return count;
  }

  int boosterCount(BoosterType type) => boosters[type] ?? 0;

  static const List<int> dailyStreakShards = [20, 30, 45, 60, 80, 100, 160];

  MetaState copyWith({
    int? shards,
    int? xp,
    int? leaguePoints,
    int? currentStreak,
    String? lastClaimDateKey,
    String? lastFreeSpinDateKey,
    String? lastDailyChallengeKey,
    int? dailyChallengeBestScore,
    int? spinCharge,
    int? pendingBonusSpins,
    int? streakFreezeCount,
    bool? vipAdFree,
    bool? royalPassOwned,
    bool? starterPackPurchased,
    Set<GemSkinId>? unlockedSkins,
    GemSkinId? equippedSkin,
    Set<BoardThemeId>? unlockedThemes,
    BoardThemeId? equippedTheme,
    Set<PawnSkinId>? unlockedPawns,
    PawnSkinId? equippedPawn,
    Set<DiceSkinId>? unlockedDiceSkins,
    DiceSkinId? equippedDiceSkin,
    Set<VfxThemeId>? unlockedVfxThemes,
    VfxThemeId? equippedVfxTheme,
    Set<AvatarId>? unlockedAvatars,
    AvatarId? equippedAvatar,
    Set<PlayerTitleId>? unlockedTitles,
    PlayerTitleId? equippedTitle,
    Set<SanctuaryBackdropId>? unlockedBackdrops,
    SanctuaryBackdropId? equippedBackdrop,
    Map<BoosterType, int>? boosters,
    PlayerStats? stats,
    String? missionDateKey,
    List<DailyMission>? missions,
    Set<String>? claimedAchievements,
    Map<GemColor, int>? colorClears,
    Set<String>? claimedColorMilestones,
    Set<int>? claimedSeasonTiers,
    Set<int>? claimedRoyalTiers,
    ExpeditionState? expedition,
    StickerAlbumState? stickerAlbum,
    List<int>? pendingStickerPacks,
    int? campaignLevel,
    Map<int, int>? campaignStars,
    Set<int>? claimedCampaignStarChests,
    int? prismStreak,
    int? piggyBankCoins,
    int? piggyBankShards,
    String? friendCode,
    List<FriendRuinProfile>? friends,
    int? tournamentPoints,
    PartnerMonumentState? partnerMonument,
    int? prizeDropTokens,
    int? prizeDropClaimedStage,
    int? guildStars,
    Set<int>? claimedGuildTiers,
    int? landmarkRushUntilEpochMs,
  }) {
    return MetaState(
      shards: shards ?? this.shards,
      xp: xp ?? this.xp,
      leaguePoints: leaguePoints ?? this.leaguePoints,
      currentStreak: currentStreak ?? this.currentStreak,
      lastClaimDateKey: lastClaimDateKey ?? this.lastClaimDateKey,
      lastFreeSpinDateKey: lastFreeSpinDateKey ?? this.lastFreeSpinDateKey,
      lastDailyChallengeKey:
          lastDailyChallengeKey ?? this.lastDailyChallengeKey,
      dailyChallengeBestScore:
          dailyChallengeBestScore ?? this.dailyChallengeBestScore,
      spinCharge: spinCharge ?? this.spinCharge,
      pendingBonusSpins: pendingBonusSpins ?? this.pendingBonusSpins,
      streakFreezeCount: streakFreezeCount ?? this.streakFreezeCount,
      vipAdFree: vipAdFree ?? this.vipAdFree,
      royalPassOwned: royalPassOwned ?? this.royalPassOwned,
      starterPackPurchased: starterPackPurchased ?? this.starterPackPurchased,
      unlockedSkins: unlockedSkins ?? this.unlockedSkins,
      equippedSkin: equippedSkin ?? this.equippedSkin,
      unlockedThemes: unlockedThemes ?? this.unlockedThemes,
      equippedTheme: equippedTheme ?? this.equippedTheme,
      unlockedPawns: unlockedPawns ?? this.unlockedPawns,
      equippedPawn: equippedPawn ?? this.equippedPawn,
      unlockedDiceSkins: unlockedDiceSkins ?? this.unlockedDiceSkins,
      equippedDiceSkin: equippedDiceSkin ?? this.equippedDiceSkin,
      unlockedVfxThemes: unlockedVfxThemes ?? this.unlockedVfxThemes,
      equippedVfxTheme: equippedVfxTheme ?? this.equippedVfxTheme,
      unlockedAvatars: unlockedAvatars ?? this.unlockedAvatars,
      equippedAvatar: equippedAvatar ?? this.equippedAvatar,
      unlockedTitles: unlockedTitles ?? this.unlockedTitles,
      equippedTitle: equippedTitle ?? this.equippedTitle,
      unlockedBackdrops: unlockedBackdrops ?? this.unlockedBackdrops,
      equippedBackdrop: equippedBackdrop ?? this.equippedBackdrop,
      boosters: boosters ?? this.boosters,
      stats: stats ?? this.stats,
      missionDateKey: missionDateKey ?? this.missionDateKey,
      missions: missions ?? this.missions,
      claimedAchievements: claimedAchievements ?? this.claimedAchievements,
      colorClears: colorClears ?? this.colorClears,
      claimedColorMilestones:
          claimedColorMilestones ?? this.claimedColorMilestones,
      claimedSeasonTiers: claimedSeasonTiers ?? this.claimedSeasonTiers,
      claimedRoyalTiers: claimedRoyalTiers ?? this.claimedRoyalTiers,
      expedition: expedition ?? this.expedition,
      stickerAlbum: stickerAlbum ?? this.stickerAlbum,
      pendingStickerPacks: pendingStickerPacks ?? this.pendingStickerPacks,
      campaignLevel: campaignLevel ?? this.campaignLevel,
      campaignStars: campaignStars ?? this.campaignStars,
      claimedCampaignStarChests:
          claimedCampaignStarChests ?? this.claimedCampaignStarChests,
      prismStreak: prismStreak ?? this.prismStreak,
      piggyBankCoins: piggyBankCoins ?? this.piggyBankCoins,
      piggyBankShards: piggyBankShards ?? this.piggyBankShards,
      friendCode: friendCode ?? this.friendCode,
      friends: friends ?? this.friends,
      tournamentPoints: tournamentPoints ?? this.tournamentPoints,
      partnerMonument: partnerMonument ?? this.partnerMonument,
      prizeDropTokens: prizeDropTokens ?? this.prizeDropTokens,
      prizeDropClaimedStage:
          prizeDropClaimedStage ?? this.prizeDropClaimedStage,
      guildStars: guildStars ?? this.guildStars,
      claimedGuildTiers: claimedGuildTiers ?? this.claimedGuildTiers,
      landmarkRushUntilEpochMs:
          landmarkRushUntilEpochMs ?? this.landmarkRushUntilEpochMs,
    );
  }

  Map<String, Object?> toJson() => {
        'shards': shards,
        'xp': xp,
        'leaguePoints': leaguePoints,
        'currentStreak': currentStreak,
        'lastClaimDateKey': lastClaimDateKey,
        'lastFreeSpinDateKey': lastFreeSpinDateKey,
        'lastDailyChallengeKey': lastDailyChallengeKey,
        'dailyChallengeBestScore': dailyChallengeBestScore,
        'spinCharge': spinCharge,
        'pendingBonusSpins': pendingBonusSpins,
        'streakFreezeCount': streakFreezeCount,
        'vipAdFree': vipAdFree,
        'royalPassOwned': royalPassOwned,
        'starterPackPurchased': starterPackPurchased,
        'unlockedSkins': unlockedSkins.map((s) => s.name).toList(),
        'equippedSkin': equippedSkin.name,
        'unlockedThemes': unlockedThemes.map((t) => t.name).toList(),
        'equippedTheme': equippedTheme.name,
        'unlockedPawns': unlockedPawns.map((p) => p.name).toList(),
        'equippedPawn': equippedPawn.name,
        'unlockedDiceSkins': unlockedDiceSkins.map((d) => d.name).toList(),
        'equippedDiceSkin': equippedDiceSkin.name,
        'unlockedVfxThemes': unlockedVfxThemes.map((v) => v.name).toList(),
        'equippedVfxTheme': equippedVfxTheme.name,
        'unlockedAvatars': unlockedAvatars.map((a) => a.name).toList(),
        'equippedAvatar': equippedAvatar.name,
        'unlockedTitles': unlockedTitles.map((t) => t.name).toList(),
        'equippedTitle': equippedTitle.name,
        'unlockedBackdrops': unlockedBackdrops.map((b) => b.name).toList(),
        'equippedBackdrop': equippedBackdrop.name,
        'boosters': {
          for (final entry in boosters.entries) entry.key.name: entry.value,
        },
        'stats': stats.toJson(),
        'missionDateKey': missionDateKey,
        'missions': missions.map((m) => m.toJson()).toList(),
        'claimedAchievements': claimedAchievements.toList(),
        'colorClears': {
          for (final entry in colorClears.entries) entry.key.name: entry.value,
        },
        'claimedColorMilestones': claimedColorMilestones.toList(),
        'claimedSeasonTiers': claimedSeasonTiers.toList(),
        'claimedRoyalTiers': claimedRoyalTiers.toList(),
        'expedition': expedition.toJson(),
        'stickerAlbum': stickerAlbum.toJson(),
        'pendingStickerPacks': pendingStickerPacks,
        'campaignLevel': campaignLevel,
        'campaignStars': {
          for (final e in campaignStars.entries) '${e.key}': e.value,
        },
        'claimedCampaignStarChests': claimedCampaignStarChests.toList(),
        'prismStreak': prismStreak,
        'piggyBankCoins': piggyBankCoins,
        'piggyBankShards': piggyBankShards,
        'friendCode': friendCode,
        'friends': friends.map((f) => f.toJson()).toList(),
        'tournamentPoints': tournamentPoints,
        'partnerMonument': partnerMonument.toJson(),
        'prizeDropTokens': prizeDropTokens,
        'prizeDropClaimedStage': prizeDropClaimedStage,
        'guildStars': guildStars,
        'claimedGuildTiers': claimedGuildTiers.toList(),
        'landmarkRushUntilEpochMs': landmarkRushUntilEpochMs,
      };

  static Set<T> _parseEnumSet<T extends Enum>(
    Object? rawList,
    List<T> values,
    T starter,
  ) {
    final names = (rawList as List?)?.whereType<String>() ?? const <String>[];
    return {
      starter,
      for (final n in names) ...values.where((v) => v.name == n),
    };
  }

  static T _parseEquippedEnum<T extends Enum>(
    Object? rawName,
    List<T> values,
    Set<T> unlocked,
    T fallback,
  ) {
    final name = rawName as String?;
    return values.firstWhere(
      (v) => v.name == name && unlocked.contains(v),
      orElse: () => fallback,
    );
  }

  static MetaState fromJson(Map<String, dynamic> map) {
    final unlockedSkins = _parseEnumSet(
      map['unlockedSkins'],
      GemSkinId.values,
      GemSkinId.classicMineral,
    );
    final eqSkin = _parseEquippedEnum(
      map['equippedSkin'],
      GemSkinId.values,
      unlockedSkins,
      GemSkinId.classicMineral,
    );

    final unlockedThemes = _parseEnumSet(
      map['unlockedThemes'],
      BoardThemeId.values,
      BoardThemeId.cosmicObsidian,
    );
    final eqTheme = _parseEquippedEnum(
      map['equippedTheme'],
      BoardThemeId.values,
      unlockedThemes,
      BoardThemeId.cosmicObsidian,
    );

    final unlockedPawns = _parseEnumSet(
      map['unlockedPawns'],
      PawnSkinId.values,
      PawnSkinId.explorer,
    );
    final eqPawn = _parseEquippedEnum(
      map['equippedPawn'],
      PawnSkinId.values,
      unlockedPawns,
      PawnSkinId.explorer,
    );

    final unlockedDiceSkins = _parseEnumSet(
      map['unlockedDiceSkins'],
      DiceSkinId.values,
      DiceSkinId.ivoryClassic,
    );
    final eqDice = _parseEquippedEnum(
      map['equippedDiceSkin'],
      DiceSkinId.values,
      unlockedDiceSkins,
      DiceSkinId.ivoryClassic,
    );

    final unlockedVfx = _parseEnumSet(
      map['unlockedVfxThemes'],
      VfxThemeId.values,
      VfxThemeId.crystalShards,
    );
    final eqVfx = _parseEquippedEnum(
      map['equippedVfxTheme'],
      VfxThemeId.values,
      unlockedVfx,
      VfxThemeId.crystalShards,
    );

    final unlockedAvatars = _parseEnumSet(
      map['unlockedAvatars'],
      AvatarId.values,
      AvatarId.astralMage,
    );
    final eqAvatar = _parseEquippedEnum(
      map['equippedAvatar'],
      AvatarId.values,
      unlockedAvatars,
      AvatarId.astralMage,
    );

    final unlockedTitles = _parseEnumSet(
      map['unlockedTitles'],
      PlayerTitleId.values,
      PlayerTitleId.gemInitiate,
    );
    final eqTitle = _parseEquippedEnum(
      map['equippedTitle'],
      PlayerTitleId.values,
      unlockedTitles,
      PlayerTitleId.gemInitiate,
    );

    final unlockedBackdrops = _parseEnumSet(
      map['unlockedBackdrops'],
      SanctuaryBackdropId.values,
      SanctuaryBackdropId.twilight,
    );
    final eqBackdrop = _parseEquippedEnum(
      map['equippedBackdrop'],
      SanctuaryBackdropId.values,
      unlockedBackdrops,
      SanctuaryBackdropId.twilight,
    );

    final boosterMapRaw =
        (map['boosters'] as Map?)?.cast<String, dynamic>() ?? const {};
    final boosters = <BoosterType, int>{
      for (final b in BoosterType.values)
        b: (boosterMapRaw[b.name] as num?)?.toInt() ??
            (b == BoosterType.novaWand ? 1 : 2),
    };

    final rawStats = (map['stats'] as Map?)?.cast<String, dynamic>();
    final rawMissions = (map['missions'] as List?) ?? const [];
    final missions = rawMissions
        .whereType<Map>()
        .map((m) => DailyMission.fromJson(m.cast<String, dynamic>()))
        .toList();

    final claimedRaw =
        (map['claimedAchievements'] as List?)?.whereType<String>().toSet() ??
            const <String>{};

    final colorMapRaw =
        (map['colorClears'] as Map?)?.cast<String, dynamic>() ?? const {};
    final colorClears = <GemColor, int>{
      for (final c in GemColor.values)
        if ((colorMapRaw[c.name] as num?) != null)
          c: max(0, (colorMapRaw[c.name] as num).toInt()),
    };

    final claimedColors = (map['claimedColorMilestones'] as List?)
            ?.whereType<String>()
            .toSet() ??
        const <String>{};
    final claimedTiers = (map['claimedSeasonTiers'] as List?)
            ?.whereType<num>()
            .map((e) => e.toInt())
            .toSet() ??
        const <int>{};
    final claimedRoyal = (map['claimedRoyalTiers'] as List?)
            ?.whereType<num>()
            .map((e) => e.toInt())
            .toSet() ??
        const <int>{};
    final claimedGuild = (map['claimedGuildTiers'] as List?)
            ?.whereType<num>()
            .map((e) => e.toInt())
            .toSet() ??
        const <int>{};
    final rawCampaignStars =
        (map['campaignStars'] as Map?)?.cast<String, dynamic>() ?? const {};
    final campaignStars = <int, int>{
      for (final entry in rawCampaignStars.entries)
        if (int.tryParse(entry.key) != null && entry.value is num)
          int.parse(entry.key):
              (entry.value as num).toInt().clamp(0, 3),
    };
    final claimedStarChests = (map['claimedCampaignStarChests'] as List?)
            ?.whereType<num>()
            .map((e) => e.toInt())
            .toSet() ??
        const <int>{};

    final rawExpedition =
        (map['expedition'] as Map?)?.cast<String, dynamic>();
    final rawAlbum = (map['stickerAlbum'] as Map?)?.cast<String, dynamic>();
    final rawPacks = (map['pendingStickerPacks'] as List?) ?? const [];
    final pendingPacks = <int>[
      for (final p in rawPacks)
        if (p is num && p.isFinite) p.toInt().clamp(1, 3),
    ];
    final rawFriends = (map['friends'] as List?) ?? const [];
    final parsedFriends = rawFriends
        .whereType<Map>()
        .map((f) => FriendRuinProfile.fromJson(f.cast<String, dynamic>()))
        .toList();
    final rawPartner =
        (map['partnerMonument'] as Map?)?.cast<String, dynamic>();

    return MetaState(
      shards: max(0, (map['shards'] as num?)?.toInt() ?? 60),
      xp: max(0, (map['xp'] as num?)?.toInt() ?? 0),
      leaguePoints: max(0, (map['leaguePoints'] as num?)?.toInt() ?? 0),
      currentStreak: max(0, (map['currentStreak'] as num?)?.toInt() ?? 0),
      lastClaimDateKey: map['lastClaimDateKey'] as String? ?? '',
      lastFreeSpinDateKey: map['lastFreeSpinDateKey'] as String? ?? '',
      lastDailyChallengeKey: map['lastDailyChallengeKey'] as String? ?? '',
      dailyChallengeBestScore:
          max(0, (map['dailyChallengeBestScore'] as num?)?.toInt() ?? 0),
      spinCharge: ((map['spinCharge'] as num?)?.toInt() ?? 0).clamp(0, 99),
      pendingBonusSpins:
          max(0, (map['pendingBonusSpins'] as num?)?.toInt() ?? 0),
      streakFreezeCount:
          max(0, (map['streakFreezeCount'] as num?)?.toInt() ?? 1),
      vipAdFree: (map['vipAdFree'] as bool?) ?? false,
      royalPassOwned: (map['royalPassOwned'] as bool?) ?? false,
      starterPackPurchased: (map['starterPackPurchased'] as bool?) ?? false,
      unlockedSkins: unlockedSkins,
      equippedSkin: eqSkin,
      unlockedThemes: unlockedThemes,
      equippedTheme: eqTheme,
      unlockedPawns: unlockedPawns,
      equippedPawn: eqPawn,
      unlockedDiceSkins: unlockedDiceSkins,
      equippedDiceSkin: eqDice,
      unlockedVfxThemes: unlockedVfx,
      equippedVfxTheme: eqVfx,
      unlockedAvatars: unlockedAvatars,
      equippedAvatar: eqAvatar,
      unlockedTitles: unlockedTitles,
      equippedTitle: eqTitle,
      unlockedBackdrops: unlockedBackdrops,
      equippedBackdrop: eqBackdrop,
      boosters: boosters,
      stats: rawStats != null
          ? PlayerStats.fromJson(rawStats)
          : const PlayerStats(),
      missionDateKey: map['missionDateKey'] as String? ?? '',
      missions: missions,
      claimedAchievements: claimedRaw,
      colorClears: colorClears,
      claimedColorMilestones: claimedColors,
      claimedSeasonTiers: claimedTiers,
      claimedRoyalTiers: claimedRoyal,
      expedition: rawExpedition != null
          ? ExpeditionState.fromJson(rawExpedition)
          : const ExpeditionState(),
      stickerAlbum: rawAlbum != null
          ? StickerAlbumState.fromJson(rawAlbum)
          : const StickerAlbumState(),
      pendingStickerPacks: pendingPacks,
      campaignLevel: max(1, (map['campaignLevel'] as num?)?.toInt() ?? 1),
      campaignStars: campaignStars,
      claimedCampaignStarChests: claimedStarChests,
      prismStreak: ((map['prismStreak'] as num?)?.toInt() ?? 0).clamp(0, 3),
      piggyBankCoins: ((map['piggyBankCoins'] as num?)?.toInt() ?? 0)
          .clamp(0, MetaState.piggyBankCoinCap),
      piggyBankShards: ((map['piggyBankShards'] as num?)?.toInt() ?? 0)
          .clamp(0, MetaState.piggyBankShardCap),
      friendCode: map['friendCode'] as String? ?? '',
      friends: parsedFriends.isEmpty
          ? SocialCloudService.defaultFriends()
          : parsedFriends,
      tournamentPoints:
          max(0, (map['tournamentPoints'] as num?)?.toInt() ?? 0),
      partnerMonument: rawPartner != null
          ? PartnerMonumentState.fromJson(rawPartner)
          : const PartnerMonumentState(),
      prizeDropTokens: max(0, (map['prizeDropTokens'] as num?)?.toInt() ?? 0),
      prizeDropClaimedStage:
          ((map['prizeDropClaimedStage'] as num?)?.toInt() ?? 0).clamp(0, 4),
      guildStars: max(0, (map['guildStars'] as num?)?.toInt() ?? 12),
      claimedGuildTiers: claimedGuild,
      landmarkRushUntilEpochMs:
          max(0, (map['landmarkRushUntilEpochMs'] as num?)?.toInt() ?? 0),
    );
  }

  /// Generates 3 deterministic rotating daily quests for a given UTC date key.
  static List<DailyMission> generateMissionsForDay(String dateKey) {
    final seed = dateKey.codeUnits.fold<int>(17, (acc, c) => acc * 31 + c);
    final rng = Random(seed);
    final pool = [
      DailyMission(
        id: '${dateKey}_gems',
        type: MissionType.clearGems,
        title: 'Shatter 60 Crystals',
        target: 60,
        progress: 0,
        rewardShards: 25,
        claimed: false,
      ),
      DailyMission(
        id: '${dateKey}_specials',
        type: MissionType.triggerSpecials,
        title: 'Trigger 4 Power-Ups',
        target: 4,
        progress: 0,
        rewardShards: 30,
        claimed: false,
      ),
      DailyMission(
        id: '${dateKey}_cascade',
        type: MissionType.reachCascade3,
        title: 'Reach a 3× Cascade',
        target: 1,
        progress: 0,
        rewardShards: 35,
        claimed: false,
      ),
      DailyMission(
        id: '${dateKey}_quads',
        type: MissionType.formQuadsOrLines,
        title: 'Form 5 Four-Gem Blasts',
        target: 5,
        progress: 0,
        rewardShards: 30,
        claimed: false,
      ),
      DailyMission(
        id: '${dateKey}_points',
        type: MissionType.earnPoints,
        title: 'Score 4,000 Total Points',
        target: 4000,
        progress: 0,
        rewardShards: 40,
        claimed: false,
      ),
    ];
    pool.shuffle(rng);
    return pool.take(3).toList();
  }

  /// Generates local rival ghost entries bracketing the player's league rank.
  List<RivalEntry> buildLeagueRivals() {
    const names = [
      'Aurelia',
      'Kaelen',
      'Vespera',
      'Solstice',
      'Orin',
      'Lyra',
      'Zephyr',
      'Nyx',
    ];
    final div = division;
    final next = LeagueDivision.nextAfter(div);
    final floorPts = div.minPoints;
    final ceilPts = next?.minPoints ?? (leaguePoints + 600);
    final span = max(120, ceilPts - floorPts);

    final rivals = <RivalEntry>[
      for (var i = 0; i < 4; i++)
        RivalEntry(
          name: names[(div.index * 3 + i) % names.length],
          points: floorPts + ((span * (i + 1)) ~/ 5) + (i * 25),
          isPlayer: false,
          division: LeagueDivision.forPoints(
            floorPts + ((span * (i + 1)) ~/ 5) + (i * 25),
          ),
        ),
      RivalEntry(
        name: 'You ($rankTitle)',
        points: leaguePoints,
        isPlayer: true,
        division: div,
      ),
    ]..sort((a, b) => b.points.compareTo(a.points));
    return rivals;
  }
}
