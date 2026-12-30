import 'package:material_ui/material_ui.dart';

import '../../../domain/models/game_mode.dart';
import '../../../domain/models/gem_type.dart';
import '../../../domain/models/meta_progression.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../game/view_models/game_view_model.dart';

/// Interactive 4-tab illustrated visual handbook ("Sanctuary Codex") explaining
/// all match-3 combos, 6+ modes, 28-tile Ruins Board mechanics, sticker albums, and raids.
class HelpCodexModal extends StatefulWidget {
  const HelpCodexModal({
    super.key,
    required this.vm,
    required this.onClose,
    this.initialTab = 0,
  });

  final GameViewModel vm;
  final VoidCallback onClose;
  final int initialTab;

  @override
  State<HelpCodexModal> createState() => _HelpCodexModalState();
}

class _HelpCodexModalState extends State<HelpCodexModal> {
  late int _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 3);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final skin = widget.vm.activeSkin;

    return Material(
      key: const Key('gleam_help_modal'),
      color: Colors.black.withValues(alpha: 0.68),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: CarvedModalFrame(
              title: 'SANCTUARY CODEX',
              subtitle: 'Visual Guide • Rules • Odds',
              accentColor: PrismTheme.goldAccent,
              closeButtonKey: const Key('help_close_btn'),
              leading: const GleamSpriteIcon(
                spriteKey: 'help',
                fallbackGlyph: GleamGlyph.compass,
                size: 22,
                fallbackColor: PrismTheme.goldAccent,
              ),
              maxWidth: 500,
              maxHeight: (screen.height * 0.90).clamp(300.0, 740.0),
              lowFx: widget.vm.isLowFxActive,
              onClose: widget.onClose,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  children: [
                    TactileTabBar(
                      labels: const [
                        'Combos',
                        'Modes',
                        'Ruins Board',
                        'Album & Raids',
                      ],
                      selectedIndex: _tab,
                      onSelect: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: switch (_tab) {
                          0 => _buildCombosTab(skin),
                          1 => _buildModesTab(skin),
                          2 => _buildRuinsBoardTab(),
                          _ => _buildAlbumRaidsTab(),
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
  }

  Widget _buildCombosTab(GemSkinId skin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodexSection(
          title: 'CORE SWAP & CASCADE LOOP',
          accent: PrismTheme.cyanGlow,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BulletStep(
                numBadge: '1',
                title: 'Tap-Tap or Swipe Adjacent Gems',
                detail:
                    'Swap any two orthogonal crystals to line up 3+ identical colors horizontally or vertically.',
              ),
              SizedBox(height: 6),
              _BulletStep(
                numBadge: '2',
                title: 'Automated Gravity Cascades',
                detail:
                    'Overhead crystals drop straight down. Each consecutive cascade adds +1× to the turn score multiplier!',
              ),
              SizedBox(height: 6),
              _BulletStep(
                numBadge: '3',
                title: '4+ Match Forges a Special Tile',
                detail:
                    'Larger formations forge glowing power crystals at your swap cell—drag two specials together for megablasts!',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'SPECIAL GEM FORGE RECIPES',
          accent: PrismTheme.goldAccent,
          child: Column(
            children: [
              _RecipeRow(
                skin: skin,
                color: GemColor.ruby,
                special: SpecialType.none,
                recipe: '3-Match',
                name: 'Standard Clear',
                effect: '50 base pts × Stage × Cascade',
              ),
              const SizedBox(height: 8),
              _RecipeRow(
                skin: skin,
                color: GemColor.topaz,
                special: SpecialType.powerBlaster,
                recipe: '4-in-a-Row',
                name: 'Power-Blaster',
                effect: '3×3 explosive blast (+20 pts/tile)',
              ),
              const SizedBox(height: 8),
              _RecipeRow(
                skin: skin,
                color: GemColor.sapphire,
                special: SpecialType.crossNova,
                recipe: 'L / T 5-Match',
                name: 'Cross-Nova',
                effect: 'Clears entire Row + Column (15 tiles)',
              ),
              const SizedBox(height: 8),
              _RecipeRow(
                skin: skin,
                color: GemColor.diamond,
                special: SpecialType.prismaticOrb,
                recipe: '5-Straight',
                name: 'Prismatic Orb',
                effect: 'Swap with ANY crystal to zap its entire color!',
              ),
              const SizedBox(height: 8),
              _RecipeRow(
                skin: skin,
                color: GemColor.amethyst,
                special: SpecialType.superNova,
                recipe: '6+ Straight',
                name: 'Super-Nova',
                effect: 'Obliterates 3 full Rows + 3 full Columns!',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'SPECIAL × SPECIAL FUSION MATRIX',
          accent: const Color(0xFFEA80FC),
          child: const Column(
            children: [
              _FusionTile(
                pair: 'Blaster + Blaster',
                result: 'Enlarged 5×5 crater shockwave',
                color: Color(0xFFFFAB40),
              ),
              SizedBox(height: 5),
              _FusionTile(
                pair: 'Blaster + Cross-Nova',
                result: 'Triple-cross beams clear 3 Rows + 3 Columns',
                color: Color(0xFF40E0FF),
              ),
              SizedBox(height: 5),
              _FusionTile(
                pair: 'Prismatic Orb + Special',
                result: 'Converts ALL gems of that color into Specials!',
                color: Color(0xFFEA80FC),
              ),
              SizedBox(height: 5),
              _FusionTile(
                pair: 'Orb + Prismatic Orb',
                result: 'Total 64-tile Cosmic Cataclysm board wipe!',
                color: Color(0xFF69F0AE),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'IN-GAME POWER BOOSTERS',
          accent: const Color(0xFFFF7043),
          child: Row(
            children: const [
              Expanded(
                child: _MiniIconNote(
                  spriteKey: 'hammer',
                  glyph: GleamGlyph.hammer,
                  title: 'Prism Hammer',
                  desc: 'Shatter any single crystal or obstacle.',
                  color: Color(0xFFFF7043),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _MiniIconNote(
                  glyph: GleamGlyph.shuffle,
                  title: 'Cascade Shuffle',
                  desc: 'Scramble deadlocks into fresh moves.',
                  color: Color(0xFF80D8FF),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _MiniIconNote(
                  glyph: GleamGlyph.wand,
                  title: 'Nova Wand',
                  desc: 'Step-upgrade a crystal: Blaster -> Cross-Nova -> Super.',
                  color: Color(0xFFEA80FC),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'SANCTUARY OBSTACLES & MECHANICS',
          accent: const Color(0xFFFFAB40),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BulletStep(
                numBadge: 'C',
                title: 'Crystal Chain Lock',
                detail:
                    'Match or blast the locked crystal to snap its golden clasp before swapping it.',
              ),
              SizedBox(height: 6),
              _BulletStep(
                numBadge: 'M',
                title: 'Mirror Prism Node',
                detail:
                    'Strike with Cross-Nova or Blaster shockwaves to deflect beams and charge Prismatic energy!',
              ),
              SizedBox(height: 6),
              _BulletStep(
                numBadge: 'G',
                title: 'Dormant Magma Core',
                detail:
                    'Match or blast beside a glowing basalt core twice to hatch a free Power-Blaster!',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModesTab(GemSkinId skin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodexSection(
          title: '6 CLASSIC & ARCADE MODES',
          accent: const Color(0xFF40E0FF),
          child: Column(
            children: [
              for (final m in GameMode.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      ModePortalMedallion(mode: m, size: 38, skin: skin),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.title,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              m.subtitle,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'POKER-MATCH HAND BONUS RANKINGS',
          accent: const Color(0xFFEA80FC),
          child: const Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _BadgeChip('5-of-a-Kind • Mega Bonus', Color(0xFF69F0AE)),
              _BadgeChip('Flush (5 Same Color)', Color(0xFFEA80FC)),
              _BadgeChip('Four of a Kind', Color(0xFF40E0FF)),
              _BadgeChip('Full House', Color(0xFFFFD54F)),
              _BadgeChip('Three of a Kind', Color(0xFFFFAB40)),
              _BadgeChip('Two Pair / Pair', Color(0xFF9FB4D6)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'CAMPAIGN TRIALS & DICE ECONOMY',
          accent: PrismTheme.goldAccent,
          child: const Text(
            'Play Campaign Stages or reach score milestones in any mode to earn Twin Dice Rolls (+2 to +6 dice per stage) for the Ancient Ruins Board!',
            style: TextStyle(fontSize: 11.5, color: Colors.white70, height: 1.35),
          ),
        ),
      ],
    );
  }

  Widget _buildRuinsBoardTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodexSection(
          title: '28-TILE ANCIENT RUINS EXPEDITION',
          accent: PrismTheme.goldAccent,
          child: const Column(
            children: [
              _BoardTileGuideRow(
                spriteKey: 'tile_sanctum',
                fallbackGlyph: GleamGlyph.compass,
                name: 'Sanctum & Corner Gates',
                desc:
                    'Pass GO Temple Arch (+Coins & Dice), trigger High Roller 2× windows, or collect Relics.',
              ),
              SizedBox(height: 7),
              _BoardTileGuideRow(
                spriteKey: 'tile_coin',
                fallbackGlyph: GleamGlyph.sparkles,
                name: 'Gold Vault & Piggy Bank',
                desc:
                    'Every roll stashes bonus Coins into your Piggy Bank; Coin Spaces shower instant upgrade currency.',
              ),
              SizedBox(height: 7),
              _BoardTileGuideRow(
                spriteKey: 'tile_dice',
                fallbackGlyph: GleamGlyph.dice,
                name: 'Chance Cards & Dice Bonus',
                desc:
                    'Toggle ×1..×20 Multipliers before rolling! Doubles award extra rolls and multiply Milestone Chest progress.',
              ),
              SizedBox(height: 7),
              _BoardTileGuideRow(
                spriteKey: 'tile_cursed',
                fallbackGlyph: GleamGlyph.skull,
                name: 'Cursed Sand & Relic Duels',
                desc:
                    'Break Cursed locks via rolls or raid rivals in the Vault Heist & Shielded Shut-Down mini-games!',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: '5-TIER TEMPLE LANDMARKS & PRIZE DROP',
          accent: const Color(0xFF69F0AE),
          child: const Text(
            'Spend Ruin Coins to restore 5 Landmark tiers per Shrine Biome (1★ to 5★). Trigger Landmark Rush windows for -25% upgrade costs, spend Prize Drop tokens on Peg Plinko milestones, and customize 6 Sanctuary Axes (Gems, Board, Pawn, Dice, VFX, Profile) in the Hub Atelier.',
            style: TextStyle(fontSize: 11.5, color: Colors.white70, height: 1.35),
          ),
        ),
      ],
    );
  }

  Widget _buildAlbumRaidsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodexSection(
          title: 'RELIC STICKER ALBUM & STAR VAULTS',
          accent: PrismTheme.goldAccent,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GleamSpriteIcon(
                    spriteKey: 'album',
                    fallbackGlyph: GleamGlyph.cards,
                    size: 26,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Collect themed Sticker Sets across Board Milestones, Landmarks, and Season Tiers to unlock grand Coin + Dice jackpots.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                '• Duplicate Stickers convert automatically into Star Vault energy.\n'
                '• Exchange Stars for guaranteed Missing/5-Star Packs in the Album!\n'
                '• Pack Drop Odds — Green Pack (70% 1★ / 25% 2★ / 5% 3★+); Blue Pack (55% 3★ / 35% 4★ / 10% 5★); Purple Royal Pack (65% 4★ / 35% 5★).',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFFE1F5FE),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'SOCIAL RAIDS, GUILD VAULT & CO-OP MONUMENT',
          accent: const Color(0xFF69F0AE),
          child: const Row(
            children: [
              GleamSpriteIcon(
                spriteKey: 'friends',
                fallbackGlyph: GleamGlyph.crown,
                size: 26,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gift daily dice, execute Revenge Raids (+25% Coins), contribute Guild Stars toward 3 shared Squad Vault tiers, and grow your Partner Monument!',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _CodexSection(
          title: 'GLEAM CREDITS & LICENSES',
          accent: const Color(0xFF9FB4D6),
          child: const Text(
            'Gleam v3.0.0 ("Project Lumina") • Gem Puzzle & Ruins Diorama.\n'
            'UI Sprites & Dice: Kenney Game Assets / shorepine/kenney (CC0 1.0 Public Domain).\n'
            'GLSL Shaders & Backdrop FX: Inspired by erykkruk/flutter_shaders_ui (MIT License).\n'
            'Typography: Fredoka, Lilita One & Cinzel (SIL Open Font License 1.1).',
            style: TextStyle(fontSize: 11, color: Colors.white60, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class _CodexSection extends StatelessWidget {
  const _CodexSection({
    required this.title,
    required this.accent,
    required this.child,
  });

  final String title;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: PrismTheme.insetCard(
        radius: 16,
        borderColor: accent,
        borderOpacity: 0.45,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 12,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: accent,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _BulletStep extends StatelessWidget {
  const _BulletStep({
    required this.numBadge,
    required this.title,
    required this.detail,
  });

  final String numBadge;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF176), PrismTheme.goldDark],
            ),
            border: Border.all(color: Colors.white70, width: 1),
          ),
          child: Text(
            numBadge,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFF2B1700),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecipeRow extends StatelessWidget {
  const _RecipeRow({
    required this.skin,
    required this.color,
    required this.special,
    required this.recipe,
    required this.name,
    required this.effect,
  });

  final GemSkinId skin;
  final GemColor color;
  final SpecialType special;
  final String recipe;
  final String name;
  final String effect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black.withValues(alpha: 0.28),
        border: Border.all(color: color.primaryColor.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          GleamGemGlyph(
            color: color,
            special: special,
            size: 32,
            skin: skin,
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: PrismTheme.goldAccent.withValues(alpha: 0.16),
              border: Border.all(
                color: PrismTheme.goldAccent.withValues(alpha: 0.55),
              ),
            ),
            child: Text(
              recipe,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFF59D),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  effect,
                  style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FusionTile extends StatelessWidget {
  const _FusionTile({
    required this.pair,
    required this.result,
    required this.color,
  });

  final String pair;
  final String result;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$pair →',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            result,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniIconNote extends StatelessWidget {
  const _MiniIconNote({
    this.spriteKey,
    required this.glyph,
    required this.title,
    required this.desc,
    required this.color,
  });

  final String? spriteKey;
  final GleamGlyph glyph;
  final String title;
  final String desc;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black26,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          spriteKey != null
              ? GleamSpriteIcon(
                  spriteKey: spriteKey!,
                  fallbackGlyph: glyph,
                  size: 24,
                  fallbackColor: color,
                )
              : GleamVectorIcon(glyph, size: 22, color: color),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9.5, color: Colors.white60),
          ),
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _BoardTileGuideRow extends StatelessWidget {
  const _BoardTileGuideRow({
    required this.spriteKey,
    required this.fallbackGlyph,
    required this.name,
    required this.desc,
  });

  final String spriteKey;
  final GleamGlyph fallbackGlyph;
  final String name;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GleamSpriteIcon(
          spriteKey: spriteKey,
          isBoardProp: true,
          fallbackGlyph: fallbackGlyph,
          size: 34,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
