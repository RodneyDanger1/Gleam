import 'package:material_ui/material_ui.dart';

import '../../../data/services/social_cloud_service.dart';
import '../../../domain/models/meta_progression.dart';
import '../../../domain/models/sticker_album.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../../core/visual_assets.dart';
import '../game/view_models/game_view_model.dart';

class SocialFriendsSheet extends StatefulWidget {
  const SocialFriendsSheet({
    super.key,
    required this.vm,
    required this.onClose,
  });

  final GameViewModel vm;
  final VoidCallback onClose;

  @override
  State<SocialFriendsSheet> createState() => _SocialFriendsSheetState();
}

class _SocialFriendsSheetState extends State<SocialFriendsSheet> {
  final TextEditingController _codeCtrl = TextEditingController();
  int _tab = 0; // 0 = Friends & Raids, 1 = Sticker Gifting, 2 = Tourney & Duo
  String? _statusBanner;

  GameViewModel get vm => widget.vm;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _addFriend() {
    final added = vm.addFriendByCode(_codeCtrl.text);
    setState(() {
      if (added == null) {
        _statusBanner = 'Enter a valid 4-8 character Friend Code (e.g. ZPH502).';
      } else {
        _statusBanner = 'Explorer ${added.name} (${added.friendCode}) added!';
        _codeCtrl.clear();
      }
    });
  }

  void _raidFriend(FriendRuinProfile friend, {bool isRevenge = false}) {
    final outcome = vm.executeFriendShutdown(
      friendCode: friend.friendCode,
      landmarkIndex: 0,
      isRevenge: isRevenge,
    );
    if (outcome == null) return;
    setState(() {
      _statusBanner = outcome.blockedByShield
          ? '${friend.name} Shield Blocked! Earned +${outcome.coinsWon} Coins & +${outcome.shardsWon}✦.'
          : '${isRevenge ? 'REVENGE ' : ''}SHUTDOWN HIT ${friend.name}! +${outcome.coinsWon} Coins, +${outcome.shardsWon}✦, +${outcome.tournamentPoints} Tourney Pts!';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([vm, vm.overlayNotifier]),
      builder: (context, _) {
        final meta = vm.metaState;

        return Material(
          color: const Color(0xCC03060F),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: CarvedModalFrame(
                  title: 'FRIENDS, RAIDS & DUO MONUMENT',
                  subtitle:
                      'Your Friend Code: ${meta.friendCode.isEmpty ? 'GLM101' : meta.friendCode}',
                  accentColor: PrismTheme.cyanGlow,
                  closeButtonKey: const Key('social_close_btn'),
                  leading: const GleamSpriteIcon(
                    spriteKey: 'friends',
                    fallbackGlyph: GleamGlyph.crown,
                    size: 24,
                    fallbackColor: PrismTheme.cyanGlow,
                  ),
                  maxWidth: 520,
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                  lowFx: vm.isLowFxActive,
                  onClose: widget.onClose,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        // Add Friend Input Bar
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('friend_code_input'),
                                controller: _codeCtrl,
                                textCapitalization:
                                    TextCapitalization.characters,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: true,
                                  fillColor: const Color(0xFF0A1022),
                                  hintText: 'Enter Friend Code (e.g. A7K92P)',
                                  hintStyle:
                                      const TextStyle(color: Colors.white38),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: PrismTheme.goldAccent
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: PrismTheme.cyanGlow,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 78,
                              child: TactileButton(
                                key: const Key('add_friend_btn'),
                                tone: TactileTone.emerald,
                                height: 42,
                                radius: 12,
                                lipHeight: 3.5,
                                onPressed: _addFriend,
                                child: const GleamStrokeText(
                                  'ADD',
                                  fontSize: 12.5,
                                  strokeWidth: 2.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Carved Section Tab Switcher
                        TactileTabBar(
                          labels: const [
                            'Raids',
                            'Gift Stickers',
                            'Tourney & Duo',
                          ],
                          selectedIndex: _tab,
                          onSelect: (i) => setState(() => _tab = i),
                        ),

                        if (_statusBanner != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: PrismTheme.insetCard(
                              radius: 10,
                              borderColor: PrismTheme.goldAccent,
                              borderOpacity: 0.6,
                            ),
                            child: Text(
                              _statusBanner!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFFFF59D),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),

                        Expanded(
                          child: SingleChildScrollView(
                            child: switch (_tab) {
                              0 => _buildRaidsTab(meta.friends),
                              1 => _buildGiftingTab(
                                  meta.friends,
                                  meta.stickerAlbum,
                                ),
                              _ => _buildTournamentAndDuoTab(
                                  meta.tournamentPoints,
                                  meta.partnerMonument,
                                  meta.expedition.dice,
                                ),
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRaidsTab(List<FriendRuinProfile> friends) {
    final revenge = vm.nextRevengeTarget;
    return Column(
      children: [
        if (revenge != null)
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(10),
            decoration: PrismTheme.insetCard(
              radius: 14,
              borderColor: const Color(0xFFFF5252),
              borderOpacity: 0.78,
            ),
            child: Row(
              children: [
                const GleamVectorIcon(
                  GleamGlyph.flame,
                  color: Color(0xFFFF5252),
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'REVENGE TARGET: ${revenge.name}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFF8A80),
                        ),
                      ),
                      const Text(
                        'Counter-raid grants +25% Bonus Coins & +3 Guild Stars!',
                        style: TextStyle(fontSize: 10, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 98,
                  child: TactileButton(
                    key: const Key('revenge_raid_btn'),
                    tone: TactileTone.crimson,
                    height: 34,
                    radius: 10,
                    lipHeight: 3.0,
                    onPressed: () => _raidFriend(revenge, isRevenge: true),
                    child: const GleamStrokeText(
                      'REVENGE!',
                      fontSize: 11,
                      strokeWidth: 2.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final f in friends)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: PrismTheme.insetCard(
              radius: 14,
              borderColor: f.biome.accent,
              borderOpacity: 0.48,
            ),
            child: Row(
              children: [
                ValueListenableBuilder<int>(
                  valueListenable: VisualAssets.instance.readyNotifier,
                  builder: (_, _, _) {
                    final tier = (f.ruinsNetWorth ~/ 600).clamp(1, 5);
                    final medal = VisualAssets.instance.medalSprite(tier);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0A1022),
                            border: Border.all(
                              color: f.biome.accent.withValues(alpha: 0.85),
                              width: 1.5,
                            ),
                          ),
                          child: GleamSpriteIcon(
                            spriteKey:
                                f.shields > 0 ? 'tile_sanctum' : 'tile_cursed',
                            isBoardProp: true,
                            fallbackGlyph: GleamGlyph.hammer,
                            size: 26,
                          ),
                        ),
                        if (medal != null)
                          Positioned(
                            right: -4,
                            bottom: -3,
                            child: RawImage(
                              image: medal,
                              width: 16,
                              height: 16,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${f.name} (${f.friendCode})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${f.biome.title} • NW ${f.ruinsNetWorth} • ${f.shields} Shields',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 112,
                  child: TactileButton(
                    key: Key('raid_btn_${f.friendCode}'),
                    tone: f.shields > 0
                        ? TactileTone.sapphire
                        : TactileTone.crimson,
                    height: 36,
                    radius: 11,
                    lipHeight: 3.5,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    onPressed: () => _raidFriend(f),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const GleamVectorIcon(
                          GleamGlyph.hammer,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GleamStrokeText(
                              f.shields > 0 ? 'Test Shield' : 'Shutdown!',
                              fontSize: 11,
                              strokeWidth: 2.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGiftingTab(
    List<FriendRuinProfile> friends,
    StickerAlbumState album,
  ) {
    final dupCards = [
      for (final card in StickerCatalog.cards)
        if (album.duplicatesOf(card.id) > 0) card,
    ];
    if (dupCards.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'No duplicate stickers yet! Open Relic Sticker Packs from Match-3 & the Ruins Board to gift duplicates for Karma Dice & Shards.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Colors.white70),
        ),
      );
    }
    final recipient = friends.isNotEmpty ? friends.first : null;
    return Column(
      children: [
        for (final card in dupCards)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: PrismTheme.insetCard(
              radius: 14,
              borderColor: const Color(0xFF00E676),
              borderOpacity: 0.5,
            ),
            child: Row(
              children: [
                const GleamSpriteIcon(
                  spriteKey: 'album',
                  fallbackGlyph: GleamGlyph.cards,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${card.name} (${card.rarity}★) • ${album.duplicatesOf(card.id)} Extra',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  child: TactileButton(
                    key: Key('gift_${card.id}'),
                    tone: TactileTone.emerald,
                    height: 34,
                    radius: 10,
                    lipHeight: 3.0,
                    enabled: recipient != null,
                    onPressed: recipient == null
                        ? null
                        : () {
                            if (vm.giftDuplicateToFriend(
                              recipient.friendCode,
                              card.id,
                            )) {
                              setState(() {
                                _statusBanner =
                                    'Gifted ${card.name} to ${recipient.name}! Earned Karma Dice & Shards.';
                              });
                            }
                          },
                    child: const GleamStrokeText(
                      'GIFT',
                      fontSize: 11.5,
                      strokeWidth: 2.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTournamentAndDuoTab(
    int tourneyPts,
    PartnerMonumentState partner,
    int diceAvailable,
  ) {
    final bracket = vm.socialService.buildFlashTournamentBracket(tourneyPts);
    final meta = vm.metaState;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(11),
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.62,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const GleamVectorIcon(
                    GleamGlyph.shield,
                    size: 18,
                    color: PrismTheme.goldAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '5-MEMBER GUILD VAULT • ${meta.guildStars}★',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: PrismTheme.goldAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              TactileProgressBar(
                value: (meta.guildStars / GuildVaultTier.catalog.last.starsRequired)
                    .clamp(0.0, 1.0),
                height: 7,
                colors: const [PrismTheme.goldAccent, Color(0xFFFF8F00)],
                borderColor: PrismTheme.goldAccent,
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tier in GuildVaultTier.catalog)
                    Builder(
                      builder: (_) {
                        final claimed =
                            meta.claimedGuildTiers.contains(tier.tierIndex);
                        final ready =
                            !claimed && meta.guildStars >= tier.starsRequired;
                        return InkWell(
                          key: Key('guild_vault_tier_${tier.tierIndex}'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: ready
                              ? () {
                                  if (vm.claimGuildChestTier(tier.tierIndex)) {
                                    setState(() {
                                      _statusBanner =
                                          'Claimed ${tier.title}: +${tier.rewardCoins} Coins, +${tier.rewardShards}✦, +${tier.rewardDice} Dice!';
                                    });
                                  }
                                }
                              : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: claimed
                                  ? const Color(0x3300E676)
                                  : (ready
                                      ? const Color(0x44FFD54F)
                                      : const Color(0xAA0A1022)),
                              border: Border.all(
                                color: claimed
                                    ? const Color(0xFF69F0AE)
                                    : (ready
                                        ? PrismTheme.goldAccent
                                        : Colors.white24),
                              ),
                            ),
                            child: Text(
                              claimed
                                  ? '${tier.title.split(' ').first} ✓'
                                  : (ready
                                      ? 'CLAIM ${tier.starsRequired}★'
                                      : '${tier.starsRequired}★ (+${tier.rewardShards}✦)'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: claimed
                                    ? const Color(0xFF69F0AE)
                                    : (ready
                                        ? PrismTheme.goldAccent
                                        : Colors.white60),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: const Color(0xFFEA80FC),
            borderOpacity: 0.55,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const GleamSpriteIcon(
                    spriteKey: 'crown',
                    fallbackGlyph: GleamGlyph.crown,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'DUO MONUMENT • Partner: ${partner.partnerName}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFEA80FC),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                'Total Progress: ${partner.totalPoints}/3000 (You ${partner.playerContribution} + Partner ${partner.partnerContribution})',
                style: const TextStyle(fontSize: 11.5, color: Colors.white70),
              ),
              const SizedBox(height: 6),
              TactileProgressBar(
                value: partner.completionRatio,
                height: 9,
                colors: const [Color(0xFFEA80FC), PrismTheme.goldAccent],
                borderColor: const Color(0xFFEA80FC),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  SizedBox(
                    width: 146,
                    child: TactileButton(
                      key: const Key('duo_boost_1'),
                      tone: TactileTone.emerald,
                      height: 36,
                      radius: 11,
                      lipHeight: 3.5,
                      enabled: diceAvailable >= 1,
                      onPressed: diceAvailable >= 1
                          ? () => vm.contributeToPartnerMonument(1)
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          '+35 Pts (1 Dice)',
                          fontSize: 11,
                          strokeWidth: 2.0,
                          fillColor:
                              diceAvailable >= 1 ? Colors.white : Colors.white54,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 152,
                    child: TactileButton(
                      key: const Key('duo_boost_5'),
                      tone: TactileTone.royalGold,
                      height: 36,
                      radius: 11,
                      lipHeight: 3.5,
                      enabled: diceAvailable >= 5,
                      onPressed: diceAvailable >= 5
                          ? () => vm.contributeToPartnerMonument(5)
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          '+175 Pts (5 Dice)',
                          fontSize: 11,
                          strokeWidth: 2.0,
                          strokeColor: const Color(0xFF3E2200),
                          fillColor:
                              diceAvailable >= 5 ? Colors.white : Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var idx = 0; idx < 4; idx++)
                    ActionChip(
                      label: Text(
                        partner.claimedMilestones.contains(idx)
                            ? 'Chest ${idx + 1} ✓'
                            : 'Chest ${idx + 1} (${PartnerMonumentState.milestoneTargets[idx]})',
                        style: const TextStyle(fontSize: 10.5),
                      ),
                      onPressed: partner.canClaimMilestone(idx)
                          ? () => vm.claimPartnerMilestone(idx)
                          : null,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          '48H FLASH TOURNAMENT BRACKET',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            color: Color(0xFFFFD54F),
          ),
        ),
        const SizedBox(height: 6),
        for (final entry in bracket)
          Container(
            margin: const EdgeInsets.only(bottom: 5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: PrismTheme.insetCard(
              radius: 12,
              borderColor: entry.isPlayer
                  ? PrismTheme.goldAccent
                  : (entry.rank <= 3 ? const Color(0xFF40E0FF) : Colors.white24),
              borderOpacity: entry.isPlayer ? 0.75 : 0.25,
            ),
            child: Row(
              children: [
                Text(
                  '#${entry.rank}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: entry.isPlayer
                        ? PrismTheme.goldAccent
                        : Colors.white60,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          entry.isPlayer ? FontWeight.w900 : FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  '${entry.points} pts',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF40E0FF),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
