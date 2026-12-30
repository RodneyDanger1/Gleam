import 'package:material_ui/material_ui.dart';

import '../../../../../domain/engine/game_controller.dart';
import '../../../../../domain/models/game_mode.dart';
import '../../../../../domain/models/meta_progression.dart';
import '../../../../core/gleam_brand_widgets.dart';
import '../../../../core/tactile_ui.dart';
import '../../../../core/theme.dart';
import '../../view_models/game_view_model.dart';

class GameOverModal extends StatelessWidget {
  const GameOverModal({
    super.key,
    required this.vm,
    required this.onPlayAgain,
    required this.onOpenMenu,
  });

  final GameViewModel vm;
  final VoidCallback onPlayAgain;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final engine = vm.engine;
    final best = vm.highScores[engine.mode] ?? 0;
    final stars = ModeMasteryHelper.starsFor(engine.mode, best);
    final isNewRecord = vm.isNewHighScore;
    final screenH = MediaQuery.sizeOf(context).height;
    final compactH = screenH < 460;

    final reasonTitle = switch (engine.gameOverReason) {
      GameOverReason.noMoreMoves => 'NO MORE MOVES',
      GameOverReason.timeUp => 'TIME UP!',
      GameOverReason.iceFrozen => 'FROZEN OVER!',
      GameOverReason.cursedSkulls => 'CURSE CLAIMED YOU!',
      GameOverReason.outOfMoves => 'OUT OF MOVES!',
      GameOverReason.campaignCleared => 'RUIN STAGE CLEARED!',
      null => 'RUN COMPLETE',
    };

    final (crestGlyph, crestColors, accentColor) = switch (engine.gameOverReason) {
      GameOverReason.iceFrozen => (
          GleamGlyph.snowflake,
          const [Color(0xFF80D8FF), Color(0xFF1565C0)],
          const Color(0xFF40E0FF),
        ),
      GameOverReason.cursedSkulls => (
          GleamGlyph.flame,
          const [Color(0xFFFF8A80), Color(0xFFB71C1C)],
          const Color(0xFFFF5252),
        ),
      _ => isNewRecord
          ? (
              GleamGlyph.trophy,
              const [Color(0xFFFFF59D), Color(0xFFFF8F00)],
              PrismTheme.goldAccent,
            )
          : (
              GleamGlyph.sparkles,
              const [Color(0xFFFFD54F), Color(0xFFFF6D00)],
              const Color(0xFFFFCA28),
            ),
    };

    final secondaryStatLabel = switch (engine.mode) {
      GameMode.excavation => 'Depth',
      GameMode.cardMatch => 'Hands',
      _ => 'Stage',
    };
    final secondaryStatValue = switch (engine.mode) {
      GameMode.excavation => '${engine.depthMeters}m',
      GameMode.cardMatch => '${engine.handsCompleted}',
      _ => '${engine.stage}',
    };

    return Material(
      color: Colors.black.withValues(alpha: 0.72),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: compactH ? 4 : 10,
            ),
            child: CarvedModalFrame(
              title: reasonTitle,
              subtitle: compactH
                  ? null
                  : '${engine.mode.title} • ${vm.metaState.division.name}',
              accentColor: accentColor,
              maxWidth: 400,
              maxHeight: screenH - (compactH ? 8 : 16),
              lowFx: vm.isLowFxActive,
              onClose: onOpenMenu,
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: compactH ? 14 : 18,
                  vertical: compactH ? 8 : 14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!compactH) ...[
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          ModePortalMedallion(
                            mode: engine.mode,
                            size: 56,
                            skin: vm.activeSkin,
                          ),
                          Positioned(
                            right: -6,
                            bottom: -4,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: crestColors),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  width: 1.2,
                                ),
                              ),
                              child: GleamVectorIcon(
                                crestGlyph,
                                color: Colors.white,
                                size: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var s = 0; s < 3; s++)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: GleamVectorIcon(
                                s < stars
                                    ? GleamGlyph.starFilled
                                    : GleamGlyph.starEmpty,
                                size: 15,
                                color: s < stars
                                    ? PrismTheme.goldAccent
                                    : Colors.white24,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (isNewRecord)
                      Padding(
                        padding: EdgeInsets.only(bottom: compactH ? 4 : 6),
                        child: OrnateRibbonBanner(
                          title: 'NEW HIGH SCORE!',
                          accentColor: const Color(0xFFFF6D00),
                          fontSize: compactH ? 12 : 14,
                        ),
                      ),
                    GleamStrokeText(
                      '${engine.score}',
                      fontSize: compactH ? 26 : 38,
                      strokeWidth: compactH ? 3.0 : 4.0,
                      tabular: true,
                      gradientColors: isNewRecord
                          ? const [
                              Color(0xFFFFFFFF),
                              Color(0xFFFFF3B0),
                              PrismTheme.goldAccent,
                            ]
                          : null,
                    ),
                    SizedBox(height: compactH ? 4 : 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _StatChip(label: 'Best', value: '$best'),
                        _StatChip(
                          label: secondaryStatLabel,
                          value: secondaryStatValue,
                        ),
                      ],
                    ),
                    SizedBox(height: compactH ? 4 : 7),
                    Wrap(
                      key: const Key('game_over_rewards_strip'),
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _RewardBadgeChip(
                          spriteKey: 'crown',
                          glyph: GleamGlyph.trophy,
                          label: '+${vm.runLpEarned} LP',
                          color: const Color(0xFF80D8FF),
                        ),
                        _RewardBadgeChip(
                          spriteKey: 'quests',
                          glyph: GleamGlyph.sparkles,
                          label: '+${vm.runXpEarned} XP',
                          color: PrismTheme.goldAccent,
                        ),
                        _RewardBadgeChip(
                          spriteKey: 'shard',
                          glyph: GleamGlyph.sparkles,
                          label: '+${vm.runShardsEarned}✦',
                          color: const Color(0xFFEA80FC),
                        ),
                      ],
                    ),
                    if (!compactH)
                      if ((_buildNearMissHint(engine.score, best, isNewRecord) ??
                              _buildNextBestHook(vm.metaState))
                          case final hint?) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: PrismTheme.insetCard(
                            radius: 10,
                            borderColor: PrismTheme.cyanGlow,
                            borderOpacity: 0.48,
                          ),
                          child: Text(
                            hint,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9BE7FF),
                            ),
                          ),
                        ),
                      ],
                    SizedBox(height: compactH ? 6 : 10),
                    Row(
                      children: [
                        Expanded(
                          child: TactileButton(
                            key: const Key('second_wind_ad_btn'),
                            tone: TactileTone.amethyst,
                            height: compactH ? 34 : 40,
                            radius: 12,
                            lipHeight: compactH ? 3.5 : 4.5,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: () =>
                                vm.continueWithSecondWind(useAd: true),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GleamStrokeText(
                                vm.metaState.vipAdFree
                                    ? 'Second Wind (VIP)'
                                    : 'Second Wind (Ad)',
                                fontSize: 11.5,
                                strokeWidth: 2.2,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TactileButton(
                            key: const Key('second_wind_shards_btn'),
                            tone: TactileTone.sapphire,
                            height: compactH ? 34 : 40,
                            radius: 12,
                            lipHeight: compactH ? 3.5 : 4.5,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            enabled: vm.metaState.shards >=
                                GameViewModel.secondWindShardCost,
                            onPressed: vm.metaState.shards >=
                                    GameViewModel.secondWindShardCost
                                ? () => vm.continueWithSecondWind(useAd: false)
                                : null,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GleamStrokeText(
                                engine.gameOverReason ==
                                        GameOverReason.outOfMoves
                                    ? '+5 Moves (${GameViewModel.secondWindShardCost}✦)'
                                    : 'Revive ${GameViewModel.secondWindShardCost}✦',
                                fontSize: 11.5,
                                strokeWidth: 2.2,
                                maxLines: 1,
                                fillColor: vm.metaState.shards >=
                                        GameViewModel.secondWindShardCost
                                    ? Colors.white
                                    : Colors.white54,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (engine.isCampaignStage &&
                        vm.lostStreakCount > 0 &&
                        !engine.stageJustCompleted) ...[
                      SizedBox(height: compactH ? 6 : 8),
                      TactileButton(
                        key: const Key('streak_rescue_btn'),
                        tone: vm.metaState.shards >=
                                GameViewModel.streakRescueShardCost
                            ? TactileTone.royalGold
                            : TactileTone.slate,
                        height: compactH ? 34 : 38,
                        radius: 12,
                        lipHeight: 3.5,
                        enabled: vm.metaState.shards >=
                            GameViewModel.streakRescueShardCost,
                        onPressed: vm.metaState.shards >=
                                GameViewModel.streakRescueShardCost
                            ? () async {
                                await vm.rescueCampaignStreakWithShards();
                              }
                            : null,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: GleamStrokeText(
                            'RESCUE ×${vm.lostStreakCount} STREAK (${GameViewModel.streakRescueShardCost}✦)',
                            fontSize: compactH ? 11 : 12,
                            strokeWidth: 2.2,
                            fillColor: vm.metaState.shards >=
                                    GameViewModel.streakRescueShardCost
                                ? Colors.white
                                : Colors.white54,
                          ),
                        ),
                      ),
                    ],
                    if (!compactH) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final b in BoosterType.values)
                            Builder(
                              builder: (_) {
                                final armed =
                                    vm.selectedPreRunBoosters.contains(b);
                                final count = vm.metaState.boosterCount(b);
                                return InkWell(
                                  key: Key('gameover_prerun_${b.name}'),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: count > 0 || armed
                                      ? () => vm.togglePreRunBooster(b)
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color: armed
                                          ? const Color(0xFF00E676)
                                              .withValues(alpha: 0.24)
                                          : const Color(0xAA0C1324),
                                      border: Border.all(
                                        color: armed
                                            ? const Color(0xFF69F0AE)
                                            : Colors.white24,
                                      ),
                                    ),
                                    child: Text(
                                      '${b.shortLabel} ($count)${armed ? ' ✓' : ''}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: armed
                                            ? const Color(0xFF69F0AE)
                                            : (count > 0
                                                ? Colors.white
                                                : Colors.white38),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                    SizedBox(height: compactH ? 6 : 9),
                    Row(
                      children: [
                        Expanded(
                          child: TactileButton(
                            tone: TactileTone.slate,
                            height: compactH ? 36 : 44,
                            radius: 14,
                            lipHeight: compactH ? 3.5 : 5,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            onPressed: onOpenMenu,
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GleamStrokeText(
                                'Modes',
                                fontSize: 13.5,
                                strokeWidth: 2.5,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TactileButton(
                            tone: TactileTone.emerald,
                            height: compactH ? 36 : 44,
                            radius: 14,
                            lipHeight: compactH ? 3.5 : 5,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            onPressed: onPlayAgain,
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GleamStrokeText(
                                'Play Again',
                                fontSize: 14,
                                strokeWidth: 2.6,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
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

  String? _buildNextBestHook(MetaState meta) {
    if (meta.piggyBankCoins >= MetaState.piggyBankCoinCap) {
      return 'Piggy Bank FULL (${meta.piggyBankCoins} Coins • ${meta.piggyBankShards}✦) — crack it open in Gleam Hub!';
    }
    for (final m in PrizeDropMilestone.catalog) {
      if (m.stage >= meta.prizeDropClaimedStage &&
          meta.prizeDropTokens >= m.tokensRequired) {
        return 'Prize Drop "${m.title}" ready to claim in Gleam Hub!';
      }
    }
    if (meta.expedition.ruinCoins >= 900) {
      return '${meta.expedition.ruinCoins} Ruin Coins ready — buy a Holo Sticker Pack or build a Landmark!';
    }
    if (meta.expedition.dice >= 5) {
      return '${meta.expedition.dice} Expedition Dice ready — roll the Ruins Board for loot!';
    }
    return null;
  }

  String? _buildNearMissHint(int score, int best, bool isNewRecord) {
    if (!isNewRecord && best > 0 && score > 0) {
      final gap = best - score;
      if (gap > 0 && gap <= 450) {
        return 'So close! Only $gap pts shy of a new Best!';
      }
    }
    final div = vm.metaState.division;
    final nextDiv = LeagueDivision.nextAfter(div);
    if (nextDiv != null) {
      final lpGain = (score ~/ 150) < 10 ? 10 : (score ~/ 150);
      final gapLp = nextDiv.minPoints - (vm.metaState.leaguePoints + lpGain);
      if (gapLp > 0 && gapLp <= 120) {
        return 'Only $gapLp LP away from ${nextDiv.name}!';
      }
    }
    for (final m in vm.metaState.missions) {
      if (!m.claimed && !m.isComplete && m.ratio >= 0.6) {
        return 'Almost there: "${m.title}" (${m.progress}/${m.target})!';
      }
    }
    return null;
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: PrismTheme.insetCard(
        radius: 12,
        borderColor: PrismTheme.goldAccent,
        borderOpacity: 0.35,
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          fontFeatures: [FontFeature.tabularFigures()],
          color: Color(0xFFFFECB3),
        ),
      ),
    );
  }
}

class _RewardBadgeChip extends StatelessWidget {
  const _RewardBadgeChip({
    required this.spriteKey,
    required this.glyph,
    required this.label,
    required this.color,
  });

  final String spriteKey;
  final GleamGlyph glyph;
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GleamSpriteIcon(
            spriteKey: spriteKey,
            fallbackGlyph: glyph,
            size: 14,
            fallbackColor: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
