import 'dart:math';

import 'package:material_ui/material_ui.dart';

class StickerSetDef {
  const StickerSetDef({
    required this.index,
    required this.title,
    required this.accent,
    required this.rewardDice,
    required this.rewardShards,
    required this.rewardCoins,
  });

  final int index;
  final String title;
  final Color accent;
  final int rewardDice;
  final int rewardShards;
  final int rewardCoins;
}

class StickerCardDef {
  const StickerCardDef({
    required this.id,
    required this.setIndex,
    required this.cardIndex,
    required this.name,
    required this.rarity,
    required this.isGold,
  });

  final String id;
  final int setIndex;
  final int cardIndex;
  final String name;
  final int rarity; // 1..5 stars
  final bool isGold;
}

class StickerCatalog {
  StickerCatalog._();

  static const int setCount = 9;
  static const int cardsPerSet = 9;
  static const int totalCards = setCount * cardsPerSet; // 81

  static const List<StickerSetDef> sets = [
    StickerSetDef(
      index: 0,
      title: 'Solar Agora',
      accent: Color(0xFFFFD54F),
      rewardDice: 12,
      rewardShards: 40,
      rewardCoins: 400,
    ),
    StickerSetDef(
      index: 1,
      title: 'Crystal Vaults',
      accent: Color(0xFF40E0FF),
      rewardDice: 15,
      rewardShards: 50,
      rewardCoins: 550,
    ),
    StickerSetDef(
      index: 2,
      title: 'Deep Sanctum',
      accent: Color(0xFF00E676),
      rewardDice: 18,
      rewardShards: 60,
      rewardCoins: 700,
    ),
    StickerSetDef(
      index: 3,
      title: 'Magma Forge',
      accent: Color(0xFFFF7043),
      rewardDice: 22,
      rewardShards: 75,
      rewardCoins: 900,
    ),
    StickerSetDef(
      index: 4,
      title: 'Astral Spires',
      accent: Color(0xFFEA80FC),
      rewardDice: 26,
      rewardShards: 90,
      rewardCoins: 1100,
    ),
    StickerSetDef(
      index: 5,
      title: 'Pharaoh Relics',
      accent: Color(0xFFFFCA28),
      rewardDice: 32,
      rewardShards: 110,
      rewardCoins: 1400,
    ),
    StickerSetDef(
      index: 6,
      title: 'Prism Beasts',
      accent: Color(0xFF29B6F6),
      rewardDice: 40,
      rewardShards: 135,
      rewardCoins: 1800,
    ),
    StickerSetDef(
      index: 7,
      title: 'Forbidden Flora',
      accent: Color(0xFF69F0AE),
      rewardDice: 50,
      rewardShards: 165,
      rewardCoins: 2300,
    ),
    StickerSetDef(
      index: 8,
      title: 'Crown Regalia',
      accent: Color(0xFFFFD180),
      rewardDice: 70,
      rewardShards: 220,
      rewardCoins: 3200,
    ),
  ];

  static const List<List<String>> _cardNames = [
    [
      'Dawn Sundial',
      'Gilded Pillar',
      'Amber Coin',
      'Marble Lyre',
      'Athena Owl',
      'Laurel Ring',
      'Chariot Seal',
      'Solar Chime',
      'Helios Crown',
    ],
    [
      'Cut Facet',
      'Mirror Shard',
      'Vault Key',
      'Azure Geode',
      'Facet Compass',
      'Prism Goblet',
      'Echo Bell',
      'Frost Lens',
      'Sapphire Seal',
    ],
    [
      'Tidal Glyph',
      'Brass Astrolabe',
      'Kelp Amulet',
      'Sunken Jar',
      'Abyssal Pearl',
      'Trident Hilt',
      'Siren Shell',
      'Orrery Gear',
      'Leviathan Core',
    ],
    [
      'Basalt Ingot',
      'Cinder Flask',
      'Brazier Flame',
      'Anvil Crest',
      'Magma Ruby',
      'Hammer Rune',
      'Slag Phoenix',
      'Obsidian Blade',
      'Core Sovereign',
    ],
    [
      'Orbit Shard',
      'Void Feather',
      'Starlight Map',
      'Moon Pendulum',
      'Nebula Vial',
      'Pulsar Bell',
      'Comet Bow',
      'Zenith Torch',
      'Astral Diadem',
    ],
    [
      'Sand Scarab',
      'Ankh Charm',
      'Papyrus Scroll',
      'Lotus Signet',
      'Jackal Mask',
      'Canopic Urn',
      'Pyramid Capstone',
      'Falcon Wing',
      'Pharaoh Scepter',
    ],
    [
      'Crystal Fox',
      'Amethyst Owl',
      'Jade Tortoise',
      'Topaz Griffin',
      'Sapphire Lynx',
      'Emerald Serpent',
      'Ruby Phoenix',
      'Diamond Stag',
      'Prismatic Wyrm',
    ],
    [
      'Luminous Moss',
      'Quartz Bloom',
      'Dewdrop Bud',
      'Vine Totem',
      'Moonflower',
      'Aether Thorn',
      'Spore Lantern',
      'Amber Orchard',
      'Worldseed Lotus',
    ],
    [
      'Signet Band',
      'Royal Brooch',
      'Sovereign Cape',
      'Orb of Light',
      'Chalice of Dawn',
      'Citadel Key',
      'Monarch Crest',
      'Prismatic Halo',
      'Eternity Throne',
    ],
  ];

  static final List<StickerCardDef> cards = List<StickerCardDef>.unmodifiable([
    for (var s = 0; s < setCount; s++)
      for (var c = 0; c < cardsPerSet; c++)
        StickerCardDef(
          id: 's${s}_c$c',
          setIndex: s,
          cardIndex: c,
          name: _cardNames[s][c],
          rarity: (c < 3)
              ? 1
              : (c < 5)
                  ? 2
                  : (c < 7)
                      ? 3
                      : (c == 7 ? 4 : 5),
          isGold: c == 8 || (s >= 4 && c == 7),
        ),
  ]);

  static final Map<String, StickerCardDef> byId = {
    for (final c in cards) c.id: c,
  };

  static List<StickerCardDef> cardsInSet(int setIndex) =>
      cards.where((c) => c.setIndex == setIndex).toList(growable: false);
}

class StickerPackDrop {
  const StickerPackDrop({
    required this.packTier,
    required this.cards,
    required this.newCardIds,
    required this.duplicateStarsEarned,
  });

  final int packTier;
  final List<StickerCardDef> cards;
  final Set<String> newCardIds;
  final int duplicateStarsEarned;
}

class StickerAlbumState {
  const StickerAlbumState({
    this.ownedCounts = const <String, int>{},
    this.claimedSetRewards = const <int>{},
    this.grandAlbumClaimed = false,
    this.wildStickers = 0,
    this.spentDuplicateStars = 0,
    this.duplicateStarsBanked = 0,
  });

  final Map<String, int> ownedCounts;
  final Set<int> claimedSetRewards;
  final bool grandAlbumClaimed;
  final int wildStickers;
  final int spentDuplicateStars;
  final int duplicateStarsBanked;

  int get uniqueOwnedCount =>
      ownedCounts.values.where((count) => count > 0).length;

  bool owns(String cardId) => (ownedCounts[cardId] ?? 0) > 0;

  int duplicatesOf(String cardId) => max(0, (ownedCounts[cardId] ?? 0) - 1);

  int setOwnedCount(int setIndex) {
    var count = 0;
    for (final card in StickerCatalog.cardsInSet(setIndex)) {
      if (owns(card.id)) count++;
    }
    return count;
  }

  bool isSetComplete(int setIndex) =>
      setOwnedCount(setIndex) >= StickerCatalog.cardsPerSet;

  int get totalDuplicateStarsEarned {
    var stars = duplicateStarsBanked;
    for (final entry in ownedCounts.entries) {
      if (entry.value <= 1) continue;
      final def = StickerCatalog.byId[entry.key];
      if (def != null) {
        stars += (entry.value - 1) * def.rarity;
      }
    }
    return stars;
  }

  int get availableStars =>
      max(0, totalDuplicateStarsEarned - spentDuplicateStars);

  bool get isAlbumComplete => uniqueOwnedCount >= StickerCatalog.totalCards;

  ({StickerAlbumState nextState, StickerPackDrop drop}) openPack(
    int packTier, {
    Random? rng,
  }) {
    final random = rng ?? Random();
    final safeTier = packTier.clamp(1, 3);
    final count = safeTier == 1 ? 2 : (safeTier == 2 ? 3 : 4);
    final drawn = <StickerCardDef>[];
    final nextOwned = Map<String, int>.from(ownedCounts);
    final newIds = <String>{};
    var dupStars = 0;

    for (var i = 0; i < count; i++) {
      final minRarity = (i == 0 && safeTier == 3)
          ? 4
          : (i == 0 && safeTier == 2)
              ? 2
              : 1;
      final candidates = StickerCatalog.cards
          .where((c) => c.rarity >= minRarity)
          .toList(growable: false);
      // Slight bias toward missing cards on high packs for satisfying completion
      final missing = candidates.where((c) => (nextOwned[c.id] ?? 0) == 0).toList();
      final StickerCardDef pick;
      if (missing.isNotEmpty && random.nextDouble() < (0.35 + safeTier * 0.14)) {
        pick = missing[random.nextInt(missing.length)];
      } else {
        pick = candidates[random.nextInt(candidates.length)];
      }
      drawn.add(pick);
      final prev = nextOwned[pick.id] ?? 0;
      nextOwned[pick.id] = prev + 1;
      if (prev == 0) {
        newIds.add(pick.id);
      } else {
        dupStars += pick.rarity;
      }
    }

    return (
      nextState: copyWith(ownedCounts: nextOwned),
      drop: StickerPackDrop(
        packTier: safeTier,
        cards: drawn,
        newCardIds: newIds,
        duplicateStarsEarned: dupStars,
      ),
    );
  }

  StickerAlbumState applyWildCard(String cardId) {
    if (wildStickers <= 0 || !StickerCatalog.byId.containsKey(cardId)) {
      return this;
    }
    final nextOwned = Map<String, int>.from(ownedCounts);
    nextOwned[cardId] = (nextOwned[cardId] ?? 0) + 1;
    return copyWith(
      ownedCounts: nextOwned,
      wildStickers: wildStickers - 1,
    );
  }

  StickerAlbumState giftDuplicate(String cardId) {
    final current = ownedCounts[cardId] ?? 0;
    if (current <= 1) return this;
    final rarity = StickerCatalog.byId[cardId]?.rarity ?? 1;
    final unspentAfter = max(0, availableStars - rarity);
    final rawRemaining = (totalDuplicateStarsEarned - duplicateStarsBanked) - rarity;
    final neededBanked = max(
      duplicateStarsBanked,
      (spentDuplicateStars + unspentAfter) - rawRemaining,
    );
    final nextOwned = Map<String, int>.from(ownedCounts);
    nextOwned[cardId] = current - 1;
    return copyWith(
      ownedCounts: nextOwned,
      duplicateStarsBanked: neededBanked,
    );
  }

  StickerAlbumState copyWith({
    Map<String, int>? ownedCounts,
    Set<int>? claimedSetRewards,
    bool? grandAlbumClaimed,
    int? wildStickers,
    int? spentDuplicateStars,
    int? duplicateStarsBanked,
  }) {
    return StickerAlbumState(
      ownedCounts: ownedCounts ?? this.ownedCounts,
      claimedSetRewards: claimedSetRewards ?? this.claimedSetRewards,
      grandAlbumClaimed: grandAlbumClaimed ?? this.grandAlbumClaimed,
      wildStickers: wildStickers ?? this.wildStickers,
      spentDuplicateStars: spentDuplicateStars ?? this.spentDuplicateStars,
      duplicateStarsBanked: duplicateStarsBanked ?? this.duplicateStarsBanked,
    );
  }

  Map<String, Object?> toJson() => {
        'ownedCounts': ownedCounts,
        'claimedSetRewards': claimedSetRewards.toList(),
        'grandAlbumClaimed': grandAlbumClaimed,
        'wildStickers': wildStickers,
        'spentDuplicateStars': spentDuplicateStars,
        'duplicateStarsBanked': duplicateStarsBanked,
      };

  static StickerAlbumState fromJson(Map<String, dynamic> map) {
    final rawOwned = map['ownedCounts'];
    final owned = <String, int>{};
    if (rawOwned is Map) {
      for (final e in rawOwned.entries) {
        final key = e.key?.toString();
        final v = e.value;
        if (key != null &&
            StickerCatalog.byId.containsKey(key) &&
            v is num &&
            v.isFinite &&
            v > 0) {
          owned[key] = v.toInt();
        }
      }
    }
    final rawClaimed = map['claimedSetRewards'];
    final claimed = <int>{};
    if (rawClaimed is List) {
      for (final item in rawClaimed) {
        if (item is num && item.isFinite) {
          final idx = item.toInt();
          if (idx >= 0 && idx < StickerCatalog.setCount) claimed.add(idx);
        }
      }
    }
    final rawWild = map['wildStickers'];
    final rawSpent = map['spentDuplicateStars'];
    final rawBanked = map['duplicateStarsBanked'];
    return StickerAlbumState(
      ownedCounts: owned,
      claimedSetRewards: claimed,
      grandAlbumClaimed: map['grandAlbumClaimed'] == true,
      wildStickers: rawWild is num && rawWild.isFinite && rawWild >= 0
          ? rawWild.toInt()
          : 0,
      spentDuplicateStars: rawSpent is num && rawSpent.isFinite && rawSpent >= 0
          ? rawSpent.toInt()
          : 0,
      duplicateStarsBanked:
          rawBanked is num && rawBanked.isFinite && rawBanked >= 0
              ? rawBanked.toInt()
              : 0,
    );
  }
}
