import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../data/services/haptic_service.dart';
import '../../../domain/engine/expedition_controller.dart';
import '../../../domain/models/expedition_board.dart';
import '../../../domain/models/game_events.dart';
import '../../../domain/models/meta_progression.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../../core/visual_assets.dart';
import '../game/view_models/game_view_model.dart';
import 'minigame_modals.dart';

class ExpeditionBoardScreen extends StatefulWidget {
  const ExpeditionBoardScreen({
    super.key,
    required this.vm,
    required this.onClose,
    required this.onPlayMatch3ForDice,
    required this.onOpenStickerAlbum,
    required this.onOpenSocialRaids,
    this.onOpenHelp,
  });

  final GameViewModel vm;
  final VoidCallback onClose;
  final VoidCallback onPlayMatch3ForDice;
  final VoidCallback onOpenStickerAlbum;
  final VoidCallback onOpenSocialRaids;
  final VoidCallback? onOpenHelp;

  @override
  State<ExpeditionBoardScreen> createState() => _ExpeditionBoardScreenState();
}

class _ExpeditionBoardScreenState extends State<ExpeditionBoardScreen>
    with TickerProviderStateMixin {
  RollOutcome? _lastRoll;
  String? _statusMessage;
  late final AnimationController _diceAnimCtrl;
  late final AnimationController _stepCtrl;
  bool _isSteppingPawn = false;
  int? _visualBoardPos;
  int? _inspectedSpaceIdx;
  int _lastHopSoundPos = -1;
  int _rollFromPos = 0;
  int _rollSteps = 0;
  final GlobalKey _coinPillKey = GlobalKey();
  final GlobalKey _shardPillKey = GlobalKey();
  final GlobalKey _rollOriginKey = GlobalKey();

  GameViewModel get vm => widget.vm;

  void _burstBoardReward({
    GlobalKey? fromKey,
    GlobalKey? toKey,
    String spriteKey = 'coin',
    Color color = PrismTheme.goldAccent,
    int count = 5,
  }) {
    final overlay = FlyingRewardOverlay.maybeOf(context);
    if (overlay == null) return;
    overlay.launchBetweenKeys(
      fromKey: fromKey ?? _rollOriginKey,
      toKey: toKey ?? _coinPillKey,
      spriteKey: spriteKey,
      color: color,
      count: count,
    );
  }

  @override
  void initState() {
    super.initState();
    _diceAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _stepCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..addListener(_onStepTick);
  }

  void _onStepTick() {
    if (!_isSteppingPawn || _rollSteps <= 0) return;
    final stepped =
        (_rollFromPos + (_stepCtrl.value * _rollSteps).floor()) % 28;
    if (stepped != _visualBoardPos) {
      _visualBoardPos = stepped;
      if (stepped != _lastHopSoundPos && stepped != _rollFromPos) {
        _lastHopSoundPos = stepped;
        vm.audioService.playSound(SoundEffectType.pawnHop);
        vm.hapticService.play(GleamHapticPattern.pawnHop);
      }
      if (mounted) setState(() {});
    }
  }

  void _skipSteppingAnimation() {
    if (!_isSteppingPawn) return;
    if (_diceAnimCtrl.isAnimating) {
      _diceAnimCtrl.value = 1.0;
    }
    if (_stepCtrl.isAnimating) {
      _stepCtrl.value = 1.0;
    }
  }

  @override
  void dispose() {
    _diceAnimCtrl.dispose();
    _stepCtrl.dispose();
    super.dispose();
  }

  static String _describeSpace(RuinBoardSpace s) {
    final multText = s.baseReward > 0 ? ' (×Dice Multiplier)' : '';
    return switch (s.type) {
      RuinSpaceType.sanctuaryStart =>
        'Sanctum Corner: +${s.baseReward} Coins & +2 Dice on land or pass.',
      RuinSpaceType.coinCache =>
        'Grants +${s.baseReward} Ruin Coins$multText.',
      RuinSpaceType.diceShrine =>
        'Grants +${s.baseReward} Expedition Dice for board rolls.',
      RuinSpaceType.shieldBastion =>
        'Restores +${s.baseReward} Guardian Shield (or Bonus Coins if full).',
      RuinSpaceType.vaultHeist =>
        'Triggers Vault Heist! Match 3 matching relics for a jackpot.',
      RuinSpaceType.cursedChest =>
        'Opens Cursed Crypt! Push deeper for Dice & Packs, or Bank safe.',
      RuinSpaceType.raidGate =>
        'Opens Friends Raid Target! Smash Rival Landmarks for Coins.',
      RuinSpaceType.stickerPackTile =>
        'Drops a Holo Sticker Pack$multText.',
      RuinSpaceType.landmarkCorner =>
        'Corner Vault: +${s.baseReward} Coins$multText & Relic Bonus.',
    };
  }

  static (int row, int col) _perimeterGridPos(int spaceIdx) {
    final i = spaceIdx % 28;
    if (i <= 7) return (0, i); // Top row left->right (0..7)
    if (i <= 14) return (i - 7, 7); // Right col top->bottom (8..14)
    if (i <= 21) return (7, 7 - (i - 14)); // Bottom row right->left (15..21)
    return (7 - (i - 21), 0); // Left col bottom->top (22..27)
  }

  Future<void> _rollDice() async {
    if (_isSteppingPawn) {
      _skipSteppingAnimation();
      return;
    }
    final outcome = vm.rollExpeditionDice();
    if (outcome == null) {
      setState(() {
        _statusMessage = 'Out of Dice! Play Match-3 to earn more rolls.';
      });
      return;
    }
    _rollFromPos = outcome.fromSpace;
    _rollSteps = outcome.steps;
    _lastHopSoundPos = outcome.fromSpace;
    vm.audioService.playSound(SoundEffectType.diceRattle);
    setState(() {
      _isSteppingPawn = true;
      _visualBoardPos = outcome.fromSpace;
      _inspectedSpaceIdx = null;
      _lastRoll = outcome;
      _statusMessage = outcome.detail;
    });

    try {
      await _diceAnimCtrl.forward(from: 0.0).orCancel;
      if (!mounted) return;
      _stepCtrl.duration = Duration(
        milliseconds: min(520, max(160, outcome.steps * 55)),
      );
      await _stepCtrl.forward(from: 0.0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() {
      _isSteppingPawn = false;
      _visualBoardPos = null;
    });

    if (outcome.coinsDelta > 0) {
      _burstBoardReward(
        spriteKey: 'coin',
        color: PrismTheme.goldAccent,
        count: outcome.isDoubles ? 7 : 4,
      );
    }

    if (outcome.opensVaultHeist) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => VaultHeistModal(
          multiplier: outcome.multiplier,
          onUrnTap: () {
            vm.audioService.playSound(SoundEffectType.matchChime);
            vm.hapticService.play(GleamHapticPattern.matchPop);
          },
          onJackpot: () {
            vm.audioService.playSound(SoundEffectType.stageClear);
            vm.hapticService.play(GleamHapticPattern.stageClear);
          },
          onComplete: (session) {
            vm.completeVaultHeist(session);
            if (mounted) {
              _burstBoardReward(
                spriteKey: 'coin',
                color: PrismTheme.goldAccent,
                count: 6,
              );
              _burstBoardReward(
                toKey: _shardPillKey,
                spriteKey: 'shard',
                color: const Color(0xFFEA80FC),
                count: 4,
              );
              setState(() {
                _statusMessage =
                    'Vault Heist! Won +${session.totalCoinsAwarded} Coins & +${session.totalShardsAwarded}✦!';
              });
            }
          },
        ),
      );
    } else if (outcome.opensCursedChest) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CursedChestModal(
          multiplier: outcome.multiplier,
          onChestOpen: () {
            vm.audioService.playSound(SoundEffectType.matchChime);
            vm.hapticService.play(GleamHapticPattern.matchPop);
          },
          onCurse: () {
            vm.audioService.playSound(SoundEffectType.iceCrack);
            vm.hapticService.play(GleamHapticPattern.invalidBuzz);
          },
          onCashOut: () {
            vm.audioService.playSound(SoundEffectType.stageClear);
            vm.hapticService.play(GleamHapticPattern.stageClear);
          },
          onComplete: (session) {
            vm.completeCursedChest(session);
            if (mounted) {
              if (session.bankedCoins > 0) {
                _burstBoardReward(
                  spriteKey: 'coin',
                  color: PrismTheme.goldAccent,
                  count: 5,
                );
              }
              setState(() {
                _statusMessage = session.curseHit
                    ? 'Cursed! Salvaged +${session.bankedCoins} Coins.'
                    : 'Crypt Loot! +${session.bankedCoins} Coins & +${session.bankedDice} Dice!';
              });
            }
          },
        ),
      );
    } else if (outcome.opensRaidTarget) {
      widget.onOpenSocialRaids();
    }
  }

  void _upgradeLandmark(int index) {
    final res = vm.upgradeExpeditionLandmark(index);
    if (res.success && res.shardsEarned > 0) {
      _burstBoardReward(
        toKey: _shardPillKey,
        spriteKey: 'shard',
        color: res.completedWholeBiome
            ? PrismTheme.goldAccent
            : const Color(0xFFEA80FC),
        count: res.completedWholeBiome ? 8 : 5,
      );
    }
    setState(() {
      if (!res.success) {
        _statusMessage = 'Need more Ruin Coins to upgrade this landmark!';
      } else if (res.completedWholeBiome) {
        _statusMessage =
            'BIOME MASTERED! Advanced to ${vm.metaState.expedition.currentBiome.title} (+15 Dice, +60✦)!';
      } else if (res.wasRepair) {
        _statusMessage = 'Landmark repaired (+${res.shardsEarned}✦)!';
      } else {
        _statusMessage =
            'Upgraded to Tier ${res.newTier}/5 (+${res.shardsEarned}✦)!';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([vm, vm.overlayNotifier]),
      builder: (context, _) {
        final meta = vm.metaState;
        final exp = meta.expedition;
        final biome = exp.currentBiome;
        final size = MediaQuery.of(context).size;
        final compactH = size.height < 480;

        return Material(
          color: const Color(0xF5060B18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: 0.40,
                child: Image.asset(
                  'assets/backdrops/ruins_board_island.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.2),
                    radius: 1.2,
                    colors: [
                      biome.accent.withValues(alpha: 0.16),
                      const Color(0xDE060B18),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactH ? 10 : 12,
                    vertical: compactH ? 6 : 10,
                  ),
                  child: Column(
                    children: [
                      _TopResourceStrip(
                        vm: vm,
                        coinPillKey: _coinPillKey,
                        shardPillKey: _shardPillKey,
                        onClose: widget.onClose,
                        onOpenAlbum: widget.onOpenStickerAlbum,
                        onOpenSocial: widget.onOpenSocialRaids,
                        onOpenHelp: widget.onOpenHelp,
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: compactH
                            ? Row(
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Center(
                                      child: AspectRatio(
                                        aspectRatio: 1,
                                        child: _buildBoardGrid(exp, biome),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 6,
                                    child: SingleChildScrollView(
                                      child: Column(
                                        children: [
                                          _buildStatusBanner(biome),
                                          const SizedBox(height: 6),
                                          _buildLandmarkStrip(exp, biome),
                                          const SizedBox(height: 8),
                                          _buildRollDeck(exp),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                children: [
                                  Expanded(
                                    child: Center(
                                      child: AspectRatio(
                                        aspectRatio: 1,
                                        child: _buildBoardGrid(exp, biome),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _buildStatusBanner(biome),
                                  const SizedBox(height: 6),
                                  _buildLandmarkStrip(exp, biome),
                                  const SizedBox(height: 8),
                                  _buildRollDeck(exp),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBoardGrid(ExpeditionState exp, RuinBiome biome) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardPx = constraints.biggest.shortestSide;
        final cellPx = boardPx / 8.0;
        final activeSpacePos = _visualBoardPos ?? exp.boardPosition;
        final (tokenRow, tokenCol) = _perimeterGridPos(activeSpacePos);

        return Container(
          width: boardPx,
          height: boardPx,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xF51A2548),
                Color(0xFA0C1228),
                Color(0xFF060A18),
              ],
            ),
            border: Border.all(
              color: PrismTheme.goldAccent.withValues(alpha: 0.85),
              width: 2.0,
            ),
            boxShadow: [
              const BoxShadow(
                color: Color(0xFF050814),
                offset: Offset(0, 6),
              ),
              BoxShadow(
                color: biome.accent.withValues(alpha: 0.25),
                blurRadius: 22,
              ),
            ],
          ),
          child: Stack(
            children: [
              // Central 2.5D Biome Courtyard Dais (interior 6x6 region)
              Positioned(
                left: cellPx * 1.08,
                top: cellPx * 1.08,
                right: cellPx * 1.08,
                bottom: cellPx * 1.08,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: RadialGradient(
                      colors: [
                        biome.accent.withValues(alpha: 0.28),
                        const Color(0xDD101936),
                        const Color(0xF0080D1C),
                      ],
                    ),
                    border: Border.all(
                      color: PrismTheme.goldAccent.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        flex: 4,
                        child: Image.asset(
                          biome.spritePath,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => GleamVectorIcon(
                            GleamGlyph.compass,
                            size: cellPx * 1.8,
                            color: biome.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          '${biome.title.toUpperCase()} • LV ${exp.boardLevel}',
                          fontSize: 11.5,
                          strokeWidth: 2.4,
                          fillColor: const Color(0xFFFFF59D),
                        ),
                      ),
                      const SizedBox(height: 3),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: cellPx * 3.8),
                        child: TactileProgressBar(
                          value: (exp.builtStepsTotal / 25.0).clamp(0.0, 1.0),
                          height: 8,
                          green: true,
                          milestones: const [0.2, 0.4, 0.6, 0.8],
                          colors: [biome.accent, PrismTheme.goldAccent],
                          borderColor: PrismTheme.goldAccent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Landmarks: ${exp.builtStepsTotal}/25',
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: Colors.white70,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (_lastRoll != null) ...[
                        const SizedBox(height: 3),
                        AnimatedBuilder(
                          animation: _diceAnimCtrl,
                          builder: (_, _) {
                            final wobble = _diceAnimCtrl.isAnimating
                                ? sin(_diceAnimCtrl.value * pi * 4) * 0.25
                                : 0.0;
                            final scale = _diceAnimCtrl.isAnimating
                                ? 1.0 + 0.16 * sin(_diceAnimCtrl.value * pi)
                                : 1.0;
                            return Transform.scale(
                              scale: scale,
                              child: Transform.rotate(
                                angle: wobble,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _KenneyDieFace(
                                      value: _lastRoll!.dieA,
                                      size: (cellPx * 0.56).clamp(16.0, 26.0),
                                    ),
                                    const SizedBox(width: 5),
                                    _KenneyDieFace(
                                      value: _lastRoll!.dieB,
                                      size: (cellPx * 0.56).clamp(16.0, 26.0),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              if (!vm.isLowFxActive &&
                  VisualAssets.instance.waterProgram != null)
                Positioned(
                  left: cellPx * 1.1,
                  top: cellPx * 1.1,
                  width: cellPx * 5.8,
                  height: cellPx * 5.8,
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Opacity(
                        opacity: 0.28,
                        child: CustomPaint(
                          painter: _LagoonWaterPainter(
                            program: VisualAssets.instance.waterProgram!,
                            accent: biome.accent,
                            phase: (_stepCtrl.value + _diceAnimCtrl.value) * 2.5 +
                                1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              if (vm.metaState.isLandmarkRushActive())
                Positioned(
                  left: cellPx * 1.18,
                  top: cellPx * 1.16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: const Color(0xDDFF6D00),
                      border: Border.all(
                        color: const Color(0xFFFFE082),
                        width: 1.0,
                      ),
                    ),
                    child: const Text(
                      'LANDMARK RUSH -25%',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),

              // 28 Perimeter 2.5D Board Tile Slabs + Tap-to-Inspect hitboxes
              for (var i = 0; i < 28; i++) ...[
                _buildSpaceTile(
                  space: ExpeditionBoardCatalog.spaceAt(i),
                  cellPx: cellPx,
                  isPlayerHere: (_visualBoardPos ?? exp.boardPosition) == i,
                ),
                Builder(
                  builder: (_) {
                    final (tr, tc) = _perimeterGridPos(i);
                    return Positioned(
                      top: tr * cellPx,
                      left: tc * cellPx,
                      width: cellPx,
                      height: cellPx,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () {
                          if (_isSteppingPawn) {
                            _skipSteppingAnimation();
                            return;
                          }
                          vm.audioService.playSound(SoundEffectType.selectTick);
                          vm.hapticService.play(GleamHapticPattern.selectTick);
                          setState(() {
                            _inspectedSpaceIdx =
                                _inspectedSpaceIdx == i ? null : i;
                          });
                        },
                      ),
                    );
                  },
                ),
              ],

              if (_inspectedSpaceIdx != null)
                Positioned(
                  left: cellPx * 1.25,
                  right: cellPx * 1.25,
                  bottom: cellPx * 1.2,
                  child: GestureDetector(
                    onTap: () => setState(() => _inspectedSpaceIdx = null),
                    child: Builder(
                      builder: (_) {
                        final inspected = ExpeditionBoardCatalog.spaceAt(
                          _inspectedSpaceIdx!,
                        );
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: PrismTheme.insetCard(
                            radius: 12,
                            borderColor: inspected.accent,
                            borderOpacity: 0.78,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '#${inspected.index} • ${inspected.title}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: inspected.accent,
                                      ),
                                    ),
                                    Text(
                                      _describeSpace(inspected),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Transform.rotate(
                                angle: pi / 4,
                                child: const GleamVectorIcon(
                                  GleamGlyph.plus,
                                  size: 13,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),

              if (_isSteppingPawn)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _skipSteppingAnimation,
                  ),
                ),

              // Animated 3D Explorer Pawn Token
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                left: tokenCol * cellPx + cellPx * 0.12,
                top: tokenRow * cellPx + cellPx * 0.10,
                width: cellPx * 0.76,
                height: cellPx * 0.76,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFF59D), PrismTheme.goldAccent],
                      ),
                      border: Border.all(
                        color: Colors.white,
                        width: 2.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: PrismTheme.goldAccent.withValues(alpha: 0.85),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Center(
                      child: ValueListenableBuilder<int>(
                        valueListenable: VisualAssets.instance.readyNotifier,
                        builder: (_, _, _) {
                          final pawnSpec = vm.activePawn;
                          final pawn = VisualAssets.instance
                              .boardTile(pawnSpec.spriteKey) ??
                              VisualAssets.instance.boardTile('pawn_explorer');
                          if (pawn != null) {
                            return Padding(
                              padding: const EdgeInsets.all(2),
                              child: RawImage(
                                image: pawn,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                              ),
                            );
                          }
                          return Image.asset(
                            'assets/sprites/gem_diamond.png',
                            width: cellPx * 0.44,
                            height: cellPx * 0.44,
                            errorBuilder: (_, _, _) => GleamVectorIcon(
                              GleamGlyph.sparkles,
                              size: cellPx * 0.34,
                              color: const Color(0xFF0A1020),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _boardTileArtKey(RuinSpaceType t) => switch (t) {
        RuinSpaceType.coinCache => 'tile_coin',
        RuinSpaceType.diceShrine || RuinSpaceType.vaultHeist => 'tile_dice',
        RuinSpaceType.cursedChest || RuinSpaceType.raidGate => 'tile_cursed',
        _ => 'tile_sanctum',
      };

  String? _cornerMonumentKey(int spaceIdx) => switch (spaceIdx % 28) {
        0 => 'agora',
        7 => 'chest',
        14 => 'observatory',
        21 => 'shield',
        _ => null,
      };

  String _biomeLandmarkKey(RuinBiome biome) {
    final p = biome.spritePath.toLowerCase();
    if (p.contains('observatory')) return 'observatory';
    if (p.contains('ziggurat')) return 'ziggurat';
    if (p.contains('citadel')) return 'citadel';
    return 'agora';
  }

  Widget _buildSpaceTile({
    required RuinBoardSpace space,
    required double cellPx,
    required bool isPlayerHere,
  }) {
    final (r, c) = _perimeterGridPos(space.index);
    final artKey = _boardTileArtKey(space.type);
    final cornerSpriteKey = _cornerMonumentKey(space.index);
    return Positioned(
      left: c * cellPx + 1.5,
      top: r * cellPx + 1.5,
      width: cellPx - 3.0,
      height: cellPx - 3.0,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(space.isCorner ? 11 : 7),
          color: isPlayerHere
              ? space.accent.withValues(alpha: 0.38)
              : const Color(0xE0131C36),
          border: Border.all(
            color: isPlayerHere
                ? PrismTheme.goldAccent
                : space.accent.withValues(alpha: space.isCorner ? 0.78 : 0.52),
            width: isPlayerHere ? 2.0 : (space.isCorner ? 1.5 : 1.0),
          ),
          boxShadow: [
            const BoxShadow(
              color: Color(0xFF050812),
              offset: Offset(0, 2),
            ),
            if (isPlayerHere || space.isCorner)
              BoxShadow(
                color: (isPlayerHere ? PrismTheme.goldAccent : space.accent)
                    .withValues(alpha: isPlayerHere ? 0.45 : 0.25),
                blurRadius: 8,
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: VisualAssets.instance.readyNotifier,
              builder: (_, _, _) {
                final slab = VisualAssets.instance.boardTile(artKey);
                final monument = cornerSpriteKey != null
                    ? (VisualAssets.instance.landmarkSprite(cornerSpriteKey) ??
                        VisualAssets.instance.propSprite(cornerSpriteKey))
                    : null;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (slab != null)
                      Opacity(
                        opacity: isPlayerHere ? 0.92 : 0.72,
                        child: RawImage(
                          image: slab,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    if (monument != null)
                      Padding(
                        padding: EdgeInsets.all(cellPx * 0.11),
                        child: Opacity(
                          opacity: isPlayerHere ? 0.98 : 0.85,
                          child: RawImage(
                            image: monument,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (!space.isCorner)
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x99060B18),
                  border: Border.all(
                    color: space.accent.withValues(alpha: 0.65),
                    width: 0.8,
                  ),
                ),
                child: GleamVectorIcon(
                  _spaceGlyph(space.type),
                  size: (cellPx * 0.34).clamp(10.0, 17.0),
                  color: space.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  GleamGlyph _spaceGlyph(RuinSpaceType t) => switch (t) {
        RuinSpaceType.sanctuaryStart => GleamGlyph.starFilled,
        RuinSpaceType.coinCache => GleamGlyph.sparkles,
        RuinSpaceType.diceShrine => GleamGlyph.dice,
        RuinSpaceType.shieldBastion => GleamGlyph.shield,
        RuinSpaceType.vaultHeist => GleamGlyph.crown,
        RuinSpaceType.cursedChest => GleamGlyph.gift,
        RuinSpaceType.raidGate => GleamGlyph.hammer,
        RuinSpaceType.stickerPackTile => GleamGlyph.cards,
        RuinSpaceType.landmarkCorner => GleamGlyph.compass,
      };

  Widget _buildStatusBanner(RuinBiome biome) {
    final msg = _statusMessage ??
        'Roll Dice to traverse ${biome.title} or earn Dice in Match-3!';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: PrismTheme.insetCard(
        radius: 13,
        borderColor: PrismTheme.goldAccent,
        borderOpacity: 0.55,
      ),
      child: Row(
        children: [
          if (_lastRoll != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: (_lastRoll!.isDoubles
                        ? const Color(0xFF00E676)
                        : PrismTheme.goldAccent)
                    .withValues(alpha: 0.24),
                border: Border.all(
                  color: (_lastRoll!.isDoubles
                          ? const Color(0xFF69F0AE)
                          : PrismTheme.goldAccent)
                      .withValues(alpha: 0.72),
                ),
              ),
              child: Text(
                _lastRoll!.isDoubles
                    ? 'DOUBLES! ${_lastRoll!.dieA}+${_lastRoll!.dieB}'
                    : '${_lastRoll!.dieA}+${_lastRoll!.dieB}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: _lastRoll!.isDoubles
                      ? const Color(0xFF69F0AE)
                      : const Color(0xFFFFF59D),
                ),
              ),
            ),
          Expanded(
            child: Text(
              msg,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLandmarkStrip(ExpeditionState exp, RuinBiome biome) {
    final landmarkKey = _biomeLandmarkKey(biome);
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: biome.landmarks.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final def = biome.landmarks[index];
          final tier = exp.landmarkTiers[index];
          final damaged = exp.damagedLandmarks.contains(index);
          final cost = damaged
              ? def.repairCost(tier, exp.boardLevel)
              : def.costForTier(tier, exp.boardLevel);
          final maxed = !damaged && tier >= 5;
          final affordable = !maxed && exp.ruinCoins >= cost;

          return InkWell(
            key: Key('landmark_card_$index'),
            onTap: maxed ? null : () => _upgradeLandmark(index),
            borderRadius: BorderRadius.circular(15),
            child: Container(
              width: 148,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: damaged
                      ? const [Color(0xFF4A1822), Color(0xFF210A12)]
                      : (affordable
                          ? const [Color(0xFF3E3010), Color(0xFF1A1408)]
                          : const [Color(0xFF1A2548), Color(0xFF0C1226)]),
                ),
                border: Border.all(
                  color: damaged
                      ? const Color(0xFFFF5252)
                      : (affordable ? PrismTheme.goldAccent : biome.accent),
                  width: affordable || damaged ? 1.8 : 1.0,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xFF050814),
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: VisualAssets.instance.readyNotifier,
                    builder: (_, _, _) {
                      final lmImg =
                          VisualAssets.instance.landmarkSprite(landmarkKey);
                      return Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: biome.accent.withValues(alpha: 0.16),
                          border: Border.all(
                            color: tier >= 3
                                ? PrismTheme.goldAccent.withValues(alpha: 0.65)
                                : Colors.white12,
                          ),
                        ),
                        child: lmImg != null
                            ? Transform.scale(
                                scale: 0.78 + tier * 0.045,
                                child: RawImage(
                                  image: lmImg,
                                  fit: BoxFit.contain,
                                ),
                              )
                            : GleamVectorIcon(
                                GleamGlyph.compass,
                                size: 16,
                                color: biome.accent,
                              ),
                      );
                    },
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          def.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Row(
                          children: [
                            for (var s = 0; s < 5; s++)
                              Padding(
                                padding: const EdgeInsets.only(right: 1.5),
                                child: GleamVectorIcon(
                                  s < tier
                                      ? GleamGlyph.starFilled
                                      : GleamGlyph.starEmpty,
                                  size: 9.5,
                                  color: s < tier
                                      ? PrismTheme.goldAccent
                                      : Colors.white24,
                                ),
                              ),
                          ],
                        ),
                        TactileProgressBar(
                          value: (tier / 5.0).clamp(0.0, 1.0),
                          height: 5,
                          green: true,
                          colors: [biome.accent, PrismTheme.goldAccent],
                          borderColor: biome.accent,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7),
                            color: maxed
                                ? const Color(0x3300E676)
                                : (damaged
                                    ? const Color(0x33FF5252)
                                    : (affordable
                                        ? const Color(0x33FFD54F)
                                        : Colors.black26)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              maxed
                                  ? 'MAX TIER'
                                  : (damaged ? 'REPAIR $cost' : 'BUILD $cost'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: maxed
                                    ? const Color(0xFF69F0AE)
                                    : (damaged
                                        ? const Color(0xFFFF8A80)
                                        : (affordable
                                            ? const Color(0xFFFFF59D)
                                            : Colors.white54)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRollDeck(ExpeditionState exp) {
    final effMult = exp.effectiveMultiplier;
    return Row(
      children: [
        // Chunky Tactile Multiplier buttons
        Expanded(
          flex: 3,
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final m in ExpeditionBoardCatalog.allowedMultipliers)
                SizedBox(
                  width: 44,
                  child: TactileButton(
                    key: Key('mult_chip_$m'),
                    tone: effMult == m
                        ? TactileTone.royalGold
                        : TactileTone.slate,
                    height: 30,
                    radius: 10,
                    lipHeight: 2.5,
                    enabled: exp.dice >= m || m == 1,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    onPressed: exp.dice >= m || m == 1
                        ? () => vm.setExpeditionMultiplier(m)
                        : null,
                    child: GleamStrokeText(
                      '×$m',
                      fontSize: 11,
                      strokeWidth: 2.0,
                      strokeColor: effMult == m
                          ? const Color(0xFF3E2200)
                          : const Color(0xFF0A0E22),
                      fillColor: (exp.dice >= m || m == 1)
                          ? Colors.white
                          : Colors.white38,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 7),
        // Play Match-3 for Dice
        TactileButton(
          key: const Key('board_play_match3_btn'),
          tone: TactileTone.sapphire,
          height: 48,
          radius: 14,
          lipHeight: 4.5,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          onPressed: widget.onPlayMatch3ForDice,
          child: const Text(
            '+Dice\nMatch',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(width: 7),
        // Giant Emerald ROLL Primary CTA
        KeyedSubtree(
          key: _rollOriginKey,
          child: TactileButton(
            key: const Key('roll_dice_btn'),
            tone: TactileTone.emerald,
            height: 50,
            radius: 16,
            lipHeight: 5.5,
            enabled: exp.dice > 0,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: exp.dice > 0 ? _rollDice : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GleamSpriteIcon(
                  spriteKey: 'tile_dice',
                  isBoardProp: true,
                  fallbackGlyph: GleamGlyph.dice,
                  size: 22,
                  fallbackColor: Colors.white,
                ),
                const SizedBox(width: 6),
                GleamStrokeText(
                  'ROLL (${exp.dice})',
                  fontSize: 13.5,
                  strokeWidth: 2.6,
                  fillColor: exp.dice > 0 ? Colors.white : Colors.white54,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _KenneyDieFace extends StatelessWidget {
  const _KenneyDieFace({required this.value, required this.size});

  final int value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final safeVal = value.clamp(1, 6);
    return ValueListenableBuilder<int>(
      valueListenable: VisualAssets.instance.readyNotifier,
      builder: (_, _, _) {
        final sprite = VisualAssets.instance.kenneySprite('die_$safeVal');
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: Colors.white,
            border: Border.all(color: PrismTheme.goldAccent, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: sprite != null
              ? RawImage(
                  image: sprite,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                )
              : Center(
                  child: Text(
                    '$safeVal',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF101830),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _TopResourceStrip extends StatelessWidget {
  const _TopResourceStrip({
    required this.vm,
    required this.coinPillKey,
    required this.shardPillKey,
    required this.onClose,
    required this.onOpenAlbum,
    required this.onOpenSocial,
    this.onOpenHelp,
  });

  final GameViewModel vm;
  final GlobalKey coinPillKey;
  final GlobalKey shardPillKey;
  final VoidCallback onClose;
  final VoidCallback onOpenAlbum;
  final VoidCallback onOpenSocial;
  final VoidCallback? onOpenHelp;

  @override
  Widget build(BuildContext context) {
    final exp = vm.metaState.expedition;
    final packs = vm.metaState.pendingStickerPacks.length;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                KeyedSubtree(
                  key: coinPillKey,
                  child: JewelResourcePill(
                    iconSpriteKey: 'coin',
                    fallbackGlyph: GleamGlyph.sparkles,
                    value: '${exp.ruinCoins}',
                    countValue: exp.ruinCoins,
                    accentColor: PrismTheme.goldAccent,
                    compact: true,
                  ),
                ),
                const SizedBox(width: 5),
                JewelResourcePill(
                  iconSpriteKey: 'shield',
                  fallbackGlyph: GleamGlyph.shield,
                  value: '${exp.shields}/3',
                  accentColor: PrismTheme.cyanGlow,
                  compact: true,
                ),
                const SizedBox(width: 5),
                KeyedSubtree(
                  key: shardPillKey,
                  child: JewelResourcePill(
                    iconSpriteKey: 'shard',
                    fallbackGlyph: GleamGlyph.sparkles,
                    value: '${vm.metaState.shards}✦',
                    countValue: vm.metaState.shards,
                    valueSuffix: '✦',
                    accentColor: const Color(0xFFEA80FC),
                    compact: true,
                  ),
                ),
                const SizedBox(width: 5),
                JewelResourcePill(
                  iconSpriteKey: 'crown',
                  fallbackGlyph: GleamGlyph.crown,
                  value: 'NW ${exp.ruinsNetWorth}',
                  accentColor: const Color(0xFF00E676),
                  compact: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        TactileIconMedallion(
          key: const Key('board_album_btn'),
          size: 36,
          tone: TactileTone.royalGold,
          badgeText: packs > 0 ? '$packs' : null,
          tooltip: 'Sticker Album',
          onTap: onOpenAlbum,
          child: const GleamSpriteIcon(
            spriteKey: 'album',
            fallbackGlyph: GleamGlyph.cards,
            size: 19,
            fallbackColor: Colors.white,
          ),
        ),
        const SizedBox(width: 5),
        TactileIconMedallion(
          key: const Key('board_social_btn'),
          size: 36,
          tone: TactileTone.sapphire,
          tooltip: 'Friends & Raids',
          onTap: onOpenSocial,
          child: const GleamSpriteIcon(
            spriteKey: 'friends',
            fallbackGlyph: GleamGlyph.crown,
            size: 19,
            fallbackColor: Colors.white,
          ),
        ),
        if (onOpenHelp != null) ...[
          const SizedBox(width: 5),
          TactileIconMedallion(
            key: const Key('board_help_btn'),
            size: 36,
            tone: TactileTone.amethyst,
            tooltip: 'Board Guide',
            onTap: onOpenHelp!,
            child: const GleamSpriteIcon(
              spriteKey: 'help',
              fallbackGlyph: GleamGlyph.compass,
              size: 19,
              fallbackColor: Colors.white,
            ),
          ),
        ],
        const SizedBox(width: 5),
        TactileCloseButton(
          key: const Key('board_close_btn'),
          onClose: onClose,
          size: 36,
        ),
      ],
    );
  }
}

class _LagoonWaterPainter extends CustomPainter {
  const _LagoonWaterPainter({
    required this.program,
    required this.accent,
    required this.phase,
  });

  final ui.FragmentProgram program;
  final Color accent;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c2 = Color.lerp(accent, const Color(0xFF0A3A54), 0.55) ?? accent;
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, phase)
      ..setFloat(3, 0.85)
      ..setFloat(4, 0.45)
      ..setFloat(5, 0.65)
      ..setFloat(6, 0.58)
      ..setFloat(7, 0.25)
      ..setFloat(8, accent.r)
      ..setFloat(9, accent.g)
      ..setFloat(10, accent.b)
      ..setFloat(11, c2.r)
      ..setFloat(12, c2.g)
      ..setFloat(13, c2.b);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _LagoonWaterPainter oldDelegate) =>
      oldDelegate.program != program ||
      oldDelegate.accent != accent ||
      oldDelegate.phase != phase;
}
