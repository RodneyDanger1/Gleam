import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../domain/engine/campaign_blueprint.dart';
import '../../../domain/models/meta_progression.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../../core/visual_assets.dart';
import '../game/view_models/game_view_model.dart';

/// Interactive constellation World Map allowing players to browse Campaign
/// chapters, inspect per-stage blueprints & `1–3★` ratings, claim star chests
/// (`15★`, `30★`, `45★`), and launch or replay any unlocked Ruin stage.
class CampaignMapModal extends StatefulWidget {
  const CampaignMapModal({
    super.key,
    required this.vm,
    required this.onClose,
    required this.onPlayStage,
  });

  final GameViewModel vm;
  final VoidCallback onClose;
  final void Function(int level) onPlayStage;

  @override
  State<CampaignMapModal> createState() => _CampaignMapModalState();
}

class _CampaignMapModalState extends State<CampaignMapModal> {
  late int _chapter;
  late int _selectedLevel;
  String? _chestBanner;

  GameViewModel get vm => widget.vm;

  @override
  void initState() {
    super.initState();
    final cur = vm.metaState.campaignLevel;
    _chapter = CampaignStageBlueprint.chapterForLevel(cur);
    _selectedLevel = cur;
  }

  void _claimChest(int threshold) {
    final claimed = vm.claimCampaignStarChest(threshold);
    if (!claimed) return;
    setState(() {
      _chestBanner = '$threshold★ Mastery Chest opened! +25✦ & +4 Dice!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: Material(
        key: const Key('campaign_map_modal'),
        color: Colors.black.withValues(alpha: 0.78),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: ListenableBuilder(
                listenable: vm,
                builder: (context, _) {
                  final meta = vm.metaState;
                  final totalStars = meta.totalCampaignStars;
                  final startLvl = _chapter * 10 + 1;
                  final levels = List<int>.generate(10, (i) => startLvl + i);
                  final bp = CampaignStageBlueprint.forLevel(_selectedLevel);
                  final unlocked = _selectedLevel <= meta.campaignLevel;
                  final earnedStars = meta.starsForStage(_selectedLevel);

                  return CarvedModalFrame(
                    title: 'CAMPAIGN WORLD MAP',
                    subtitle:
                        '${CampaignStageBlueprint.chapterTitles[_chapter]} • Frontier Stage ${meta.campaignLevel}',
                    accentColor: const Color(0xFFFFCA28),
                    material: FrameMaterial.ruinsStone,
                    closeButtonKey: const Key('campaign_map_close_btn'),
                    leading: const GleamSpriteIcon(
                      spriteKey: 'compass',
                      fallbackGlyph: GleamGlyph.compass,
                      size: 22,
                      fallbackColor: PrismTheme.goldAccent,
                    ),
                    trailingPill: JewelResourcePill(
                      iconSpriteKey: 'star',
                      fallbackGlyph: GleamGlyph.starFilled,
                      value: '$totalStars★',
                      countValue: totalStars,
                      valueSuffix: '★',
                      accentColor: PrismTheme.goldAccent,
                      compact: true,
                    ),
                    maxWidth: screenH < 480 ? 740 : 500,
                    maxHeight: screenH - 20 < 690 ? screenH - 20 : 690,
                    lowFx: vm.isLowFxActive,
                    onClose: widget.onClose,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Builder(
                        builder: (context) {
                          final compactH = screenH < 480;

                          final chapterRow = SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (var ch = 0;
                                    ch <
                                        CampaignStageBlueprint
                                            .chapterTitles.length;
                                    ch++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: GestureDetector(
                                      key: Key('campaign_chapter_$ch'),
                                      onTap: () => setState(() {
                                        _chapter = ch;
                                        final chStart = ch * 10 + 1;
                                        _selectedLevel =
                                            meta.campaignLevel >= chStart &&
                                                    meta.campaignLevel <
                                                        chStart + 10
                                                ? meta.campaignLevel
                                                : chStart;
                                      }),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        decoration: PrismTheme.materialCard(
                                          _chapter == ch
                                              ? FrameMaterial.sanctuaryGold
                                              : FrameMaterial.ruinsStone,
                                          radius: 12,
                                          borderColor: _chapter == ch
                                              ? PrismTheme.goldAccent
                                              : Colors.white24,
                                          borderOpacity:
                                              _chapter == ch ? 0.92 : 0.35,
                                        ),
                                        child: Text(
                                          'Ch.${ch + 1} ${CampaignStageBlueprint.chapterTitles[ch].split(' ').first}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            color: _chapter == ch
                                                ? PrismTheme.goldAccent
                                                : Colors.white70,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );

                          final starChestCard = Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: PrismTheme.materialCard(
                              FrameMaterial.ruinsStone,
                              radius: 14,
                              borderColor: PrismTheme.goldAccent,
                              borderOpacity: 0.45,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    const GleamSpriteIcon(
                                      spriteKey: 'star',
                                      fallbackGlyph: GleamGlyph.starFilled,
                                      size: 16,
                                      fallbackColor: PrismTheme.goldAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      flex: 5,
                                      child: Text(
                                        'Star Chests ($totalStars / 45★)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          color: PrismTheme.goldAccent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      flex: 6,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              for (final req in const [
                                                15,
                                                30,
                                                45,
                                              ])
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    left: 5,
                                                  ),
                                                  child: _StarChestChip(
                                                    stars: req,
                                                    unlocked:
                                                        totalStars >= req,
                                                    claimed: meta
                                                        .claimedCampaignStarChests
                                                        .contains(req),
                                                    onTap: () =>
                                                        _claimChest(req),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                TactileProgressBar(
                                  value: (totalStars / 45.0).clamp(0.0, 1.0),
                                  height: 9,
                                  green: true,
                                  colors: const [
                                    Color(0xFF00E676),
                                    Color(0xFFFFD54F),
                                  ],
                                  milestones: const [
                                    15 / 45,
                                    30 / 45,
                                  ],
                                ),
                                if (_chestBanner != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    _chestBanner!,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFB9F6CA),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );

                          final windingMapViewport = _WindingExpeditionMap(
                            chapter: _chapter,
                            levels: levels,
                            frontierLevel: meta.campaignLevel,
                            selectedLevel: _selectedLevel,
                            starsForStage: meta.starsForStage,
                            pawnSpriteKey: vm.activePawn.spriteKey,
                            onSelectLevel: (lvl) =>
                                setState(() => _selectedLevel = lvl),
                          );

                          final launchBar = Container(
                            padding: const EdgeInsets.all(10),
                            decoration: PrismTheme.materialCard(
                              bp.isBoss
                                  ? FrameMaterial.velvetRelic
                                  : FrameMaterial.sanctuaryGold,
                              radius: 16,
                              borderColor: bp.isBoss
                                  ? const Color(0xFFFF7043)
                                  : PrismTheme.goldAccent,
                              borderOpacity: 0.78,
                            ),
                            child: Row(
                              children: [
                                if (bp.isBoss) ...[
                                  const GleamSpriteIcon(
                                    spriteKey: 'guardian_idol',
                                    fallbackGlyph: GleamGlyph.crown,
                                    size: 32,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'STAGE ${bp.level}: ${bp.title.toUpperCase()}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w900,
                                          color: PrismTheme.goldAccent,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        bp.isBoss
                                            ? '${bp.bossName} (${bp.bossMaxHp} HP) • ${bp.maxMoves} Moves • ${bp.colorCount} Gems'
                                            : 'Goal: ${bp.goalScore} pts • ${bp.maxMoves} Moves • ${bp.colorCount} Gems • $earnedStars/3★',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 126,
                                  child: TactileButton(
                                    key: const Key('campaign_map_launch_btn'),
                                    onPressed: unlocked
                                        ? () => widget.onPlayStage(bp.level)
                                        : null,
                                    enabled: unlocked,
                                    tone: bp.isBoss
                                        ? TactileTone.crimson
                                        : TactileTone.emerald,
                                    height: 40,
                                    radius: 13,
                                    lipHeight: 4,
                                    child: GleamStrokeText(
                                      !unlocked
                                          ? 'LOCKED'
                                          : (earnedStars > 0
                                              ? 'REPLAY'
                                              : 'PLAY STAGE'),
                                      fontSize: 12,
                                      strokeWidth: 2.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (compactH) {
                            return Column(
                              children: [
                                chapterRow,
                                const SizedBox(height: 6),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: SingleChildScrollView(
                                          child: Column(
                                            children: [
                                              starChestCard,
                                              const SizedBox(height: 8),
                                              launchBar,
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 6,
                                        child: windingMapViewport,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }

                          return Column(
                            children: [
                              chapterRow,
                              const SizedBox(height: 8),
                              starChestCard,
                              const SizedBox(height: 8),
                              Expanded(child: windingMapViewport),
                              const SizedBox(height: 8),
                              launchBar,
                            ],
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WindingExpeditionMap extends StatelessWidget {
  const _WindingExpeditionMap({
    required this.chapter,
    required this.levels,
    required this.frontierLevel,
    required this.selectedLevel,
    required this.starsForStage,
    required this.pawnSpriteKey,
    required this.onSelectLevel,
  });

  final int chapter;
  final List<int> levels;
  final int frontierLevel;
  final int selectedLevel;
  final int Function(int level) starsForStage;
  final String pawnSpriteKey;
  final ValueChanged<int> onSelectLevel;

  static const List<double> _xStops = [
    0.24,
    0.54,
    0.77,
    0.52,
    0.23,
    0.50,
    0.78,
    0.53,
    0.25,
    0.50,
  ];

  String get _biomeBackdropKey => switch (chapter % 4) {
        0 => 'twilight',
        1 => 'solar_sands',
        2 => 'jade_temple',
        _ => 'twilight',
      };

  @override
  Widget build(BuildContext context) {
    const rowStep = 74.0;
    final mapHeight = levels.length * rowStep + 40.0;

    return Container(
      decoration: PrismTheme.materialCard(
        FrameMaterial.ruinsStone,
        radius: 18,
        borderColor: const Color(0xFFD7B377),
        borderOpacity: 0.55,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Painted chapter biome backdrop canvas
          ValueListenableBuilder<int>(
            valueListenable: VisualAssets.instance.readyNotifier,
            builder: (_, _, _) {
              final bg =
                  VisualAssets.instance.backdropSprite(_biomeBackdropKey) ??
                      VisualAssets.instance.twilightBackdrop;
              if (bg == null) return const SizedBox.shrink();
              return Opacity(
                opacity: 0.42,
                child: RawImage(
                  image: bg,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.low,
                ),
              );
            },
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x880B0F1E),
                  Color(0x4416120D),
                  Color(0xAA0B0F1E),
                ],
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final mapW = max(200.0, constraints.maxWidth);
              final centers = <Offset>[
                for (var i = 0; i < levels.length; i++)
                  Offset(
                    mapW * _xStops[i % _xStops.length],
                    38.0 + i * rowStep,
                  ),
              ];

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SizedBox(
                  width: mapW,
                  height: mapHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _WindingTrailPainter(
                            centers: centers,
                            levels: levels,
                            frontierLevel: frontierLevel,
                          ),
                        ),
                      ),
                      for (var i = 0; i < levels.length; i++)
                        Builder(
                          builder: (_) {
                            final lvl = levels[i];
                            final pt = centers[i];
                            final bp = CampaignStageBlueprint.forLevel(lvl);
                            final isUnlocked = lvl <= frontierLevel;
                            final isFrontier = lvl == frontierLevel;
                            final isSelected = lvl == selectedLevel;
                            final stars = starsForStage(lvl);
                            final cardW = min(158.0, mapW * 0.56);
                            final left =
                                (pt.dx - cardW / 2).clamp(6.0, mapW - cardW - 6.0);

                            return Positioned(
                              left: left,
                              top: pt.dy - 27,
                              width: cardW,
                              child: GestureDetector(
                                key: Key('campaign_node_$lvl'),
                                onTap: () => onSelectLevel(lvl),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          bp.isBoss ? 18 : 22,
                                        ),
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: bp.isBoss && isUnlocked
                                              ? const [
                                                  Color(0xF2541C18),
                                                  Color(0xF5210B14),
                                                ]
                                              : (isFrontier
                                                  ? const [
                                                      Color(0xF21C4E3B),
                                                      Color(0xF50C241D),
                                                    ]
                                                  : (isUnlocked
                                                      ? const [
                                                          Color(0xEE27221B),
                                                          Color(0xF514110E),
                                                        ]
                                                      : const [
                                                          Color(0xCC141824),
                                                          Color(0xDD0A0D16),
                                                        ])),
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? PrismTheme.goldAccent
                                              : (bp.isBoss && isUnlocked
                                                  ? const Color(0xFFFF7043)
                                                  : (isFrontier
                                                      ? PrismTheme.emeraldMint
                                                      : (isUnlocked
                                                          ? const Color(
                                                              0x99D7B377,
                                                            )
                                                          : Colors.white12))),
                                          width: isSelected || isFrontier
                                              ? 2.2
                                              : 1.3,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.58,
                                            ),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                          if (isSelected || isFrontier)
                                            BoxShadow(
                                              color: (isSelected
                                                      ? PrismTheme.goldAccent
                                                      : PrismTheme.emeraldMint)
                                                  .withValues(alpha: 0.34),
                                              blurRadius: 14,
                                            ),
                                        ],
                                      ),
                                      child: Row(
                                        children: [
                                          _NodeRuneBadge(
                                            level: lvl,
                                            isBoss: bp.isBoss,
                                            isUnlocked: isUnlocked,
                                            isFrontier: isFrontier,
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  bp.isBoss
                                                      ? 'BOSS $lvl'
                                                      : 'Stage $lvl',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: bp.isBoss &&
                                                            isUnlocked
                                                        ? const Color(
                                                            0xFFFFAB91,
                                                          )
                                                        : (isUnlocked
                                                            ? Colors.white
                                                            : Colors.white38),
                                                  ),
                                                ),
                                                Text(
                                                  bp.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 9.2,
                                                    color: isUnlocked
                                                        ? const Color(
                                                            0xFFE6D5B8,
                                                          )
                                                        : Colors.white24,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    for (var s = 0; s < 3; s++)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(right: 2),
                                                        child: GleamVectorIcon(
                                                          s < stars
                                                              ? GleamGlyph
                                                                  .starFilled
                                                              : GleamGlyph
                                                                  .starEmpty,
                                                          size: 11,
                                                          color: s < stars
                                                              ? PrismTheme
                                                                  .goldAccent
                                                              : Colors.white24,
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
                                    if (isFrontier)
                                      Positioned(
                                        right: -6,
                                        top: -12,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: const Color(0xEE10182C),
                                            border: Border.all(
                                              color: PrismTheme.goldAccent,
                                              width: 1.4,
                                            ),
                                          ),
                                          child: GleamSpriteIcon(
                                            spriteKey: pawnSpriteKey,
                                            fallbackGlyph: GleamGlyph.crown,
                                            size: 22,
                                          ),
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
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WindingTrailPainter extends CustomPainter {
  const _WindingTrailPainter({
    required this.centers,
    required this.levels,
    required this.frontierLevel,
  });

  final List<Offset> centers;
  final List<int> levels;
  final int frontierLevel;

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    for (var i = 0; i < centers.length - 1; i++) {
      final a = centers[i];
      final b = centers[i + 1];
      final midY = (a.dy + b.dy) * 0.5;
      final seg = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);

      final reached = levels[i + 1] <= frontierLevel;
      if (reached) {
        canvas.drawPath(
          seg,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9.0
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFFFD54F).withValues(alpha: 0.28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = reached ? 4.2 : 2.6
          ..strokeCap = StrokeCap.round
          ..color = reached
              ? const Color(0xFFFFE082)
              : Colors.white.withValues(alpha: 0.18),
      );

      // Stepping-stone waypoints along each S-curve segment
      for (final t in const [0.33, 0.66]) {
        final inv = 1.0 - t;
        final wx = inv * inv * inv * a.dx +
            3 * inv * inv * t * a.dx +
            3 * inv * t * t * b.dx +
            t * t * t * b.dx;
        final wy = inv * inv * inv * a.dy +
            3 * inv * inv * t * midY +
            3 * inv * t * t * midY +
            t * t * t * b.dy;
        canvas.drawCircle(
          Offset(wx, wy),
          reached ? 3.2 : 2.2,
          Paint()
            ..color = reached
                ? const Color(0xFF69F0AE)
                : Colors.white.withValues(alpha: 0.22),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WindingTrailPainter oldDelegate) =>
      oldDelegate.frontierLevel != frontierLevel ||
      oldDelegate.levels.first != levels.first;
}

class _NodeRuneBadge extends StatelessWidget {
  const _NodeRuneBadge({
    required this.level,
    required this.isBoss,
    required this.isUnlocked,
    required this.isFrontier,
  });

  final int level;
  final bool isBoss;
  final bool isUnlocked;
  final bool isFrontier;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: !isUnlocked
              ? const [Color(0xFF1E2438), Color(0xFF0C1020)]
              : (isBoss
                  ? const [Color(0xFFFF7043), Color(0xFFB71C1C)]
                  : (isFrontier
                      ? const [Color(0xFF39E877), Color(0xFF087F3B)]
                      : const [Color(0xFFFFD54F), Color(0xFF9C6F28)])),
        ),
        border: Border.all(
          color: isUnlocked ? const Color(0xFFFFF3B0) : Colors.white12,
          width: 1.6,
        ),
      ),
      child: Center(
        child: ValueListenableBuilder<int>(
          valueListenable: VisualAssets.instance.readyNotifier,
          builder: (_, _, _) {
            if (!isUnlocked) {
              return const GleamVectorIcon(
                GleamGlyph.lock,
                size: 16,
                color: Colors.white38,
              );
            }
            if (isBoss) {
              final bossImg = VisualAssets.instance.guardianIdolSprite ??
                  VisualAssets.instance.medalSprite(min(9, max(1, level ~/ 5)));
              if (bossImg != null) {
                return RawImage(image: bossImg, width: 28, height: 28);
              }
            }
            return GleamStrokeText(
              '$level',
              fontSize: 13,
              strokeWidth: 2.4,
            );
          },
        ),
      ),
    );
  }
}

class _StarChestChip extends StatelessWidget {
  const _StarChestChip({
    required this.stars,
    required this.unlocked,
    required this.claimed,
    required this.onTap,
  });

  final int stars;
  final bool unlocked;
  final bool claimed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canClaim = unlocked && !claimed;
    return GestureDetector(
      key: Key('campaign_chest_$stars'),
      onTap: canClaim ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: claimed
              ? const Color(0xFF153824)
              : (canClaim
                  ? const Color(0xFF4D3500)
                  : const Color(0xFF0A1024)),
          border: Border.all(
            color: claimed
                ? PrismTheme.emeraldMint
                : (canClaim ? PrismTheme.goldAccent : Colors.white24),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GleamSpriteIcon(
              spriteKey: 'chest',
              fallbackGlyph: GleamGlyph.gift,
              isBoardProp: true,
              size: 13,
            ),
            const SizedBox(width: 3),
            Text(
              claimed ? '$stars★ ✓' : '$stars★',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: claimed
                    ? PrismTheme.emeraldMint
                    : (canClaim ? PrismTheme.goldAccent : Colors.white54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
