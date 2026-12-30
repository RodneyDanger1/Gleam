import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/sticker_album.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../game/view_models/game_view_model.dart';

class StickerAlbumSheet extends StatefulWidget {
  const StickerAlbumSheet({
    super.key,
    required this.vm,
    required this.onClose,
  });

  final GameViewModel vm;
  final VoidCallback onClose;

  @override
  State<StickerAlbumSheet> createState() => _StickerAlbumSheetState();
}

class _StickerAlbumSheetState extends State<StickerAlbumSheet> {
  int _selectedSet = 0;
  String? _statusMsg;
  final GlobalKey _albumStarKey = GlobalKey();
  final GlobalKey _albumLeadKey = GlobalKey();

  GameViewModel get vm => widget.vm;

  void _burstReward(
    GlobalKey? fromKey, {
    required String spriteKey,
    required Color color,
  }) {
    final overlay = FlyingRewardOverlay.maybeOf(context);
    if (overlay == null) return;
    overlay.launchBetweenKeys(
      fromKey: fromKey ?? _albumLeadKey,
      toKey: _albumStarKey,
      spriteKey: spriteKey,
      color: color,
      count: 6,
    );
  }

  Future<void> _openPack() async {
    final drop = vm.openNextStickerPack();
    if (drop == null) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _PackRevealModal(
        drop: drop,
        lowFx: vm.isLowFxActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([vm, vm.overlayNotifier]),
      builder: (context, _) {
        final meta = vm.metaState;
        final album = meta.stickerAlbum;
        final pending = meta.pendingStickerPacks;
        final setDef = StickerCatalog.sets[_selectedSet];
        final setCards = StickerCatalog.cardsInSet(_selectedSet);
        final ownedInSet = album.setOwnedCount(_selectedSet);
        final canClaimSet =
            album.isSetComplete(_selectedSet) &&
            !album.claimedSetRewards.contains(_selectedSet);

        return Material(
          color: const Color(0xCC03060F),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: CarvedModalFrame(
                  title: 'RELIC STICKER ALBUM (${album.uniqueOwnedCount}/81)',
                  subtitle:
                      '${album.availableStars}★ Vault Stars • ${album.wildStickers} Wild Cards',
                  accentColor: setDef.accent,
                  material: FrameMaterial.velvetRelic,
                  closeButtonKey: const Key('album_close_btn'),
                  leading: KeyedSubtree(
                    key: _albumLeadKey,
                    child: Image.asset(
                      'assets/sprites/prop_pack.png',
                      width: 28,
                      height: 28,
                      errorBuilder: (_, _, _) => const GleamSpriteIcon(
                        spriteKey: 'album',
                        fallbackGlyph: GleamGlyph.cards,
                        size: 24,
                      ),
                    ),
                  ),
                  trailingPill: KeyedSubtree(
                    key: _albumStarKey,
                    child: JewelResourcePill(
                      iconSpriteKey: 'quests',
                      fallbackGlyph: GleamGlyph.starFilled,
                      value: '${album.availableStars}★',
                      countValue: album.availableStars,
                      valueSuffix: '★',
                      accentColor: PrismTheme.goldAccent,
                      compact: true,
                    ),
                  ),
                  maxWidth: 520,
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                  lowFx: vm.isLowFxActive,
                  onClose: widget.onClose,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Pending Packs Banner + Shard Pack Store
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: PrismTheme.insetCard(
                            radius: 15,
                            borderColor: PrismTheme.goldAccent,
                            borderOpacity: 0.58,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const GleamSpriteIcon(
                                    spriteKey: 'album',
                                    fallbackGlyph: GleamGlyph.cards,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      pending.isNotEmpty
                                          ? '${pending.length} Sealed Pack(s) Waiting!'
                                          : 'Forge Packs with Shards (${meta.shards}✦)',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFFFFF59D),
                                      ),
                                    ),
                                  ),
                                  if (pending.isNotEmpty)
                                    SizedBox(
                                      width: 124,
                                      child: TactileButton(
                                        key: const Key('open_pack_btn'),
                                        tone: TactileTone.royalGold,
                                        height: 36,
                                        radius: 11,
                                        lipHeight: 3.5,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        onPressed: _openPack,
                                        child: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              GleamVectorIcon(
                                                GleamGlyph.sparkles,
                                                size: 14,
                                                color: Color(0xFF3E2200),
                                              ),
                                              SizedBox(width: 4),
                                              GleamStrokeText(
                                                'OPEN PACK',
                                                fontSize: 11.5,
                                                strokeWidth: 2.0,
                                                strokeColor: Color(0xFF3E2200),
                                              ),
                                            ],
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
                                  _PackBuyButton(
                                    label: 'Bronze (35✦)',
                                    tone: TactileTone.slate,
                                    enabled: meta.shards >= 35,
                                    onTap: () => vm.buyStickerPackWithShards(1),
                                  ),
                                  _PackBuyButton(
                                    label: 'Emerald (75✦)',
                                    tone: TactileTone.emerald,
                                    enabled: meta.shards >= 75,
                                    onTap: () => vm.buyStickerPackWithShards(2),
                                  ),
                                  _PackBuyButton(
                                    label: 'Gold (140✦)',
                                    tone: TactileTone.royalGold,
                                    enabled: meta.shards >= 140,
                                    onTap: () => vm.buyStickerPackWithShards(3),
                                  ),
                                  _PackBuyButton(
                                    key: const Key('coin_pack_1_btn'),
                                    label: 'Coins (900)',
                                    tone: TactileTone.slate,
                                    enabled:
                                        meta.expedition.ruinCoins >= 900,
                                    onTap: () =>
                                        vm.buyStickerPackWithCoins(1),
                                  ),
                                  _PackBuyButton(
                                    key: const Key('coin_pack_2_btn'),
                                    label: 'Coins (1.8K)',
                                    tone: TactileTone.sapphire,
                                    enabled:
                                        meta.expedition.ruinCoins >= 1800,
                                    onTap: () =>
                                        vm.buyStickerPackWithCoins(2),
                                  ),
                                ],
                              ),
                              if (vm.isGoldenBlitzActive) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    color: const Color(0x33FFD54F),
                                    border: Border.all(
                                      color: PrismTheme.goldAccent
                                          .withValues(alpha: 0.72),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GleamVectorIcon(
                                        GleamGlyph.sparkles,
                                        size: 13,
                                        color: PrismTheme.goldAccent,
                                      ),
                                      SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          'GOLDEN BLITZ ACTIVE • +1 Wild Odds in Gold Packs!',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFFFFF59D),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Duplicate Star Vault Exchange (legacy + v3 Grand tiers)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _VaultTradeChip(
                              key: const Key('star_vault_15'),
                              label: '15★ -> +10 Dice + Pack',
                              enabled: album.availableStars >= 15,
                              onTap: () {
                                if (vm.claimStarVaultChest(15)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'dice',
                                    color: PrismTheme.cyanGlow,
                                  );
                                  setState(() => _statusMsg =
                                      'Claimed Bronze Star Chest!');
                                }
                              },
                            ),
                            _VaultTradeChip(
                              key: const Key('star_vault_40'),
                              label: '40★ -> +28 Dice + Gold Pack',
                              enabled: album.availableStars >= 40,
                              onTap: () {
                                if (vm.claimStarVaultChest(40)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'dice',
                                    color: PrismTheme.goldAccent,
                                  );
                                  setState(() => _statusMsg =
                                      'Claimed Silver Star Chest!');
                                }
                              },
                            ),
                            _VaultTradeChip(
                              key: const Key('star_vault_80'),
                              label: '80★ -> +45 Dice +60✦ + Gold Pack',
                              enabled: album.availableStars >= 80,
                              onTap: () {
                                if (vm.claimStarVaultChest(80)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'dice',
                                    color: PrismTheme.goldAccent,
                                  );
                                  setState(() => _statusMsg =
                                      'Claimed Royal Star Chest!');
                                }
                              },
                            ),
                            _VaultTradeChip(
                              key: const Key('star_vault_150'),
                              label: '150★ -> +90 Dice +120✦ + Wild',
                              enabled: album.availableStars >= 150,
                              onTap: () {
                                if (vm.claimStarVaultChest(150)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'crown',
                                    color: const Color(0xFF00E676),
                                  );
                                  setState(() => _statusMsg =
                                      'Opened Vault Tier 1 (150★)!');
                                }
                              },
                            ),
                            _VaultTradeChip(
                              key: const Key('star_vault_400'),
                              label: '400★ -> +95 Dice +140✦ +Wild',
                              enabled: album.availableStars >= 400,
                              onTap: () {
                                if (vm.claimStarVaultChest(400)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'shard',
                                    color: PrismTheme.goldAccent,
                                  );
                                  setState(() => _statusMsg =
                                      'Opened Vault Tier 2 (400★)!');
                                }
                              },
                            ),
                            _VaultTradeChip(
                              key: const Key('star_vault_800'),
                              label: '800★ -> +220 Dice +280✦ +2 Wild',
                              enabled: album.availableStars >= 800,
                              onTap: () {
                                if (vm.claimStarVaultChest(800)) {
                                  _burstReward(
                                    _albumStarKey,
                                    spriteKey: 'crown',
                                    color: PrismTheme.goldAccent,
                                  );
                                  setState(() => _statusMsg =
                                      'Opened Grand Star Safe (800★)!');
                                }
                              },
                            ),
                          ],
                        ),

                        if (album.isAlbumComplete &&
                            !album.grandAlbumClaimed) ...[
                          const SizedBox(height: 8),
                          TactileButton(
                            tone: TactileTone.royalGold,
                            height: 44,
                            radius: 13,
                            onPressed: () {
                              vm.claimGrandAlbumReward();
                              _burstReward(
                                _albumLeadKey,
                                spriteKey: 'crown',
                                color: PrismTheme.goldAccent,
                              );
                            },
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GleamStrokeText(
                                'CLAIM GRAND ALBUM (+500 DICE, +600✦, +5000 COINS)',
                                fontSize: 11.5,
                                strokeWidth: 2.2,
                                strokeColor: Color(0xFF3E2200),
                              ),
                            ),
                          ),
                        ],

                        if (_statusMsg != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _statusMsg!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF00E676),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        // 9 Sets Selector Strip
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: StickerCatalog.sets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, idx) {
                              final s = StickerCatalog.sets[idx];
                              final owned = album.setOwnedCount(idx);
                              final selected = idx == _selectedSet;
                              return InkWell(
                                onTap: () =>
                                    setState(() => _selectedSet = idx),
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    gradient: selected
                                        ? LinearGradient(
                                            colors: [
                                              s.accent.withValues(alpha: 0.45),
                                              const Color(0xFF1A254B),
                                            ],
                                          )
                                        : null,
                                    color:
                                        selected ? null : const Color(0xFF10172D),
                                    border: Border.all(
                                      color: selected
                                          ? PrismTheme.goldAccent
                                          : Colors.white24,
                                      width: selected ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Text(
                                    '${s.title} ($owned/9)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: selected
                                          ? Colors.white
                                          : Colors.white70,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${setDef.title} ($ownedInSet/9) • Reward: +${setDef.rewardDice} Dice, +${setDef.rewardShards}✦',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: setDef.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  TactileProgressBar(
                                    value: (ownedInSet / 9.0).clamp(0.0, 1.0),
                                    height: 8,
                                    green: true,
                                    colors: [
                                      setDef.accent,
                                      PrismTheme.goldAccent,
                                    ],
                                    borderColor: setDef.accent,
                                  ),
                                ],
                              ),
                            ),
                            if (canClaimSet) ...[
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 96,
                                child: TactileButton(
                                  key: Key('claim_set_$_selectedSet'),
                                  tone: TactileTone.emerald,
                                  height: 36,
                                  radius: 10,
                                  lipHeight: 3.5,
                                  onPressed: () {
                                    vm.claimStickerSetReward(_selectedSet);
                                    _burstReward(
                                      _albumLeadKey,
                                      spriteKey: 'dice',
                                      color: setDef.accent,
                                    );
                                  },
                                  child: const GleamStrokeText(
                                    'CLAIM SET',
                                    fontSize: 11,
                                    strokeWidth: 2.0,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),

                        // 3x3 Sticker Cards Grid
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: setCards.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.86,
                          ),
                          itemBuilder: (context, i) {
                            final card = setCards[i];
                            final count = album.ownedCounts[card.id] ?? 0;
                            final owned = count > 0;
                            final canWild = !owned && album.wildStickers > 0;
                            return _StickerCardTile(
                              card: card,
                              count: count,
                              accent: setDef.accent,
                              lowFx: vm.isLowFxActive,
                              canApplyWild: canWild,
                              onApplyWild: () => vm.useWildSticker(card.id),
                              onInspect: () => showDialog<void>(
                                context: context,
                                builder: (_) => _StickerInspectDialog(
                                  card: card,
                                  setTitle: setDef.title,
                                  count: count,
                                  accent: setDef.accent,
                                  lowFx: vm.isLowFxActive,
                                  canApplyWild: canWild,
                                  onApplyWild: () {
                                    vm.useWildSticker(card.id);
                                    Navigator.of(context).pop();
                                  },
                                ),
                              ),
                            );
                          },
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
}

class _StickerCardArtwork extends StatelessWidget {
  const _StickerCardArtwork({
    required this.card,
    required this.accent,
    required this.owned,
    required this.lowFx,
    this.size = 44,
  });

  final StickerCardDef card;
  final Color accent;
  final bool owned;
  final bool lowFx;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.25),
          colors: [
            accent.withValues(alpha: owned ? 0.50 : 0.14),
            const Color(0xFF170B22),
            const Color(0xFF080510),
          ],
        ),
        border: Border.all(
          color: owned
              ? (card.isGold ? PrismTheme.goldAccent : accent)
                  .withValues(alpha: 0.85)
              : Colors.white12,
          width: card.isGold ? 1.7 : 1.15,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _HeraldicRelicArtPainter(
                setIndex: card.setIndex,
                cardIndex: card.cardIndex,
                rarity: card.rarity,
                isGold: card.isGold,
                accent: accent,
                owned: owned,
              ),
            ),
            if (!owned)
              Center(
                child: Container(
                  padding: EdgeInsets.all(size * 0.08),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xC8070B18),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: GleamVectorIcon(
                    GleamGlyph.lock,
                    size: size * 0.28,
                    color: Colors.white70,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (owned && !lowFx && (card.isGold || card.rarity >= 4)) {
      return GleamHoloFoilOverlay(
        lowFx: lowFx,
        intensity: card.isGold ? 0.34 : 0.22,
        child: art,
      );
    }
    return art;
  }
}

/// Procedural 81-card heraldic emblem compositor: 9 distinct biome crest frames
/// crossed with 9 sculpted relic silhouettes (`9 x 9 = 81` unique collector crests).
class _HeraldicRelicArtPainter extends CustomPainter {
  const _HeraldicRelicArtPainter({
    required this.setIndex,
    required this.cardIndex,
    required this.rarity,
    required this.isGold,
    required this.accent,
    required this.owned,
  });

  final int setIndex;
  final int cardIndex;
  final int rarity;
  final bool isGold;
  final Color accent;
  final bool owned;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) * 0.40;
    final alpha = owned ? 1.0 : 0.24;

    final primary = isGold
        ? const Color(0xFFFFE082)
        : Color.lerp(accent, Colors.white, 0.22)!;
    final deep = isGold
        ? const Color(0xFFB77B14)
        : Color.lerp(accent, const Color(0xFF0A0618), 0.55)!;

    // 1. Set-specific Biome Crest Frame (setIndex 0..8)
    final crestPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, r * 0.09)
      ..color = primary.withValues(alpha: 0.48 * alpha);

    switch (setIndex % 9) {
      case 0: // Sunstone Radiant Rays
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4;
          canvas.drawLine(
            c + Offset(cos(a) * r * 0.72, sin(a) * r * 0.72),
            c + Offset(cos(a) * r * 1.04, sin(a) * r * 1.04),
            crestPaint,
          );
        }
      case 1: // Obsidian Octagon Frame
        final oct = Path();
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4 + pi / 8;
          final pt = c + Offset(cos(a) * r * 0.96, sin(a) * r * 0.96);
          i == 0 ? oct.moveTo(pt.dx, pt.dy) : oct.lineTo(pt.dx, pt.dy);
        }
        oct.close();
        canvas.drawPath(oct, crestPaint);
      case 2: // Jade Lotus Petals
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3;
          canvas.drawCircle(
            c + Offset(cos(a) * r * 0.58, sin(a) * r * 0.58),
            r * 0.36,
            crestPaint,
          );
        }
      case 3: // Sapphire Compass Rose
        canvas.drawCircle(c, r * 0.92, crestPaint);
        canvas.drawLine(
          c + Offset(-r, 0),
          c + Offset(r, 0),
          crestPaint,
        );
        canvas.drawLine(
          c + Offset(0, -r),
          c + Offset(0, r),
          crestPaint,
        );
      case 4: // Amethyst Twin Crescents
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.92),
          -pi * 0.75,
          pi * 0.9,
          false,
          crestPaint,
        );
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.92),
          pi * 0.25,
          pi * 0.9,
          false,
          crestPaint,
        );
      case 5: // Magma Diamond Lattice
        final dm = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(dm, crestPaint);
      case 6: // Frost Hexagon Seal
        final hex = Path();
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3;
          final pt = c + Offset(cos(a) * r * 0.95, sin(a) * r * 0.95);
          i == 0 ? hex.moveTo(pt.dx, pt.dy) : hex.lineTo(pt.dx, pt.dy);
        }
        hex.close();
        canvas.drawPath(hex, crestPaint);
      case 7: // Pharaoh Pyramid Chevron
        final tri = Path()
          ..moveTo(c.dx, c.dy - r * 0.98)
          ..lineTo(c.dx + r * 0.96, c.dy + r * 0.82)
          ..lineTo(c.dx - r * 0.96, c.dy + r * 0.82)
          ..close();
        canvas.drawPath(tri, crestPaint);
      default: // Astral Ouroboros Double Ring
        canvas.drawCircle(c, r * 0.96, crestPaint);
        canvas.drawCircle(c, r * 0.74, crestPaint);
    }

    // 2. Card-specific Sculpted Relic Silhouette (cardIndex 0..8)
    final relicBounds = Rect.fromCircle(center: c, radius: r * 0.78);
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.92 * alpha),
          primary.withValues(alpha: 0.95 * alpha),
          deep.withValues(alpha: 0.95 * alpha),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(relicBounds);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, r * 0.08)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.88 * alpha);

    final path = Path();
    switch (cardIndex % 9) {
      case 0: // Royal Scepter
        path
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: c + Offset(0, r * 0.24),
              width: r * 0.22,
              height: r * 0.96,
            ),
            Radius.circular(r * 0.1),
          ))
          ..moveTo(c.dx, c.dy - r * 0.78)
          ..lineTo(c.dx + r * 0.40, c.dy - r * 0.34)
          ..lineTo(c.dx, c.dy + r * 0.04)
          ..lineTo(c.dx - r * 0.40, c.dy - r * 0.34)
          ..close();
      case 1: // Sunblade Greatsword
        path
          ..moveTo(c.dx, c.dy - r * 0.86)
          ..lineTo(c.dx + r * 0.22, c.dy + r * 0.18)
          ..lineTo(c.dx + r * 0.52, c.dy + r * 0.18)
          ..lineTo(c.dx + r * 0.52, c.dy + r * 0.34)
          ..lineTo(c.dx + r * 0.14, c.dy + r * 0.34)
          ..lineTo(c.dx + r * 0.14, c.dy + r * 0.78)
          ..lineTo(c.dx - r * 0.14, c.dy + r * 0.78)
          ..lineTo(c.dx - r * 0.14, c.dy + r * 0.34)
          ..lineTo(c.dx - r * 0.52, c.dy + r * 0.34)
          ..lineTo(c.dx - r * 0.52, c.dy + r * 0.18)
          ..lineTo(c.dx - r * 0.22, c.dy + r * 0.18)
          ..close();
      case 2: // Jeweled Sanctuary Chalice
        path
          ..moveTo(c.dx - r * 0.56, c.dy - r * 0.62)
          ..lineTo(c.dx + r * 0.56, c.dy - r * 0.62)
          ..quadraticBezierTo(c.dx + r * 0.44, c.dy + r * 0.10, c.dx + r * 0.14,
              c.dy + r * 0.18)
          ..lineTo(c.dx + r * 0.14, c.dy + r * 0.54)
          ..lineTo(c.dx + r * 0.44, c.dy + r * 0.72)
          ..lineTo(c.dx - r * 0.44, c.dy + r * 0.72)
          ..lineTo(c.dx - r * 0.14, c.dy + r * 0.54)
          ..lineTo(c.dx - r * 0.14, c.dy + r * 0.18)
          ..quadraticBezierTo(c.dx - r * 0.44, c.dy + r * 0.10,
              c.dx - r * 0.56, c.dy - r * 0.62)
          ..close();
      case 3: // Celestial Astrolabe Star
        for (var i = 0; i < 8; i++) {
          final outerR = i.isEven ? r * 0.82 : r * 0.36;
          final a = i * pi / 4 - pi / 2;
          final pt = c + Offset(cos(a) * outerR, sin(a) * outerR);
          i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        path.close();
      case 4: // Winged Scarab Amulet
        path
          ..addOval(Rect.fromCenter(
              center: c, width: r * 0.62, height: r * 0.92))
          ..moveTo(c.dx - r * 0.26, c.dy - r * 0.15)
          ..quadraticBezierTo(c.dx - r * 0.92, c.dy - r * 0.56,
              c.dx - r * 0.76, c.dy + r * 0.28)
          ..close()
          ..moveTo(c.dx + r * 0.26, c.dy - r * 0.15)
          ..quadraticBezierTo(c.dx + r * 0.92, c.dy - r * 0.56,
              c.dx + r * 0.76, c.dy + r * 0.28)
          ..close();
      case 5: // Sovereign Crown
        path
          ..moveTo(c.dx - r * 0.66, c.dy + r * 0.46)
          ..lineTo(c.dx - r * 0.76, c.dy - r * 0.36)
          ..lineTo(c.dx - r * 0.32, c.dy + r * 0.04)
          ..lineTo(c.dx, c.dy - r * 0.62)
          ..lineTo(c.dx + r * 0.32, c.dy + r * 0.04)
          ..lineTo(c.dx + r * 0.76, c.dy - r * 0.36)
          ..lineTo(c.dx + r * 0.66, c.dy + r * 0.46)
          ..close();
      case 6: // Heraldic Aegis Shield
        path
          ..moveTo(c.dx, c.dy - r * 0.78)
          ..lineTo(c.dx + r * 0.64, c.dy - r * 0.48)
          ..quadraticBezierTo(
              c.dx + r * 0.60, c.dy + r * 0.36, c.dx, c.dy + r * 0.82)
          ..quadraticBezierTo(c.dx - r * 0.60, c.dy + r * 0.36,
              c.dx - r * 0.64, c.dy - r * 0.48)
          ..close();
      case 7: // Prophecy Tablet Scroll
        path.addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: r * 1.04, height: r * 1.24),
          Radius.circular(r * 0.18),
        ));
      default: // Prismatic Sacred Lotus
        for (final angle in [-0.52, 0.0, 0.52]) {
          canvas.save();
          canvas.translate(c.dx, c.dy + r * 0.32);
          canvas.rotate(angle);
          final petal = Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(r * 0.38, -r * 0.52, 0, -r * 1.02)
            ..quadraticBezierTo(-r * 0.38, -r * 0.52, 0, 0)
            ..close();
          canvas.drawPath(petal, fillPaint);
          canvas.drawPath(petal, rimPaint);
          canvas.restore();
        }
        return;
    }

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, rimPaint);

    // Center inlay gem pip scaled by rarity
    canvas.drawCircle(
      c,
      r * (0.14 + rarity * 0.025),
      Paint()
        ..color = (isGold ? const Color(0xFF40E0FF) : PrismTheme.goldAccent)
            .withValues(alpha: 0.95 * alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _HeraldicRelicArtPainter oldDelegate) =>
      oldDelegate.setIndex != setIndex ||
      oldDelegate.cardIndex != cardIndex ||
      oldDelegate.owned != owned ||
      oldDelegate.accent != accent;
}

class _StickerCardTile extends StatelessWidget {
  const _StickerCardTile({
    required this.card,
    required this.count,
    required this.accent,
    required this.lowFx,
    required this.canApplyWild,
    required this.onApplyWild,
    required this.onInspect,
  });

  final StickerCardDef card;
  final int count;
  final Color accent;
  final bool lowFx;
  final bool canApplyWild;
  final VoidCallback onApplyWild;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final owned = count > 0;

    final tileBody = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: owned
              ? [
                  accent.withValues(alpha: card.isGold ? 0.38 : 0.24),
                  const Color(0xFF1A0E26),
                ]
              : const [Color(0xCC161224), Color(0xCC0B0914)],
        ),
        border: Border.all(
          color: owned
              ? (card.isGold ? PrismTheme.goldAccent : accent)
              : Colors.white12,
          width: owned ? 1.8 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0xFF050814), offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '★' * card.rarity,
                style: TextStyle(
                  fontSize: 8.5,
                  color: owned ? PrismTheme.goldAccent : Colors.white24,
                ),
              ),
              if (count > 1)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: const Color(0xFFFF6D00),
                  ),
                  child: Text(
                    '+${count - 1}',
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _StickerCardArtwork(
                  card: card,
                  accent: accent,
                  owned: owned,
                  lowFx: lowFx,
                  size: 40,
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                card.name,
                maxLines: canApplyWild ? 1 : 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.0,
                  fontWeight: FontWeight.w800,
                  color: owned ? Colors.white : Colors.white54,
                ),
              ),
              if (canApplyWild)
                TextButton(
                  onPressed: onApplyWild,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    minimumSize: const Size(0, 16),
                  ),
                  child: const Text(
                    'USE WILD',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return GestureDetector(
      key: Key('sticker_tile_${card.id}'),
      onTap: onInspect,
      child: owned && card.isGold && !lowFx
          ? ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: GleamHoloFoilOverlay(
                lowFx: lowFx,
                intensity: 0.25,
                child: tileBody,
              ),
            )
          : tileBody,
    );
  }
}

class _StickerInspectDialog extends StatefulWidget {
  const _StickerInspectDialog({
    required this.card,
    required this.setTitle,
    required this.count,
    required this.accent,
    required this.lowFx,
    required this.canApplyWild,
    required this.onApplyWild,
  });

  final StickerCardDef card;
  final String setTitle;
  final int count;
  final Color accent;
  final bool lowFx;
  final bool canApplyWild;
  final VoidCallback onApplyWild;

  @override
  State<_StickerInspectDialog> createState() => _StickerInspectDialogState();
}

class _StickerInspectDialogState extends State<_StickerInspectDialog> {
  Offset _tilt = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final owned = widget.count > 0;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Material(
          key: const Key('sticker_inspect_dialog'),
          color: Colors.transparent,
          child: CarvedModalFrame(
            title: widget.card.name.toUpperCase(),
            subtitle:
                '${widget.setTitle} • ${'★' * widget.card.rarity} ${widget.card.isGold ? 'GOLD HOLO' : 'RELIC'}',
            accentColor:
                widget.card.isGold ? PrismTheme.goldAccent : widget.accent,
            material: FrameMaterial.velvetRelic,
            maxWidth: 330,
            maxHeight: MediaQuery.sizeOf(context).height - 24,
            lowFx: widget.lowFx,
            onClose: () => Navigator.of(context).pop(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    key: const Key('sticker_inspect_tilt_pad'),
                    onPanUpdate: (d) {
                      setState(() {
                        _tilt = Offset(
                          (_tilt.dx + d.delta.dx * 0.008).clamp(-0.42, 0.42),
                          (_tilt.dy - d.delta.dy * 0.008).clamp(-0.34, 0.34),
                        );
                      });
                    },
                    onPanEnd: (_) => setState(() => _tilt = Offset.zero),
                    child: TweenAnimationBuilder<Offset>(
                      tween: Tween<Offset>(end: _tilt),
                      duration: const Duration(milliseconds: 140),
                      builder: (_, t, child) {
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0018)
                            ..rotateY(t.dx)
                            ..rotateX(t.dy),
                          child: child,
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: GleamHoloFoilOverlay(
                          lowFx: widget.lowFx || !owned || widget.card.rarity < 4,
                          intensity: widget.card.isGold ? 0.35 : 0.22,
                          child: Container(
                            width: 210,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: owned
                                    ? [
                                        widget.accent.withValues(alpha: 0.45),
                                        const Color(0xFF1A0E28),
                                      ]
                                    : const [
                                        Color(0xFF161226),
                                        Color(0xFF070510),
                                      ],
                              ),
                              border: Border.all(
                                color: widget.card.isGold
                                    ? PrismTheme.goldAccent
                                    : widget.accent,
                                width: 2.0,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '★' * widget.card.rarity,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: PrismTheme.goldAccent,
                                      ),
                                    ),
                                    Text(
                                      owned
                                          ? 'OWNED ×${widget.count}'
                                          : 'UNCOLLECTED',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: owned
                                            ? const Color(0xFF69F0AE)
                                            : Colors.white54,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _StickerCardArtwork(
                                  card: widget.card,
                                  accent: widget.accent,
                                  owned: owned,
                                  lowFx: widget.lowFx,
                                  size: 112,
                                ),
                                const SizedBox(height: 10),
                                GleamStrokeText(
                                  widget.card.name,
                                  fontSize: 14,
                                  strokeWidth: 2.4,
                                  maxLines: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    owned
                        ? 'Drag card to tilt holo foil • Duplicates convert into ${widget.card.rarity}★ Vault Stars!'
                        : 'Drag to inspect • Find in packs or forge with a Wild Card.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (widget.canApplyWild) ...[
                    const SizedBox(height: 10),
                    TactileButton(
                      tone: TactileTone.royalGold,
                      height: 38,
                      radius: 12,
                      onPressed: widget.onApplyWild,
                      child: const GleamStrokeText(
                        'UNLOCK WITH WILD CARD',
                        fontSize: 12,
                        strokeWidth: 2.2,
                        strokeColor: Color(0xFF3E2200),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PackRevealModal extends StatefulWidget {
  const _PackRevealModal({
    required this.drop,
    this.lowFx = false,
  });

  final StickerPackDrop drop;
  final bool lowFx;

  @override
  State<_PackRevealModal> createState() => _PackRevealModalState();
}

class _PackRevealModalState extends State<_PackRevealModal>
    with SingleTickerProviderStateMixin {
  bool _peeled = false;
  double _tearDragX = 0.0;
  late final AnimationController _flipCtrl;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _triggerTearOpen() {
    if (_peeled) return;
    setState(() {
      _peeled = true;
      _tearDragX = 0.0;
    });
    _flipCtrl.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final tierTitle = switch (widget.drop.packTier) {
      3 => 'GOLD HOLO PACK',
      2 => 'EMERALD RELIC PACK',
      _ => 'BRONZE RELIC PACK',
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: CarvedModalFrame(
          title: tierTitle,
          accentColor: PrismTheme.goldAccent,
          material: FrameMaterial.sanctuaryGold,
          maxWidth: 386,
          lowFx: widget.lowFx,
          onClose: () => Navigator.of(context).pop(),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_peeled)
                  GestureDetector(
                    key: const Key('peel_pack_tap'),
                    onTap: _triggerTearOpen,
                    onHorizontalDragUpdate: (d) {
                      setState(() => _tearDragX += d.delta.dx);
                      if (_tearDragX.abs() > 36) {
                        _triggerTearOpen();
                      }
                    },
                    onHorizontalDragEnd: (_) {
                      if (!_peeled) setState(() => _tearDragX = 0.0);
                    },
                    child: Column(
                      children: [
                        Transform.translate(
                          offset: Offset(_tearDragX.clamp(-24.0, 24.0), 0),
                          child: Transform.rotate(
                            angle: (_tearDragX * 0.004).clamp(-0.14, 0.14),
                            child: Image.asset(
                              'assets/sprites/prop_pack.png',
                              width: 112,
                              height: 112,
                              errorBuilder: (_, _, _) => const GleamVectorIcon(
                                GleamGlyph.sparkles,
                                size: 72,
                                color: PrismTheme.goldAccent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const OrnateRibbonBanner(
                          title: 'TAP OR SWIPE TO TEAR OPEN!',
                          accentColor: PrismTheme.goldAccent,
                          fontSize: 12.5,
                        ),
                      ],
                    ),
                  )
                else ...[
                  AnimatedBuilder(
                    animation: _flipCtrl,
                    builder: (context, _) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (var idx = 0; idx < widget.drop.cards.length; idx++)
                            Builder(
                              builder: (_) {
                                final c = widget.drop.cards[idx];
                                final setDef = StickerCatalog.sets[c.setIndex];
                                final staggerStart = idx * 0.12;
                                final localT =
                                    ((_flipCtrl.value - staggerStart) /
                                            (1.0 - staggerStart))
                                        .clamp(0.0, 1.0);
                                final eased =
                                    Curves.easeOutBack.transform(localT);
                                final angle = (1.0 - eased) * pi;
                                final faceUp = eased >= 0.48;
                                final isNew =
                                    widget.drop.newCardIds.contains(c.id);

                                return Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0014)
                                    ..rotateY(
                                      faceUp ? (1.0 - eased) * 0.35 : angle,
                                    ),
                                  child: Container(
                                    width: 108,
                                    padding: const EdgeInsets.all(8),
                                    decoration: PrismTheme.insetCard(
                                      radius: 14,
                                      borderColor: !faceUp
                                          ? PrismTheme.cyanGlow
                                          : (isNew
                                              ? const Color(0xFF00E676)
                                              : PrismTheme.goldAccent),
                                    ),
                                    child: !faceUp
                                        ? const SizedBox(
                                            height: 76,
                                            child: Center(
                                              child: GleamVectorIcon(
                                                GleamGlyph.sparkles,
                                                color: PrismTheme.goldAccent,
                                                size: 28,
                                              ),
                                            ),
                                          )
                                        : Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                isNew
                                                    ? 'NEW!'
                                                    : '+${c.rarity}★',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                  color: isNew
                                                      ? const Color(0xFF00E676)
                                                      : PrismTheme.goldAccent,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              _StickerCardArtwork(
                                                card: c,
                                                accent: setDef.accent,
                                                owned: true,
                                                lowFx: widget.lowFx,
                                                size: 42,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                c.name,
                                                maxLines: 2,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TactileButton(
                    tone: TactileTone.emerald,
                    height: 42,
                    radius: 12,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const GleamStrokeText(
                      'COLLECT STICKERS',
                      fontSize: 13,
                      strokeWidth: 2.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PackBuyButton extends StatelessWidget {
  const _PackBuyButton({
    super.key,
    required this.label,
    required this.tone,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final TactileTone tone;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: TactileButton(
        tone: tone,
        height: 32,
        radius: 10,
        lipHeight: 3.0,
        enabled: enabled,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        onPressed: enabled ? onTap : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: GleamStrokeText(
            label,
            fontSize: 11,
            strokeWidth: 2.0,
            fillColor: enabled ? Colors.white : Colors.white54,
          ),
        ),
      ),
    );
  }
}

class _VaultTradeChip extends StatelessWidget {
  const _VaultTradeChip({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactileButton(
      tone: enabled ? TactileTone.amethyst : TactileTone.slate,
      height: 32,
      radius: 10,
      lipHeight: 3.0,
      enabled: enabled,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      onPressed: enabled ? onTap : null,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: enabled ? Colors.white : Colors.white54,
        ),
      ),
    );
  }
}
