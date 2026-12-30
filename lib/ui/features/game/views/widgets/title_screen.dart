import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/game_mode.dart';
import '../../../../../domain/models/gem_type.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../core/gleam_brand_widgets.dart';
import '../../../../core/tactile_ui.dart';
import '../../../../core/theme.dart';
import '../../../../core/visual_assets.dart';
import '../../view_models/game_view_model.dart';
import '../painters/gem_painter.dart';

/// Blockbuster casual-luxury interactive Title & Home Sanctuary screen for Gleam.
class GleamTitleScreen extends StatefulWidget {
  const GleamTitleScreen({
    super.key,
    required this.vm,
    required this.onPlayMode,
    required this.onPlayDaily,
    required this.onOpenHub,
    required this.onOpenMenu,
    this.onOpenBoard,
    this.onPlayCampaign,
    this.onOpenCampaignMap,
    this.onOpenAlbum,
    this.onOpenSocial,
    this.onOpenHelp,
  });

  final GameViewModel vm;
  final void Function(GameMode mode) onPlayMode;
  final VoidCallback onPlayDaily;
  final void Function(int tabIndex) onOpenHub;
  final VoidCallback onOpenMenu;
  final VoidCallback? onOpenBoard;
  final VoidCallback? onPlayCampaign;
  final VoidCallback? onOpenCampaignMap;
  final VoidCallback? onOpenAlbum;
  final VoidCallback? onOpenSocial;
  final VoidCallback? onOpenHelp;

  @override
  State<GleamTitleScreen> createState() => _GleamTitleScreenState();
}

class _GleamTitleScreenState extends State<GleamTitleScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambientCtrl;
  late final PageController _pageCtrl;
  late int _selectedIndex;

  GameViewModel get vm => widget.vm;

  @override
  void initState() {
    super.initState();
    _selectedIndex = GameMode.values.indexOf(vm.engine.mode).clamp(0, 5);
    _pageCtrl = PageController(
      initialPage: _selectedIndex,
      viewportFraction: 0.78,
    );
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _ambientCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compactH = screen.height < 520;
    final selectedMode = GameMode.values[_selectedIndex];

    return Material(
      key: const Key('gleam_title_screen'),
      color: const Color(0xFF050814),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live Cosmic Nebula + Painted Twilight Ruins Backdrop
          AnimatedBuilder(
            animation: _ambientCtrl,
            builder: (context, _) {
              return CustomPaint(
                painter: _TitleCosmicBackdropPainter(
                  phase: vm.settings.reducedMotion
                      ? 0.0
                      : _ambientCtrl.value * 2 * pi,
                  theme: vm.activeTheme,
                  lowFx: vm.isLowFxActive,
                ),
              );
            },
          ),
          IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: VisualAssets.instance.readyNotifier,
              builder: (_, _, _) {
                final bg = VisualAssets.instance
                        .backdropSprite(vm.activeBackdrop.assetKey) ??
                    VisualAssets.instance.twilightBackdrop;
                if (bg == null) return const SizedBox.shrink();
                return Opacity(
                  opacity: 0.58,
                  child: RawImage(
                    image: bg,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.low,
                  ),
                );
              },
            ),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x66040712),
                    Color(0x140A1432),
                    Color(0xB8040712),
                  ],
                ),
              ),
            ),
          ),

          // 2. Main Interactive Sanctuary Content
          SafeArea(
            child: ListenableBuilder(
              listenable: vm,
              builder: (context, _) {
                final meta = vm.metaState;
                final skin = vm.activeSkin;
                return Column(
                  children: [
                    // Top Status Bar
                    _buildTopStatusBar(meta, skin),

                    // Scrollable Center Stage (safe on any portrait / landscape aspect)
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          vertical: compactH ? 4 : 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Gleam Hero Crest & Carved Gold Wordmark
                            AnimatedBuilder(
                              animation: _ambientCtrl,
                              builder: (context, _) => GleamBrandEmblem(
                                size: compactH ? 72 : 92,
                                phase: vm.settings.reducedMotion
                                    ? 0.0
                                    : _ambientCtrl.value * 2 * pi,
                                skin: skin,
                              ),
                            ),
                            SizedBox(height: compactH ? 4 : 6),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: compactH ? 18 : 24,
                                vertical: compactH ? 4 : 6,
                              ),
                              decoration: PrismTheme.materialCard(
                                FrameMaterial.sanctuaryGold,
                                radius: 18,
                                borderOpacity: 0.84,
                              ),
                              child: GleamStrokeText(
                                'GLEAM',
                                fontFamily: PrismTheme.stencilFont,
                                fontSize: compactH ? 28 : 36,
                                letterSpacing: 6.5,
                                strokeWidth: 4.0,
                                strokeColor: const Color(0xFF0A0D1E),
                                gradientColors: const [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFFFF3B0),
                                  PrismTheme.goldAccent,
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            // Sunfire Win-Streak Brazier + Rank Crest Row
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3.5,
                                  ),
                                  decoration: PrismTheme.materialCard(
                                    FrameMaterial.ruinsStone,
                                    radius: 12,
                                    borderColor: meta.division.accentColor,
                                    borderOpacity: 0.65,
                                  ),
                                  child: Text(
                                    '${meta.rankTitle.toUpperCase()} • ${meta.division.name.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.4,
                                      color: meta.division.accentColor,
                                    ),
                                  ),
                                ),
                                Container(
                                  key: const Key('title_sunfire_brazier'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: PrismTheme.materialCard(
                                    FrameMaterial.sanctuaryGold,
                                    radius: 12,
                                    borderColor: meta.prismStreak > 0
                                        ? const Color(0xFFFF9100)
                                        : Colors.white24,
                                    borderOpacity:
                                        meta.prismStreak > 0 ? 0.90 : 0.40,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const GleamSpriteIcon(
                                        spriteKey: 'flame',
                                        fallbackGlyph: GleamGlyph.flame,
                                        size: 14,
                                        fallbackColor: Color(0xFFFF9100),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        meta.prismStreak > 0
                                            ? 'SUNFIRE ×${meta.prismStreak}/3'
                                            : 'SUNFIRE CROWN 0/3',
                                        style: TextStyle(
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w900,
                                          color: meta.prismStreak > 0
                                              ? const Color(0xFFFFE082)
                                              : Colors.white60,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compactH ? 8 : 11),

                            // 6-Mode Interactive Gilded Sanctuary Arch Carousel
                            SizedBox(
                              height: compactH ? 132 : 166,
                              child: PageView.builder(
                                controller: _pageCtrl,
                                itemCount: GameMode.values.length,
                                onPageChanged: (idx) {
                                  setState(() => _selectedIndex = idx);
                                },
                                itemBuilder: (context, idx) {
                                  final m = GameMode.values[idx];
                                  final active = idx == _selectedIndex;
                                  final best = vm.highScores[m] ?? 0;
                                  return AnimatedScale(
                                    scale: active ? 1.0 : 0.91,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    child: _ModePortalCard(
                                      mode: m,
                                      bestScore: best,
                                      stars:
                                          ModeMasteryHelper.starsFor(m, best),
                                      isSelected: active,
                                      skin: skin,
                                      onTap: () => widget.onPlayMode(m),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 7),

                            // Carousel Gold Dots
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0;
                                    i < GameMode.values.length;
                                    i++)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: i == _selectedIndex ? 20 : 7,
                                    height: 7,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(5),
                                      gradient: i == _selectedIndex
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFFFFF59D),
                                                PrismTheme.goldAccent,
                                              ],
                                            )
                                          : null,
                                      color: i == _selectedIndex
                                          ? null
                                          : Colors.white30,
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: compactH ? 9 : 12),

                            // Primary Hero Play & Daily Run Tactile CTAs
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 420),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: _HeroPlayButton(
                                        key: const Key('title_play_btn'),
                                        label:
                                            'PLAY ${selectedMode.shortTitle}',
                                        reducedMotion:
                                            vm.settings.reducedMotion,
                                        gradientBorderProgram: vm.isLowFxActive
                                            ? null
                                            : VisualAssets
                                                .instance.gradientBorderProgram,
                                        shaderTime: _ambientCtrl.value * 4.0,
                                        onTap: () =>
                                            widget.onPlayMode(selectedMode),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 2,
                                      child: _DailyRunButton(
                                        key: const Key('title_daily_btn'),
                                        bestScore: meta.dailyChallengeBestScore,
                                        onTap: widget.onPlayDaily,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (widget.onOpenBoard != null ||
                                widget.onPlayCampaign != null) ...[
                              const SizedBox(height: 8),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 18),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 420),
                                  child: Row(
                                    children: [
                                      if (widget.onOpenBoard != null)
                                        Expanded(
                                          child: TactileButton(
                                            key: const Key('title_board_btn'),
                                            tone: TactileTone.amethyst,
                                            height: 44,
                                            radius: 14,
                                            lipHeight: 4.5,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            onPressed: widget.onOpenBoard,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const GleamSpriteIcon(
                                                  spriteKey: 'dice',
                                                  isBoardProp: true,
                                                  fallbackGlyph: GleamGlyph.dice,
                                                  size: 20,
                                                  fallbackColor: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: GleamStrokeText(
                                                      'RELIC RUN (${meta.expedition.dice})',
                                                      fontSize: 12.5,
                                                      strokeWidth: 2.6,
                                                      maxLines: 1,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      if (widget.onOpenBoard != null &&
                                          widget.onPlayCampaign != null)
                                        const SizedBox(width: 8),
                                      if (widget.onPlayCampaign != null)
                                        Expanded(
                                          child: TactileButton(
                                            key:
                                                const Key('title_campaign_btn'),
                                            tone: TactileTone.sapphire,
                                            height: 44,
                                            radius: 14,
                                            lipHeight: 4.5,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            onPressed: widget.onPlayCampaign,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const GleamSpriteIcon(
                                                  spriteKey: 'compass',
                                                  fallbackGlyph:
                                                      GleamGlyph.compass,
                                                  size: 19,
                                                  fallbackColor: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: GleamStrokeText(
                                                      'STAGE ${meta.campaignLevel}',
                                                      fontSize: 12.5,
                                                      strokeWidth: 2.6,
                                                      maxLines: 1,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      if (widget.onOpenCampaignMap != null) ...[
                                        const SizedBox(width: 6),
                                        SizedBox(
                                          width: 44,
                                          child: TactileButton(
                                            key: const Key(
                                              'title_campaign_map_btn',
                                            ),
                                            tone: TactileTone.royalGold,
                                            height: 44,
                                            radius: 14,
                                            lipHeight: 4.5,
                                            padding: EdgeInsets.zero,
                                            onPressed: widget.onOpenCampaignMap,
                                            child: const Center(
                                              child: GleamSpriteIcon(
                                                spriteKey: 'compass',
                                                fallbackGlyph:
                                                    GleamGlyph.compass,
                                                size: 21,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            if (!compactH) ...[
                              const SizedBox(height: 8),
                              // Clean Pre-Run Booster Medallions + Vault Tickets Badge
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  GestureDetector(
                                    onTap: () => widget.onOpenHub(0),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3.5,
                                      ),
                                      decoration: PrismTheme.materialCard(
                                        FrameMaterial.velvetRelic,
                                        radius: 10,
                                        borderOpacity: 0.60,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const GleamSpriteIcon(
                                            spriteKey: 'ticket',
                                            fallbackGlyph: GleamGlyph.sparkles,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Tickets ${meta.prizeDropTokens}',
                                            style: const TextStyle(
                                              fontSize: 9.8,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFFF3CEFF),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  for (final b in BoosterType.values)
                                    Builder(
                                      builder: (_) {
                                        final armed = vm.selectedPreRunBoosters
                                            .contains(b);
                                        final count = meta.boosterCount(b);
                                        return InkWell(
                                          key: Key('title_prerun_${b.name}'),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          onTap: count > 0 || armed
                                              ? () =>
                                                  vm.togglePreRunBooster(b)
                                              : null,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3.5,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              color: armed
                                                  ? const Color(0xFF00E676)
                                                      .withValues(alpha: 0.24)
                                                  : const Color(0xCC12162A),
                                              border: Border.all(
                                                color: armed
                                                    ? const Color(0xFF69F0AE)
                                                    : Colors.white24,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                GleamSpriteIcon(
                                                  spriteKey: switch (b) {
                                                    BoosterType.hammer =>
                                                      'hammer',
                                                    BoosterType.shuffle =>
                                                      'shuffle',
                                                    BoosterType.novaWand =>
                                                      'wand',
                                                  },
                                                  fallbackGlyph:
                                                      GleamGlyph.sparkles,
                                                  size: 13,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${b.shortLabel} ($count)${armed ? ' ✓' : ''}',
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: armed
                                                        ? const Color(
                                                            0xFF69F0AE,
                                                          )
                                                        : (count > 0
                                                            ? Colors.white
                                                            : Colors.white38),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Bottom Ornate Temple Shelf Navigation Dock (5 spacious destinations)
                    _buildBottomDock(meta),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopStatusBar(MetaState meta, GemSkinId skin) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Row(
        children: [
          // Player Level & Division Crown Plaque
          Expanded(
            child: InkWell(
              onTap: () => widget.onOpenHub(1),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: PrismTheme.materialCard(
                  FrameMaterial.sanctuaryGold,
                  radius: 18,
                  borderOpacity: 0.72,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GleamSpriteIcon(
                      spriteKey: 'crown',
                      fallbackGlyph: GleamGlyph.crown,
                      size: 19,
                      fallbackColor: PrismTheme.goldAccent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lv.${meta.level} • ${meta.leaguePoints} LP',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          TactileProgressBar(
                            value: meta.levelProgress,
                            height: 5,
                            colors: [
                              meta.division.accentColor,
                              PrismTheme.goldAccent,
                            ],
                            borderColor: meta.division.accentColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),

          // Streak Flame Pill
          JewelResourcePill(
            iconSpriteKey: 'flame',
            fallbackGlyph: GleamGlyph.flame,
            value: '${meta.currentStreak}d',
            accentColor: const Color(0xFFFFAB40),
            compact: true,
            onTap: () => widget.onOpenHub(0),
          ),
          const SizedBox(width: 5),

          // Crystal Shards Wallet
          JewelResourcePill(
            iconSpriteKey: 'shard',
            fallbackGlyph: GleamGlyph.sparkles,
            value: '${meta.shards}',
            countValue: meta.shards,
            accentColor: PrismTheme.cyanGlow,
            showPlus: true,
            compact: true,
            onTap: () => widget.onOpenHub(2),
          ),
          if (widget.onOpenHelp != null) ...[
            const SizedBox(width: 5),
            TactileIconMedallion(
              key: const Key('title_help_btn'),
              size: 36,
              tone: TactileTone.royalGold,
              tooltip: 'Help & Codex',
              onTap: widget.onOpenHelp!,
              child: const GleamSpriteIcon(
                spriteKey: 'help',
                fallbackGlyph: GleamGlyph.compass,
                size: 19,
                fallbackColor: Colors.white,
              ),
            ),
          ],
          const SizedBox(width: 5),

          // Settings / Menu Medallion
          TactileIconMedallion(
            key: const Key('title_settings_btn'),
            size: 36,
            tone: TactileTone.slate,
            tooltip: 'Menu & Settings',
            onTap: widget.onOpenMenu,
            child: const GleamSpriteIcon(
              spriteKey: 'gear',
              fallbackGlyph: GleamGlyph.menuSliders,
              size: 19,
              fallbackColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomDock(MetaState meta) {
    final claimable = meta.claimableCount;
    final spinReady = meta.canFreeSpin();

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: PrismTheme.materialCard(
            FrameMaterial.ruinsStone,
            radius: 22,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.72,
          ),
          child: Row(
            children: [
              _DockButton(
                spriteKey: 'quests',
                glyph: GleamGlyph.sparkles,
                label: 'Quests',
                accent: const Color(0xFFFFD54F),
                badgeCount: claimable,
                showDot: spinReady && claimable == 0,
                onTap: () => widget.onOpenHub(0),
              ),
              _DockButton(
                spriteKey: 'trophy',
                glyph: GleamGlyph.trophy,
                label: 'Leagues',
                accent: meta.division.accentColor,
                onTap: () => widget.onOpenHub(1),
              ),
              if (widget.onOpenAlbum != null)
                _DockButton(
                  spriteKey: 'album',
                  glyph: GleamGlyph.cards,
                  label: 'Album',
                  accent: const Color(0xFFFFCA28),
                  badgeCount: meta.pendingStickerPacks.length,
                  onTap: widget.onOpenAlbum!,
                ),
              _DockButton(
                spriteKey: 'shop',
                glyph: GleamGlyph.sparkles,
                label: 'Vault',
                accent: const Color(0xFF40E0FF),
                onTap: () => widget.onOpenHub(2),
              ),
              if (widget.onOpenSocial != null)
                _DockButton(
                  spriteKey: 'friends',
                  glyph: GleamGlyph.crown,
                  label: 'Friends',
                  accent: const Color(0xFF69F0AE),
                  onTap: widget.onOpenSocial!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModePortalCard extends StatelessWidget {
  const _ModePortalCard({
    required this.mode,
    required this.bestScore,
    required this.stars,
    required this.isSelected,
    required this.skin,
    required this.onTap,
  });

  final GameMode mode;
  final int bestScore;
  final int stars;
  final bool isSelected;
  final GemSkinId skin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (accent, tag) = switch (mode) {
      GameMode.classic => (const Color(0xFF40E0FF), 'UNTIMED PROGRESSIVE'),
      GameMode.blitz => (const Color(0xFFFFAB40), '60S HYPER SPEED'),
      GameMode.zen => (const Color(0xFF64FFDA), 'ENDLESS RELAX'),
      GameMode.excavation => (const Color(0xFFFFD54F), 'TREASURE DIG'),
      GameMode.iceDefense => (const Color(0xFF80D8FF), 'FROST SURVIVAL'),
      GameMode.cardMatch => (const Color(0xFFEA80FC), '5-CARD STRATEGY'),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: isSelected ? 0.24 : 0.11),
                  const Color(0xF0151F42),
                  const Color(0xFA090F22),
                ],
              ),
              border: Border.all(
                color: isSelected
                    ? PrismTheme.goldAccent.withValues(alpha: 0.90)
                    : accent.withValues(alpha: 0.34),
                width: isSelected ? 2.0 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
                if (isSelected)
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 18,
                  ),
              ],
            ),
            child: Row(
              children: [
                ModePortalMedallion(
                  mode: mode,
                  size: 62,
                  skin: skin,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: accent.withValues(alpha: 0.18),
                          border: Border.all(
                            color: PrismTheme.goldAccent.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      GleamStrokeText(
                        mode.title,
                        fontSize: 16,
                        strokeWidth: 2.8,
                        textAlign: TextAlign.left,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          height: 1.22,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          for (var s = 0; s < 3; s++)
                            Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: GleamVectorIcon(
                                s < stars
                                    ? GleamGlyph.starFilled
                                    : GleamGlyph.starEmpty,
                                size: 12.5,
                                color: s < stars
                                    ? PrismTheme.goldAccent
                                    : Colors.white24,
                              ),
                            ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                color: const Color(0x990A1022),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                'BEST: $bestScore',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: accent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroPlayButton extends StatelessWidget {
  const _HeroPlayButton({
    super.key,
    required this.label,
    required this.reducedMotion,
    required this.onTap,
    this.gradientBorderProgram,
    this.shaderTime = 0.0,
  });

  final String label;
  final bool reducedMotion;
  final VoidCallback onTap;
  final ui.FragmentProgram? gradientBorderProgram;
  final double shaderTime;

  @override
  Widget build(BuildContext context) {
    final core = TactileButton(
      onPressed: onTap,
      tone: TactileTone.emerald,
      height: 54,
      radius: 18,
      lipHeight: 6.0,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const GleamVectorIcon(
            GleamGlyph.playArrow,
            color: Colors.white,
            size: 19,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: GleamStrokeText(
                label,
                fontSize: 15.5,
                strokeWidth: 3.0,
                letterSpacing: 1.0,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );

    Widget out = GleamShaderShimmerOverlay(
      lowFx: reducedMotion,
      color: const Color(0xFFA7FFEB),
      speed: 0.72,
      width: 0.30,
      child: core,
    );
    if (!reducedMotion) {
      out = out.animate().shimmer(
            delay: 600.ms,
            duration: 1400.ms,
            color: Colors.white.withValues(alpha: 0.25),
          );
    }
    if (gradientBorderProgram != null && !reducedMotion) {
      return Stack(
        alignment: Alignment.center,
        children: [
          out,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _GradientBorderPainter(
                  program: gradientBorderProgram!,
                  timeSec: shaderTime,
                  radius: 18,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return out;
  }
}

class _DailyRunButton extends StatelessWidget {
  const _DailyRunButton({
    super.key,
    required this.bestScore,
    required this.onTap,
  });

  final int bestScore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactileButton(
      onPressed: onTap,
      tone: TactileTone.royalGold,
      height: 54,
      radius: 18,
      lipHeight: 6.0,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GleamVectorIcon(
                  GleamGlyph.sparkles,
                  size: 14,
                  color: Color(0xFF3E2200),
                ),
                SizedBox(width: 4),
                GleamStrokeText(
                  'DAILY RUN',
                  fontSize: 12,
                  strokeWidth: 2.5,
                  strokeColor: Color(0xFF3E2200),
                  maxLines: 1,
                ),
              ],
            ),
            Text(
              'Best $bestScore',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF4A2800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    this.spriteKey,
    required this.glyph,
    required this.label,
    required this.accent,
    required this.onTap,
    this.badgeCount = 0,
    this.showDot = false,
  });

  final String? spriteKey;
  final GleamGlyph glyph;
  final String label;
  final Color accent;
  final VoidCallback onTap;
  final int badgeCount;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  spriteKey != null
                      ? GleamSpriteIcon(
                          spriteKey: spriteKey!,
                          fallbackGlyph: glyph,
                          size: 22,
                          fallbackColor: accent,
                        )
                      : GleamVectorIcon(glyph, size: 21, color: accent),
                  if (badgeCount > 0 || showDot)
                    Positioned(
                      right: -6,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: const Color(0xFFFF3D00),
                          border: Border.all(
                            color: Colors.white,
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          badgeCount > 0 ? '$badgeCount' : '!',
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleCosmicBackdropPainter extends CustomPainter {
  _TitleCosmicBackdropPainter({
    required this.phase,
    required this.theme,
    required this.lowFx,
  });

  final double phase;
  final BoardThemeId theme;
  final bool lowFx;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF040712),
            Color(0xFF0E1B42),
            Color(0xFF192A5E),
            Color(0xFF060914),
          ],
        ).createShader(rect),
    );

    canvas.drawCircle(
      Offset(w * 0.5, h * 0.28),
      max(20.0, min(w, h) * 0.60),
      Paint()
        ..shader = RadialGradient(
          colors: [
            theme.filigreeColor.withValues(alpha: 0.24),
            const Color(0xFF7C4DFF).withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(w * 0.5, h * 0.28),
            radius: max(20.0, min(w, h) * 0.60),
          ),
        ),
    );

    // Floating translucent crystal gems in background depth
    final gemCount = lowFx ? 5 : 9;
    for (var i = 0; i < gemCount; i++) {
      final color = GemColor.values[i % GemColor.values.length];
      final fx = ((i * 37 + 13) % 90 + 5) / 100.0;
      final fy = (((i * 53 + 17) % 100) / 100.0 - phase / (4 * pi)) % 1.0;
      final pos = Offset(
        w * fx + sin(phase + i) * 8.0,
        h * ((fy + 1.0) % 1.0),
      );
      GemRenderer.drawTile(
        canvas,
        tile: Tile(id: i, kind: CellKind.gem, color: color),
        center: pos,
        cellSize: 24.0 + (i % 3) * 8.0,
        timeSec: phase,
        opacity: 0.20,
        lowFx: true,
      );
    }

    // Crisp starfield
    final starPaint = Paint();
    final starCount = lowFx ? 20 : 38;
    for (var i = 0; i < starCount; i++) {
      final sx = ((i * 73 + 11) % 100) / 100.0 * w;
      final sy = ((i * 41 + 29) % 100) / 100.0 * h;
      final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * sin(phase * 2 + i));
      starPaint.color = Colors.white.withValues(alpha: twinkle);
      canvas.drawCircle(Offset(sx, sy), 0.9 + (i % 3) * 0.55, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TitleCosmicBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.theme != theme ||
      oldDelegate.lowFx != lowFx;
}

class _GradientBorderPainter extends CustomPainter {
  const _GradientBorderPainter({
    required this.program,
    required this.timeSec,
    required this.radius,
  });

  final ui.FragmentProgram program;
  final double timeSec;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const c0 = Color(0xFFFFF59D);
    const c1 = Color(0xFFFF8F00);
    const c2 = Color(0xFFEA80FC);
    const c3 = Color(0xFF40E0FF);
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, timeSec)
      ..setFloat(3, c0.r)
      ..setFloat(4, c0.g)
      ..setFloat(5, c0.b)
      ..setFloat(6, 0.95)
      ..setFloat(7, c1.r)
      ..setFloat(8, c1.g)
      ..setFloat(9, c1.b)
      ..setFloat(10, 0.95)
      ..setFloat(11, c2.r)
      ..setFloat(12, c2.g)
      ..setFloat(13, c2.b)
      ..setFloat(14, 0.95)
      ..setFloat(15, c3.r)
      ..setFloat(16, c3.g)
      ..setFloat(17, c3.b)
      ..setFloat(18, 0.95)
      ..setFloat(19, 4.0)
      ..setFloat(20, 2.4)
      ..setFloat(21, radius)
      ..setFloat(22, 3.0)
      ..setFloat(23, 0.65)
      ..setFloat(24, 1.0);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _GradientBorderPainter oldDelegate) =>
      oldDelegate.program != program ||
      oldDelegate.timeSec != timeSec ||
      oldDelegate.radius != radius;
}

