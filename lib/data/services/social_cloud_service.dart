import 'dart:math';

import '../../domain/models/expedition_board.dart';
import '../../domain/models/sticker_album.dart';

class FriendRuinProfile {
  const FriendRuinProfile({
    required this.friendCode,
    required this.name,
    required this.biomeIndex,
    required this.ruinsNetWorth,
    required this.shields,
    required this.landmarkTiers,
    this.isCustomFriend = false,
  });

  final String friendCode;
  final String name;
  final int biomeIndex;
  final int ruinsNetWorth;
  final int shields;
  final List<int> landmarkTiers;
  final bool isCustomFriend;

  RuinBiome get biome => ExpeditionBoardCatalog.biomeAt(biomeIndex);

  FriendRuinProfile copyWith({
    int? shields,
    int? ruinsNetWorth,
    List<int>? landmarkTiers,
  }) {
    return FriendRuinProfile(
      friendCode: friendCode,
      name: name,
      biomeIndex: biomeIndex,
      ruinsNetWorth: ruinsNetWorth ?? this.ruinsNetWorth,
      shields: shields ?? this.shields,
      landmarkTiers: landmarkTiers ?? this.landmarkTiers,
      isCustomFriend: isCustomFriend,
    );
  }

  Map<String, Object?> toJson() => {
        'friendCode': friendCode,
        'name': name,
        'biomeIndex': biomeIndex,
        'ruinsNetWorth': ruinsNetWorth,
        'shields': shields,
        'landmarkTiers': landmarkTiers,
        'isCustomFriend': isCustomFriend,
      };

  static FriendRuinProfile fromJson(Map<String, dynamic> map) {
    final rawTiers = map['landmarkTiers'];
    final tiers = <int>[1, 2, 1, 0, 1];
    if (rawTiers is List) {
      for (var i = 0; i < 5 && i < rawTiers.length; i++) {
        final v = rawTiers[i];
        if (v is num && v.isFinite) {
          tiers[i] = v.toInt().clamp(0, 5);
        }
      }
    }
    return FriendRuinProfile(
      friendCode: (map['friendCode'] ?? 'GLM101').toString(),
      name: (map['name'] ?? 'Ruin Seeker').toString(),
      biomeIndex: (map['biomeIndex'] is num)
          ? (map['biomeIndex'] as num).toInt()
          : 0,
      ruinsNetWorth: (map['ruinsNetWorth'] is num)
          ? (map['ruinsNetWorth'] as num).toInt()
          : 250,
      shields: ((map['shields'] is num) ? (map['shields'] as num).toInt() : 1)
          .clamp(0, 3),
      landmarkTiers: tiers,
      isCustomFriend: map['isCustomFriend'] == true,
    );
  }
}

class ShutdownRaidOutcome {
  const ShutdownRaidOutcome({
    required this.target,
    required this.updatedTarget,
    required this.blockedByShield,
    required this.coinsWon,
    required this.shardsWon,
    required this.tournamentPoints,
    required this.landmarkIndex,
  });

  final FriendRuinProfile target;
  final FriendRuinProfile updatedTarget;
  final bool blockedByShield;
  final int coinsWon;
  final int shardsWon;
  final int tournamentPoints;
  final int landmarkIndex;
}

class PartnerMonumentState {
  const PartnerMonumentState({
    this.partnerName = 'Aria V.',
    this.partnerCode = 'SOL742',
    this.playerContribution = 0,
    this.partnerContribution = 180,
    this.claimedMilestones = const <int>{},
  });

  final String partnerName;
  final String partnerCode;
  final int playerContribution;
  final int partnerContribution;
  final Set<int> claimedMilestones;

  static const List<int> milestoneTargets = [300, 800, 1600, 3000];

  int get totalPoints => playerContribution + partnerContribution;

  double get completionRatio =>
      (totalPoints / milestoneTargets.last).clamp(0.0, 1.0);

  bool canClaimMilestone(int idx) =>
      idx >= 0 &&
      idx < milestoneTargets.length &&
      !claimedMilestones.contains(idx) &&
      totalPoints >= milestoneTargets[idx];

  PartnerMonumentState copyWith({
    String? partnerName,
    String? partnerCode,
    int? playerContribution,
    int? partnerContribution,
    Set<int>? claimedMilestones,
  }) {
    return PartnerMonumentState(
      partnerName: partnerName ?? this.partnerName,
      partnerCode: partnerCode ?? this.partnerCode,
      playerContribution: playerContribution ?? this.playerContribution,
      partnerContribution: partnerContribution ?? this.partnerContribution,
      claimedMilestones: claimedMilestones ?? this.claimedMilestones,
    );
  }

  Map<String, Object?> toJson() => {
        'partnerName': partnerName,
        'partnerCode': partnerCode,
        'playerContribution': playerContribution,
        'partnerContribution': partnerContribution,
        'claimedMilestones': claimedMilestones.toList(),
      };

  static PartnerMonumentState fromJson(Map<String, dynamic> map) {
    final claimed = <int>{};
    final raw = map['claimedMilestones'];
    if (raw is List) {
      for (final x in raw) {
        if (x is num && x.isFinite && x >= 0 && x < 4) {
          claimed.add(x.toInt());
        }
      }
    }
    return PartnerMonumentState(
      partnerName: (map['partnerName'] ?? 'Aria V.').toString(),
      partnerCode: (map['partnerCode'] ?? 'SOL742').toString(),
      playerContribution: (map['playerContribution'] is num)
          ? max(0, (map['playerContribution'] as num).toInt())
          : 0,
      partnerContribution: (map['partnerContribution'] is num)
          ? max(0, (map['partnerContribution'] as num).toInt())
          : 180,
      claimedMilestones: claimed,
    );
  }
}

class TournamentEntry {
  const TournamentEntry({
    required this.name,
    required this.points,
    required this.isPlayer,
    required this.rank,
  });

  final String name;
  final int points;
  final bool isPlayer;
  final int rank;
}

class SocialCloudService {
  SocialCloudService({Random? rng}) : _rng = rng ?? Random();

  final Random _rng;

  static String generateFriendCode([int? seed]) {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final buf = StringBuffer();
    for (var i = 0; i < 6; i++) {
      buf.write(alphabet[r.nextInt(alphabet.length)]);
    }
    return buf.toString();
  }

  static List<FriendRuinProfile> defaultFriends() => const [
        FriendRuinProfile(
          friendCode: 'SOL742',
          name: 'Aria V.',
          biomeIndex: 0,
          ruinsNetWorth: 340,
          shields: 0,
          landmarkTiers: [3, 2, 1, 2, 1],
        ),
        FriendRuinProfile(
          friendCode: 'KAI889',
          name: 'Kaelen R.',
          biomeIndex: 1,
          ruinsNetWorth: 620,
          shields: 1,
          landmarkTiers: [4, 3, 2, 1, 2],
        ),
        FriendRuinProfile(
          friendCode: 'NYX314',
          name: 'Nyxora',
          biomeIndex: 2,
          ruinsNetWorth: 980,
          shields: 0,
          landmarkTiers: [2, 3, 4, 2, 1],
        ),
        FriendRuinProfile(
          friendCode: 'ZPH502',
          name: 'Zephyr K.',
          biomeIndex: 3,
          ruinsNetWorth: 1450,
          shields: 2,
          landmarkTiers: [4, 4, 3, 2, 3],
        ),
      ];

  FriendRuinProfile? resolveFriendCode(String rawCode) {
    final cleaned = rawCode.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleaned.length < 4 || cleaned.length > 8) return null;
    final hash = cleaned.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);
    const prefixes = ['Nova', 'Orion', 'Lyra', 'Soren', 'Cyrus', 'Vesper', 'Kira'];
    final name = '${prefixes[hash % prefixes.length]} #${cleaned.substring(0, 3)}';
    return FriendRuinProfile(
      friendCode: cleaned,
      name: name,
      biomeIndex: hash % ExpeditionBoardCatalog.biomes.length,
      ruinsNetWorth: 220 + (hash % 18) * 75,
      shields: hash % 3,
      landmarkTiers: [
        1 + (hash % 4),
        1 + ((hash >> 2) % 4),
        (hash >> 4) % 4,
        1 + ((hash >> 6) % 3),
        (hash >> 8) % 3,
      ],
      isCustomFriend: true,
    );
  }

  ShutdownRaidOutcome executeShutdownRaid({
    required FriendRuinProfile target,
    required int landmarkIndex,
    required int multiplier,
  }) {
    final safeIdx = landmarkIndex.clamp(0, 4);
    final blocked = target.shields > 0;
    final nextShields = blocked ? target.shields - 1 : 0;
    final nextTiers = List<int>.from(target.landmarkTiers);
    if (!blocked && nextTiers[safeIdx] > 0) {
      nextTiers[safeIdx] = nextTiers[safeIdx] - 1;
    }

    final mult = multiplier < 1 ? 1 : multiplier;
    final coins = (blocked ? 140 : 340) * mult;
    final shards = blocked ? 4 : 12;
    final tPts = (blocked ? 6 : 18) * mult;

    return ShutdownRaidOutcome(
      target: target,
      updatedTarget: target.copyWith(
        shields: nextShields,
        landmarkTiers: nextTiers,
      ),
      blockedByShield: blocked,
      coinsWon: coins,
      shardsWon: shards,
      tournamentPoints: tPts,
      landmarkIndex: safeIdx,
    );
  }

  ({StickerAlbumState nextAlbum, int karmaDice, int karmaShards})?
      giftDuplicateSticker({
    required StickerAlbumState album,
    required String cardId,
  }) {
    if (album.duplicatesOf(cardId) <= 0) return null;
    final card = StickerCatalog.byId[cardId];
    if (card == null) return null;
    final nextAlbum = album.giftDuplicate(cardId);
    final diceBonus = card.rarity >= 4 ? 4 : 2;
    final shardBonus = 10 + card.rarity * 3;
    return (
      nextAlbum: nextAlbum,
      karmaDice: diceBonus,
      karmaShards: shardBonus,
    );
  }

  List<TournamentEntry> buildFlashTournamentBracket(int playerPoints) {
    const rivals = [
      ('Sovereign Rex', 420),
      ('Astral Nova', 310),
      ('Midas Vault', 245),
      ('Nyxora', 180),
      ('Kaelen R.', 125),
      ('Aria V.', 80),
      ('Seeker Echo', 40),
    ];
    final pool = <({String name, int points, bool isPlayer})>[
      for (final r in rivals) (name: r.$1, points: r.$2, isPlayer: false),
      (name: 'You', points: playerPoints, isPlayer: true),
    ]..sort((a, b) => b.points.compareTo(a.points));

    return [
      for (var i = 0; i < pool.length; i++)
        TournamentEntry(
          name: pool[i].name,
          points: pool[i].points,
          isPlayer: pool[i].isPlayer,
          rank: i + 1,
        ),
    ];
  }

  int rollPartnerAssist() => 35 + _rng.nextInt(55);
}
