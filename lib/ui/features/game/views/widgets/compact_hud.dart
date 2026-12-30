import 'dart:math';
import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/game_mode.dart';
import '../../../../../domain/models/gem_type.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../../domain/models/poker_hand.dart';
import '../../../../core/gleam_brand_widgets.dart';
import '../../../../core/tactile_ui.dart';
import '../../../../core/theme.dart';
import '../../../../core/visual_assets.dart';
import '../../view_models/game_view_model.dart';
import '../painters/gem_painter.dart';

class CompactTopHud extends StatelessWidget {
  const CompactTopHud({
    super.key,
    required this.vm,
    required this.onOpenMenu,
    required this.onHint,
    this.onOpenHelp,
    this.isCompactSide = false,
  });

  final GameViewModel vm;
  final VoidCallback onOpenMenu;
  final VoidCallback onHint;
  final VoidCallback? onOpenHelp;
  final bool isCompactSide;

  @override
  Widget build(BuildContext context) {
    final engine = vm.engine;
    final formattedScore = _formatNumber(vm.displayedScore.round());
    final hasClaimable = vm.metaState.claimableCount > 0;

    if (isCompactSide) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SmallMedallionButton(
                  key: const Key('menu_button'),
                  glyph: GleamGlyph.menuSliders,
                  tooltip: 'Menu',
                  tone: TactileTone.slate,
                  showBadgeDot: hasClaimable,
                  size: onOpenHelp != null ? 35 : 40,
                  onTap: onOpenMenu,
                ),
                if (onOpenHelp != null)
                  _SmallMedallionButton(
                    key: const Key('hud_help_button'),
                    glyph: GleamGlyph.compass,
                    spriteKey: 'help',
                    tooltip: 'Guide',
                    tone: TactileTone.royalGold,
                    size: 35,
                    onTap: onOpenHelp!,
                  ),
                _SmallMedallionButton(
                  key: const Key('hint_button'),
                  glyph: GleamGlyph.sparkles,
                  tooltip: 'Hint',
                  tone: TactileTone.royalGold,
                  size: onOpenHelp != null ? 35 : 40,
                  onTap: onHint,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _ScoreAndModePill(
              vm: vm,
              formattedScore: formattedScore,
              compact: true,
            ),
            const SizedBox(height: 8),
            _ModeProgressStrip(
              vm: vm,
              engineMode: engine.mode,
              isVertical: true,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SmallMedallionButton(
                key: const Key('menu_button'),
                glyph: GleamGlyph.menuSliders,
                tooltip: 'Menu',
                tone: TactileTone.slate,
                showBadgeDot: hasClaimable,
                onTap: onOpenMenu,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _ScoreAndModePill(
                    vm: vm,
                    formattedScore: formattedScore,
                  ),
                ),
              ),
              if (onOpenHelp != null) ...[
                _SmallMedallionButton(
                  key: const Key('hud_help_button'),
                  glyph: GleamGlyph.compass,
                  spriteKey: 'help',
                  tooltip: 'Game Guide & Codex',
                  tone: TactileTone.royalGold,
                  size: 38,
                  onTap: onOpenHelp!,
                ),
                const SizedBox(width: 6),
              ],
              _SmallMedallionButton(
                key: const Key('hint_button'),
                glyph: GleamGlyph.sparkles,
                tooltip: 'Hint',
                tone: TactileTone.royalGold,
                onTap: onHint,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _ModeProgressStrip(vm: vm, engineMode: engine.mode),
        ],
      ),
    );
  }

  static String _formatNumber(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _SmallMedallionButton extends StatelessWidget {
  const _SmallMedallionButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.tone,
    required this.onTap,
    this.spriteKey,
    this.showBadgeDot = false,
    this.size = 40,
  });

  final GleamGlyph glyph;
  final String tooltip;
  final TactileTone tone;
  final VoidCallback onTap;
  final String? spriteKey;
  final bool showBadgeDot;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TactileIconMedallion(
      onTap: onTap,
      size: size,
      tone: tone,
      badgeText: showBadgeDot ? '!' : null,
      badgeColor: const Color(0xFFFF6D00),
      tooltip: tooltip,
      child: spriteKey != null
          ? GleamSpriteIcon(
              spriteKey: spriteKey!,
              fallbackGlyph: glyph,
              size: size * 0.52,
              fallbackColor: Colors.white,
            )
          : GleamVectorIcon(
              glyph,
              color: Colors.white,
              size: size * 0.48,
            ),
    );
  }
}

class _ScoreAndModePill extends StatelessWidget {
  const _ScoreAndModePill({
    required this.vm,
    required this.formattedScore,
    this.compact = false,
  });

  final GameViewModel vm;
  final String formattedScore;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final engine = vm.engine;
    final activeMult = engine.mode == GameMode.blitz
        ? engine.speedMultiplier
        : (vm.isBoardFullyIdle ? 1 : (engine.cascadeStep + 1));
    final blitzFlameActive =
        engine.mode == GameMode.blitz && engine.speedMultiplier >= 2;
    final pulseScale = vm.scorePulseTimer > 0
        ? 1.0 + 0.06 * sin((vm.scorePulseTimer / 0.24) * pi)
        : 1.0;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          colors: [Color(0xFF1F2B52), Color(0xFF0B1228)],
        ),
        border: Border.all(
          color: PrismTheme.goldAccent.withValues(alpha: 0.72),
        ),
      ),
      child: Text(
        engine.mode == GameMode.classic
            ? 'STG ${engine.stage}'
            : engine.mode.shortTitle,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
          color: Color(0xFFFFECB3),
        ),
      ),
    );

    final multPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          colors: (activeMult >= 3 || blitzFlameActive)
              ? const [Color(0xFFFF9800), Color(0xFFD50000)]
              : const [Color(0xFF8E24AA), Color(0xFF4A148C)],
        ),
        border: Border.all(
          color: blitzFlameActive
              ? const Color(0xFFFFEA00)
              : Colors.white.withValues(alpha: 0.52),
        ),
        boxShadow: (activeMult >= 2 || blitzFlameActive)
            ? [
                BoxShadow(
                  color: (blitzFlameActive
                          ? const Color(0xFFFF6D00)
                          : const Color(0xFFEA80FC))
                      .withValues(alpha: 0.60),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: Text(
        'x$activeMult',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );

    final flowPill = vm.flowStreak >= 2
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: const LinearGradient(
                colors: [Color(0xFF00E5FF), Color(0xFF2979FF)],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GleamVectorIcon(
                  GleamGlyph.flame,
                  size: 10,
                  color: Colors.white,
                ),
                const SizedBox(width: 2),
                Text(
                  '${vm.flowStreak}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          )
        : null;

    final lowMovePill = (engine.mode == GameMode.classic &&
            engine.validMovesCached > 0 &&
            engine.validMovesCached <= 2 &&
            !engine.isGameOver)
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6D00), Color(0xFFD50000)],
              ),
              border: Border.all(color: Colors.white70),
            ),
            child: Text(
              '${engine.validMovesCached} LEFT',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          )
        : null;

    final scoreText = Transform.scale(
      scale: pulseScale,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: GleamStrokeText(
          formattedScore,
          fontSize: compact ? 18 : 21,
          strokeWidth: 3.0,
          letterSpacing: 0.5,
          tabular: true,
          maxLines: 1,
          fillColor:
              vm.isNewHighScore ? const Color(0xFFFFF8E1) : Colors.white,
          gradientColors: vm.isNewHighScore
              ? const [
                  Color(0xFFFFFFFF),
                  Color(0xFFFFF3B0),
                  PrismTheme.goldAccent,
                ]
              : null,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 18 : 22),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xF024305A),
            Color(0xF5111834),
            Color(0xFA090E20),
          ],
        ),
        border: Border.all(
          color: vm.isNewHighScore
              ? PrismTheme.goldAccent
              : PrismTheme.goldAccent.withValues(alpha: 0.62),
          width: vm.isNewHighScore ? 1.8 : 1.4,
        ),
        boxShadow: [
          const BoxShadow(
            color: Color(0xFF060916),
            offset: Offset(0, 3),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          if (vm.isNewHighScore)
            BoxShadow(
              color: PrismTheme.goldAccent.withValues(alpha: 0.28),
              blurRadius: 12,
            ),
        ],
      ),
      child: compact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      badge,
                      const SizedBox(width: 6),
                      multPill,
                      if (flowPill != null) ...[
                        const SizedBox(width: 5),
                        flowPill,
                      ],
                      if (lowMovePill != null) ...[
                        const SizedBox(width: 5),
                        lowMovePill,
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                scoreText,
              ],
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  badge,
                  const SizedBox(width: 8),
                  scoreText,
                  const SizedBox(width: 8),
                  multPill,
                  if (flowPill != null) ...[
                    const SizedBox(width: 5),
                    flowPill,
                  ],
                  if (lowMovePill != null) ...[
                    const SizedBox(width: 5),
                    lowMovePill,
                  ],
                ],
              ),
            ),
    );
  }
}

class _ModeProgressStrip extends StatelessWidget {
  const _ModeProgressStrip({
    required this.vm,
    required this.engineMode,
    this.isVertical = false,
  });

  final GameViewModel vm;
  final GameMode engineMode;
  final bool isVertical;

  @override
  Widget build(BuildContext context) {
    final engine = vm.engine;

    switch (engineMode) {
      case GameMode.classic:
        final nearBest = !engine.isCampaignStage &&
            vm.bestTargetScore > 0 &&
            vm.livePointsToBest > 0 &&
            vm.livePointsToBest <= 1000;
        final label = engine.isCampaignStage
            ? 'LV ${engine.campaignLevel} • ${engine.stageProgress}/${engine.stageTarget} • ${engine.movesRemaining} MV'
            : '${engine.stageProgress} / ${engine.stageTarget}';
        final tube = _EnergyTubeIndicator(
          vm: vm,
          ratio: vm.displayStageRatio.clamp(0.0, 1.0),
          label: label,
          fillColors: engine.isCampaignStage
              ? const [Color(0xFFEA80FC), Color(0xFF651FFF)]
              : (nearBest
                  ? const [Color(0xFFFFD54F), Color(0xFFFF8F00)]
                  : const [Color(0xFF00E5FF), Color(0xFF2979FF)]),
          isVertical: isVertical,
        );
        if (engine.isCampaignStage) {
          final isBoss = engine.isCampaignBoss && engine.bossMaxHp > 0;
          final bossPlaque = isBoss ? _GuardianBossHudPlaque(vm: vm) : null;
          final hasExtraGoals = engine.campaignClearGoalA > 0 ||
              engine.campaignClearGoalB > 0 ||
              (!isBoss && engine.campaignObstacleTarget > 0) ||
              engine.isOverdriveActive ||
              engine.resonanceCharge >= 20 ||
              (engine.movesRemaining <= 4 && !engine.isGameOver);
          if (!hasExtraGoals && bossPlaque == null) return tube;
          final chips = <Widget>[
            if (engine.isOverdriveActive || engine.resonanceCharge >= 20)
              _CampaignGoalChip(
                color: const Color(0xFF40E0FF),
                label: engine.isOverdriveActive
                    ? 'OVERDRIVE 2× (${engine.overdriveTurnsRemaining}T)'
                    : 'RES ${engine.resonanceCharge.round()}%',
                met: engine.isOverdriveActive,
              ),
            if (engine.campaignClearGoalA > 0 &&
                engine.campaignTargetColorA != null)
              _CampaignGoalChip(
                color: engine.campaignTargetColorA!.primaryColor,
                label:
                    '${engine.campaignTargetColorA!.shortCode} ${engine.campaignColorCountA}/${engine.campaignClearGoalA}',
                met: engine.campaignColorCountA >= engine.campaignClearGoalA,
              ),
            if (engine.campaignClearGoalB > 0 &&
                engine.campaignTargetColorB != null)
              _CampaignGoalChip(
                color: engine.campaignTargetColorB!.primaryColor,
                label:
                    '${engine.campaignTargetColorB!.shortCode} ${engine.campaignColorCountB}/${engine.campaignClearGoalB}',
                met: engine.campaignColorCountB >= engine.campaignClearGoalB,
              ),
            if (!isBoss && engine.campaignObstacleTarget > 0)
              _CampaignGoalChip(
                color: const Color(0xFF80F8FF),
                label:
                    'OBJ ${engine.campaignObstaclesCleared}/${engine.campaignObstacleTarget}',
                met: engine.campaignObstaclesCleared >=
                    engine.campaignObstacleTarget,
              ),
            if (engine.movesRemaining <= 4 && !engine.isGameOver)
              _CampaignGoalChip(
                color: const Color(0xFFFF5252),
                label: '${engine.movesRemaining} MV!',
                met: false,
                urgent: true,
              ),
          ];
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bossPlaque != null) ...[
                bossPlaque,
                const SizedBox(height: 4),
              ] else
                tube,
              if (chips.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 3,
                  alignment: WrapAlignment.center,
                  children: chips,
                ),
              ],
            ],
          );
        }
        if (!nearBest) return tube;
        final chaseChip = Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(
              colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x66FFB300), blurRadius: 8),
            ],
          ),
          child: Text(
            '${vm.livePointsToBest} to Best',
            maxLines: 1,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF211300),
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        );
        return isVertical
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [tube, const SizedBox(height: 6), chaseChip],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: tube),
                  const SizedBox(width: 6),
                  chaseChip,
                ],
              );

      case GameMode.blitz:
        final secs = engine.remainingSeconds.ceil();
        final ratio = (engine.remainingSeconds / 60.0).clamp(0.0, 1.0);
        final timeStr =
            '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
        final odSuffix = engine.isOverdriveActive ? ' • 2× OD' : '';
        return _EnergyTubeIndicator(
          vm: vm,
          ratio: ratio,
          label: engine.inLastHurrah
              ? 'LAST HURRAH! $timeStr$odSuffix'
              : 'TIME $timeStr${engine.reserveBonusSeconds > 0 ? ' (+${engine.reserveBonusSeconds}s)' : ''}$odSuffix',
          fillColors: engine.isOverdriveActive
              ? const [Color(0xFF40E0FF), Color(0xFFEA80FC)]
              : (engine.inLastHurrah
                  ? const [Color(0xFFFFD54F), Color(0xFFFF6D00)]
                  : const [Color(0xFFFFAB40), Color(0xFFFF3D00)]),
          isVertical: isVertical,
        );

      case GameMode.zen:
        return Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0x990D2230),
                border: Border.all(
                    color: const Color(0xFF80DEEA).withValues(alpha: 0.42)),
              ),
              child: const Text(
                'ENDLESS ZEN • BREATHE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: Color(0xFFB2EBF2),
                ),
              ),
            ),
            InkWell(
              onTap: vm.toggleAmbient,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: vm.settings.ambientEnabled
                      ? const Color(0xAA00695C)
                      : const Color(0x990D2230),
                  border: Border.all(
                    color: vm.settings.ambientEnabled
                        ? const Color(0xFF64FFDA)
                        : Colors.white24,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GleamVectorIcon(
                      vm.settings.ambientEnabled
                          ? GleamGlyph.musicNote
                          : GleamGlyph.volumeOff,
                      size: 12,
                      color: const Color(0xFFB2EBF2),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      vm.settings.ambientEnabled ? 'AMBIENT ON' : 'AMBIENT OFF',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case GameMode.excavation:
        final secs = engine.remainingSeconds.ceil();
        final timeStr =
            '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
        return _EnergyTubeIndicator(
          vm: vm,
          ratio: (engine.remainingSeconds / 90.0).clamp(0.0, 1.0),
          label:
              'DEPTH ${engine.depthMeters}m • $timeStr${engine.isOverdriveActive ? " • 2× OD" : ""}',
          fillColors: engine.isOverdriveActive
              ? const [Color(0xFF40E0FF), Color(0xFFFFD54F)]
              : const [Color(0xFFFFCA28), Color(0xFFEF6C00)],
          isVertical: isVertical,
        );

      case GameMode.iceDefense:
        final maxIce = engine.iceHeight.reduce(max);
        final warning = engine.iceWarningCountdown >= 0;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color:
                warning ? const Color(0xD98E0000) : const Color(0xA60B1E40),
            border: Border.all(
              color: warning
                  ? const Color(0xFFFF5252)
                  : const Color(0xFF80D8FF).withValues(alpha: 0.52),
            ),
          ),
          child: Text(
            warning
                ? 'FROST WARNING! BREAK ICE (${engine.iceWarningCountdown.ceil()}s)'
                : 'FROST: $maxIce / 8 • SHATTER RIME SHELLS',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: warning ? Colors.white : const Color(0xFFB3E5FC),
            ),
          ),
        );

      case GameMode.cardMatch:
        final liveRank = engine.currentHand.length == 5
            ? evaluateCrystalHand(engine.currentHand).label
            : null;
        final partialRank = (engine.currentHand.length >= 3 &&
                engine.currentHand.length < 5)
            ? evaluatePartialCrystalHand(engine.currentHand)
            : PokerRank.highCard;
        final canBank =
            !engine.isGameOver && partialRank != PokerRank.highCard;
        final canPurify = !engine.isGameOver &&
            engine.cursedRank != null &&
            (engine.cursePurifiesRemaining > 0 || engine.feverCharge >= 0.35);
        String? seekLabel;
        if (engine.currentHand.isNotEmpty && engine.currentHand.length < 5) {
          final counts = <GemColor, int>{};
          for (final g in engine.currentHand) {
            counts[g] = (counts[g] ?? 0) + 1;
          }
          GemColor? topGem;
          var topCount = 0;
          counts.forEach((k, v) {
            if (v > topCount) {
              topCount = v;
              topGem = k;
            }
          });
          if (topGem != null) {
            seekLabel = topCount >= 2
                ? 'SEEK ${topGem!.name.toUpperCase()} ×${topCount + 1}'
                : 'AIM ${topGem!.name.toUpperCase()} PAIR';
          }
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: PrismTheme.materialCard(
            FrameMaterial.velvetRelic,
            radius: 14,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.52,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 5; i++)
                  InkWell(
                    key: Key('hand_slot_$i'),
                    borderRadius: BorderRadius.circular(6),
                    onTap: i < engine.currentHand.length &&
                            !engine.isGameOver &&
                            !engine.handRedrawUsed
                        ? () => vm.redrawHandCard(i)
                        : null,
                    child: Container(
                      width: 24,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: const Color(0xFF0A0614),
                        border: Border.all(
                          color: i < engine.currentHand.length
                              ? const Color(0xFFFFD54F)
                              : Colors.white24,
                        ),
                      ),
                      child: i < engine.currentHand.length
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  painter: _MiniGemIconPainter(
                                    color: engine.currentHand[i],
                                    skin: vm.activeSkin,
                                    timeSec: vm.timeSec,
                                  ),
                                ),
                                if (!engine.handRedrawUsed)
                                  const Positioned(
                                    right: 1,
                                    bottom: 1,
                                    child: GleamVectorIcon(
                                      GleamGlyph.refresh,
                                      size: 7.5,
                                      color: Colors.white70,
                                    ),
                                  ),
                              ],
                            )
                          : const Center(
                              child: Text(
                                '•',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.white38,
                                ),
                              ),
                            ),
                    ),
                  ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      liveRank ?? 'CURSE: ${engine.cursedRank?.label ?? "None"}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFAB91),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var s = 0; s < 3; s++)
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Text(
                              '☠',
                              style: TextStyle(
                                fontSize: 10,
                                color: s < engine.skulls
                                    ? const Color(0xFFFF5252)
                                    : Colors.white24,
                              ),
                            ),
                          ),
                        if (seekLabel != null) ...[
                          const SizedBox(width: 4),
                          Container(
                            key: const Key('card_match_seek_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: PrismTheme.cyanGlow.withValues(alpha: 0.2),
                              border: Border.all(
                                color: PrismTheme.cyanGlow.withValues(
                                  alpha: 0.65,
                                ),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              seekLabel,
                              style: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: PrismTheme.cyanGlow,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                if (canBank) ...[
                  const SizedBox(width: 6),
                  TactileButton(
                    key: const Key('card_match_bank_btn'),
                    onPressed: vm.bankCurrentHandEarly,
                    tone: TactileTone.emerald,
                    height: 26,
                    radius: 8,
                    lipHeight: 2.5,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: const GleamStrokeText(
                      'BANK',
                      fontSize: 9.5,
                      strokeWidth: 2.0,
                    ),
                  ),
                ],
                if (canPurify) ...[
                  const SizedBox(width: 4),
                  TactileButton(
                    key: const Key('card_match_purify_btn'),
                    onPressed: vm.purifyCursedRank,
                    tone: TactileTone.sapphire,
                    height: 26,
                    radius: 8,
                    lipHeight: 2.5,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: const GleamStrokeText(
                      'PURIFY',
                      fontSize: 9.5,
                      strokeWidth: 2.0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
    }
  }
}

class _GuardianBossHudPlaque extends StatelessWidget {
  const _GuardianBossHudPlaque({required this.vm});

  final GameViewModel vm;

  @override
  Widget build(BuildContext context) {
    final engine = vm.engine;
    final hpRatio = engine.bossMaxHp > 0
        ? (engine.bossHp / engine.bossMaxHp).clamp(0.0, 1.0)
        : 0.0;
    final bossTitle =
        engine.bossName.isEmpty ? 'RUIN GUARDIAN' : engine.bossName.toUpperCase();
    final dangerCast = engine.bossHazardCountdown <= 1;

    return ConstrainedBox(
      key: const Key('guardian_boss_hud'),
      constraints: const BoxConstraints(maxWidth: 330),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: PrismTheme.materialCard(
          FrameMaterial.ruinsStone,
          radius: 14,
          borderColor:
              dangerCast ? PrismTheme.crimsonAlert : const Color(0xFFFFAB40),
          borderOpacity: 0.85,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GleamSpriteIcon(
              spriteKey: 'guardian_idol',
              fallbackGlyph: GleamGlyph.crown,
              size: 28,
              fallbackColor: Color(0xFFFFAB40),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: GleamStrokeText(
                          bossTitle,
                          fontSize: 10.5,
                          strokeWidth: 2.2,
                          fillColor: const Color(0xFFFFE082),
                          textAlign: TextAlign.left,
                        ),
                      ),
                      Text(
                        '${engine.bossHp}/${engine.bossMaxHp} HP • ${engine.movesRemaining} MV',
                        style: PrismTheme.tabularStyle(
                          fontSize: 9.5,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  TactileProgressBar(
                    value: hpRatio,
                    height: 8,
                    colors: const [Color(0xFFFF5252), Color(0xFFFFAB40)],
                    borderColor: const Color(0xFFFFD54F),
                    milestones: const [0.33, 0.66],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: dangerCast
                    ? const Color(0xDD8E0000)
                    : const Color(0xCC1E1410),
                border: Border.all(
                  color: dangerCast
                      ? const Color(0xFFFF5252)
                      : const Color(0xFFFFAB40).withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                'SEAL ${engine.bossHazardCountdown}',
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignGoalChip extends StatelessWidget {
  const _CampaignGoalChip({
    required this.color,
    required this.label,
    required this.met,
    this.urgent = false,
  });

  final Color color;
  final String label;
  final bool met;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final borderColor = met
        ? const Color(0xFF00E676)
        : (urgent ? const Color(0xFFFF5252) : color.withValues(alpha: 0.78));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        color: urgent
            ? const Color(0xD97F0000)
            : (met ? const Color(0xC00A3522) : const Color(0xCC151226)),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: met ? const Color(0xFF00E676) : color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: met ? const Color(0xFFB9F6CA) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniGemIconPainter extends CustomPainter {
  _MiniGemIconPainter({
    required this.color,
    required this.skin,
    required this.timeSec,
  });

  final GemColor color;
  final GemSkinId skin;
  final double timeSec;

  @override
  void paint(Canvas canvas, Size size) {
    GemRenderer.drawTile(
      canvas,
      tile: Tile(id: 0, kind: CellKind.gem, color: color),
      center: Offset(size.width / 2, size.height / 2),
      cellSize: min(size.width, size.height) * 0.9,
      timeSec: timeSec,
      skin: skin,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniGemIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.skin != skin;
}

class _EnergyTubeIndicator extends StatelessWidget {
  const _EnergyTubeIndicator({
    required this.vm,
    required this.ratio,
    required this.label,
    required this.fillColors,
    this.isVertical = false,
  });

  final GameViewModel vm;
  final double ratio;
  final String label;
  final List<Color> fillColors;
  final bool isVertical;

  @override
  Widget build(BuildContext context) {
    if (isVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 132,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xD9070D1C),
              border: Border.all(
                color: const Color(0xFF9FB4D6).withValues(alpha: 0.85),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: fillColors.first.withValues(alpha: 0.30),
                  blurRadius: 12,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _PlasmaTubePainter(
                  vm: vm,
                  ratio: ratio,
                  fillColors: fillColors,
                  isVertical: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      );
    }

    final feverHot = vm.engine.isOverdriveActive ||
        vm.engine.feverActiveRemaining > 0 ||
        vm.engine.feverCharge >= 0.75;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 310),
      child: Container(
        height: 21,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: const Color(0xD9080E1E),
          border: Border.all(
            color: (feverHot
                    ? const Color(0xFFFFD54F)
                    : const Color(0xFFD7B377))
                .withValues(alpha: feverHot ? 0.96 : 0.82),
            width: feverHot ? 1.8 : 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 6,
            ),
            if (ratio > 0.85 || feverHot)
              BoxShadow(
                color: (feverHot ? const Color(0xFFFFAB40) : fillColors.first)
                    .withValues(alpha: 0.42),
                blurRadius: feverHot ? 11 : 8,
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _PlasmaTubePainter(
                  vm: vm,
                  ratio: ratio,
                  fillColors: fillColors,
                  isVertical: false,
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 10.2,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                      shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlasmaTubePainter extends CustomPainter {
  _PlasmaTubePainter({
    required this.vm,
    required this.ratio,
    required this.fillColors,
    required this.isVertical,
  }) : super(repaint: vm.boardRepaintNotifier);

  final GameViewModel vm;
  final double ratio;
  final List<Color> fillColors;
  final bool isVertical;

  @override
  void paint(Canvas canvas, Size size) {
    final timeSec = vm.timeSec;
    final clamped = ratio.clamp(0.0, 1.0);
    final fillRect = isVertical
        ? Rect.fromLTWH(
            0,
            size.height * (1.0 - clamped),
            size.width,
            size.height * clamped,
          )
        : Rect.fromLTWH(0, 0, size.width * clamped, size.height);

    if (clamped > 0.005) {
      canvas.drawRect(
        fillRect,
        Paint()
          ..shader = LinearGradient(
            begin: isVertical ? Alignment.bottomCenter : Alignment.centerLeft,
            end: isVertical ? Alignment.topCenter : Alignment.centerRight,
            colors: fillColors,
          ).createShader(fillRect),
      );

      // Luminous leading meniscus line
      if (isVertical) {
        canvas.drawLine(
          Offset(0, fillRect.top),
          Offset(size.width, fillRect.top),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..strokeWidth = 2.2,
        );
      } else {
        canvas.drawLine(
          Offset(fillRect.right, 0),
          Offset(fillRect.right, size.height),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..strokeWidth = 2.2,
        );
      }

      canvas.save();
      canvas.clipRect(fillRect);
      final plasmaProg =
          vm.isLowFxActive ? null : VisualAssets.instance.prismPlasmaProgram;
      if (plasmaProg != null && fillRect.width > 4 && fillRect.height > 4) {
        final primary = fillColors.isNotEmpty
            ? fillColors.first
            : const Color(0xFF40E0FF);
        final pShader = plasmaProg.fragmentShader()
          ..setFloat(0, fillRect.width)
          ..setFloat(1, fillRect.height)
          ..setFloat(2, timeSec * 1.1)
          ..setFloat(3, 0.42 + 0.35 * clamped)
          ..setFloat(4, primary.r)
          ..setFloat(5, primary.g)
          ..setFloat(6, primary.b);
        canvas.translate(fillRect.left, fillRect.top);
        canvas.drawRect(
          Offset.zero & fillRect.size,
          Paint()
            ..shader = pShader
            ..blendMode = BlendMode.plus,
        );
        canvas.translate(-fillRect.left, -fillRect.top);
      }

      final bubblePaint = Paint()..color = Colors.white.withValues(alpha: 0.48);
      for (var i = 0; i < 8; i++) {
        final phase = ((timeSec * (0.45 + (i % 3) * 0.15) + i * 0.19) % 1.0);
        final bx = isVertical
            ? size.width * (0.2 + ((i * 37) % 60) / 100.0)
            : fillRect.width * phase;
        final by = isVertical
            ? size.height * (1.0 - phase)
            : size.height * (0.25 + ((i * 29) % 50) / 100.0);
        canvas.drawCircle(Offset(bx, by), 2.0 + (i % 2), bubblePaint);
      }
      if (!vm.isLowFxActive) {
        final sweepPos = ((timeSec * 0.6) % 1.4) - 0.2;
        final sweepRect = isVertical
            ? Rect.fromLTWH(0, size.height * sweepPos, size.width, 18)
            : Rect.fromLTWH(fillRect.width * sweepPos, 0, 26, size.height);
        canvas.drawRect(
          sweepRect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.transparent,
                Colors.white.withValues(alpha: 0.22),
                Colors.transparent,
              ],
            ).createShader(sweepRect),
        );
      }
      canvas.restore();
    }

    final sheenRect = isVertical
        ? Rect.fromLTWH(4, 0, 5, size.height)
        : Rect.fromLTWH(0, 2, size.width, 4);
    canvas.drawRect(
      sheenRect,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _PlasmaTubePainter oldDelegate) =>
      oldDelegate.ratio != ratio || oldDelegate.isVertical != isVertical;
}

/// Sculpted 3D Temple Booster Tray & Vault Dock with bespoke 3D sprite medallions.
class BoosterAndVaultBar extends StatelessWidget {
  const BoosterAndVaultBar({
    super.key,
    required this.vm,
    required this.onOpenVault,
    this.isVertical = false,
  });

  final GameViewModel vm;
  final VoidCallback onOpenVault;
  final bool isVertical;

  @override
  Widget build(BuildContext context) {
    final meta = vm.metaState;
    final hasClaim = meta.claimableCount > 0;
    final vaultPill = _MicroPillButton(
      key: const Key('open_vault_button'),
      spriteKey: 'shard',
      glyph: GleamGlyph.sparkles,
      label: '${meta.shards}✦',
      tone: hasClaim ? TactileTone.royalGold : TactileTone.sapphire,
      accentColor: PrismTheme.cyanGlow,
      highlighted: hasClaim,
      tall: !isVertical,
      onTap: onOpenVault,
    );

    final boosterPills = [
      for (final b in BoosterType.values)
        _MicroPillButton(
          key: Key('booster_${b.name}'),
          spriteKey: switch (b) {
            BoosterType.hammer => 'hammer',
            BoosterType.shuffle => 'shuffle',
            BoosterType.novaWand => 'wand',
          },
          glyph: switch (b) {
            BoosterType.hammer => GleamGlyph.hammer,
            BoosterType.shuffle => GleamGlyph.shuffle,
            BoosterType.novaWand => GleamGlyph.wand,
          },
          label: '${b.shortLabel} ${meta.boosterCount(b)}',
          tone: vm.armedBooster == b
              ? TactileTone.royalGold
              : switch (b) {
                  BoosterType.hammer => TactileTone.crimson,
                  BoosterType.shuffle => TactileTone.sapphire,
                  BoosterType.novaWand => TactileTone.amethyst,
                },
          accentColor: switch (b) {
            BoosterType.hammer => const Color(0xFFFF7043),
            BoosterType.shuffle => const Color(0xFF80D8FF),
            BoosterType.novaWand => const Color(0xFFEA80FC),
          },
          highlighted: vm.armedBooster == b,
          enabled: meta.boosterCount(b) > 0 && !vm.engine.isGameOver,
          tall: !isVertical,
          onTap: () => vm.activateBooster(b),
        ),
    ];

    if (isVertical) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            vaultPill,
            const SizedBox(height: 6),
            for (final pill in boosterPills) ...[
              pill,
              const SizedBox(height: 5),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: PrismTheme.materialCard(
        FrameMaterial.ruinsStone,
        radius: 18,
        borderOpacity: 0.48,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            vaultPill,
            const SizedBox(width: 7),
            for (var i = 0; i < boosterPills.length; i++) ...[
              boosterPills[i],
              if (i < boosterPills.length - 1) const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }
}

class _MicroPillButton extends StatelessWidget {
  const _MicroPillButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.spriteKey,
    this.tone = TactileTone.slate,
    this.highlighted = false,
    this.enabled = true,
    this.tall = false,
  });

  final GleamGlyph glyph;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final String? spriteKey;
  final TactileTone tone;
  final bool highlighted;
  final bool enabled;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? accentColor : Colors.white24;
    return TactileButton(
      onPressed: enabled ? onTap : null,
      tone: tone,
      height: tall ? 38 : 33,
      radius: tall ? 14 : 11,
      lipHeight: tall ? 3.5 : 3.0,
      enabled: enabled,
      padding: EdgeInsets.symmetric(horizontal: tall ? 10 : 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          spriteKey != null
              ? GleamSpriteIcon(
                  spriteKey: spriteKey!,
                  fallbackGlyph: glyph,
                  size: tall ? 21 : 17,
                  fallbackColor: effectiveColor,
                )
              : GleamVectorIcon(
                  glyph,
                  size: tall ? 17 : 14,
                  color: enabled ? Colors.white : Colors.white38,
                ),
          const SizedBox(width: 5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: GleamStrokeText(
                label,
                fontSize: tall ? 12 : 11,
                strokeWidth: 2.2,
                maxLines: 1,
                fillColor: enabled ? Colors.white : Colors.white38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
