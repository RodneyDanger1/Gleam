import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../data/services/play_store_services.dart';
import '../../../domain/models/gem_type.dart';
import '../../../domain/models/meta_progression.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';
import '../../core/visual_assets.dart';
import '../game/view_models/game_view_model.dart';
import '../game/views/painters/gem_painter.dart';

/// Tabbed Gleam Hub modal for Daily Rewards, Missions, Daily Challenge,
/// Lucky Prism Wheel, Competitive Leagues, Skins, Themes, Boosters & Store.
class VaultQuestsSheet extends StatefulWidget {
  const VaultQuestsSheet({
    super.key,
    required this.vm,
    required this.onClose,
    this.initialTab = 0,
  });

  final GameViewModel vm;
  final VoidCallback onClose;
  final int initialTab;

  @override
  State<VaultQuestsSheet> createState() => _VaultQuestsSheetState();
}

class _VaultQuestsSheetState extends State<VaultQuestsSheet>
    with SingleTickerProviderStateMixin {
  late int _tabIndex;
  int _atelierAxis = 2;
  int _piggyTaps = 0;
  late final AnimationController _wheelCtrl;
  String? _statusBanner;
  double _wheelAngle = 0.0;
  double _wheelStartAngle = 0.0;
  double _wheelTargetAngle = 0.0;

  GameViewModel get vm => widget.vm;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
    _wheelCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..addListener(() {
        if (!mounted) return;
        final curved = Curves.easeOutCubic.transform(_wheelCtrl.value);
        setState(() {
          _wheelAngle = _wheelStartAngle +
              (_wheelTargetAngle - _wheelStartAngle) * curved;
        });
      });
  }

  @override
  void dispose() {
    _wheelCtrl.dispose();
    super.dispose();
  }

  void _showStatus(String msg) {
    if (!mounted) return;
    setState(() {
      _statusBanner = msg;
    });
  }

  void _triggerWheelSpinAnimation() {
    _wheelStartAngle = _wheelAngle % (2 * pi);
    _wheelTargetAngle = _wheelStartAngle + 4 * pi + 0.95;
    _wheelCtrl.forward(from: 0.0);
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
        key: const Key('gleam_hub_modal'),
        color: Colors.black.withValues(alpha: 0.76),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: ListenableBuilder(
                listenable: vm,
                builder: (context, _) {
                  final meta = vm.metaState;
                  return CarvedModalFrame(
                    title: 'GLEAM HUB',
                    subtitle: '${meta.rankTitle} • ${meta.division.name}',
                    accentColor: meta.equippedTheme.filigreeColor,
                    leading: const GleamBrandEmblem(size: 36),
                    trailingPill: JewelResourcePill(
                      iconSpriteKey: 'shard',
                      fallbackGlyph: GleamGlyph.sparkles,
                      value: '${meta.shards}',
                      countValue: meta.shards,
                      accentColor: PrismTheme.cyanGlow,
                      compact: true,
                    ),
                    maxWidth: 472,
                    maxHeight: screenH - 20 < 680 ? screenH - 20 : 680,
                    lowFx: vm.isLowFxActive,
                    onClose: widget.onClose,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                          child: TactileTabBar(
                            labels: const [
                              'Play Hub',
                              'Leagues',
                              'Vault & Shop',
                            ],
                            selectedIndex: _tabIndex,
                            onSelect: (i) => setState(() => _tabIndex = i),
                          ),
                        ),
                        if (_statusBanner != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: LinearGradient(
                                colors: [
                                  PrismTheme.cyanGlow.withValues(alpha: 0.22),
                                  PrismTheme.goldAccent.withValues(alpha: 0.14),
                                ],
                              ),
                              border: Border.all(
                                color: PrismTheme.cyanGlow
                                    .withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              _statusBanner!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFB2F5FF),
                              ),
                            ),
                          ),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                            child: switch (_tabIndex) {
                              0 => _buildPlayHubTab(meta),
                              1 => _buildLeaguesTab(meta),
                              _ => _buildVaultShopTab(meta),
                            },
                          ),
                        ),
                      ],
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

  Widget _buildPlayHubTab(MetaState meta) {
    final canDaily = meta.canClaimDailyReward();
    final canSpin = meta.canFreeSpin();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Daily Streak Gift Pedestals
        _SectionCard(
          title: 'DAILY REWARD STREAK (DAY ${meta.currentStreak}/7)',
          accent: PrismTheme.goldAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var d = 0; d < 7; d++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: d < meta.currentStreak
                                ? const [Color(0xFF1B5E20), Color(0xFF0A2E12)]
                                : (d == meta.currentStreak && canDaily
                                    ? const [
                                        Color(0xFF4E3400),
                                        Color(0xFF281800),
                                      ]
                                    : const [
                                        Color(0xFF17203A),
                                        Color(0xFF0A1020),
                                      ]),
                          ),
                          border: Border.all(
                            color: d == meta.currentStreak && canDaily
                                ? PrismTheme.goldAccent
                                : (d < meta.currentStreak
                                    ? const Color(0xFF00E676)
                                        .withValues(alpha: 0.65)
                                    : Colors.white12),
                            width: d == meta.currentStreak && canDaily ? 1.6 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'D${d + 1}',
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white60,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${MetaState.dailyStreakShards[d]}✦',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFFD54F),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      tone: canDaily ? TactileTone.royalGold : TactileTone.slate,
                      height: 40,
                      radius: 13,
                      lipHeight: 4,
                      enabled: canDaily,
                      onPressed: canDaily
                          ? () async {
                              final r = await vm.claimDailyStreak();
                              _showStatus('Claimed +$r ✦ Daily Streak Shards!');
                            }
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          canDaily ? 'Claim Today’s Bonus' : 'Claimed Today',
                          fontSize: 12.5,
                          strokeWidth: 2.4,
                          strokeColor: canDaily
                              ? const Color(0xFF3E2200)
                              : const Color(0xFF0A0E20),
                          fillColor: canDaily ? Colors.white : Colors.white54,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                      border: Border.all(
                        color: const Color(0xFF00E5FF).withValues(alpha: 0.52),
                      ),
                    ),
                    child: Text(
                      '🛡 ${meta.streakFreezeCount}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF80D8FF),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2. Daily Challenge Card + Animated Lucky Prism Wheel Row
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _SectionCard(
                title: 'DAILY CHALLENGE',
                accent: const Color(0xFFFFAB40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Best Today: ${meta.dailyChallengeBestScore}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Fixed global seed • 60s Blitz',
                      style: TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                    const SizedBox(height: 14),
                    TactileButton(
                      tone: TactileTone.emerald,
                      height: 38,
                      radius: 12,
                      lipHeight: 4,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      onPressed: () {
                        vm.startDailyChallenge();
                        widget.onClose();
                      },
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          'Play Daily Run',
                          fontSize: 12,
                          strokeWidth: 2.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SectionCard(
                title: 'LUCKY PRISM WHEEL',
                accent: const Color(0xFFEA80FC),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 44,
                      child: Center(
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: CustomPaint(
                            painter: _LuckyWheelPainter(angle: _wheelAngle),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    TactileProgressBar(
                      value: meta.spinChargeRatio,
                      height: 7,
                      colors: const [Color(0xFFEA80FC), Color(0xFF7C4DFF)],
                      borderColor: const Color(0xFFEA80FC),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta.pendingBonusSpins > 0
                          ? '${meta.pendingBonusSpins} Bonus Spin Ready!'
                          : 'Charge ${meta.spinCharge}% to Spin',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEA80FC),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TactileButton(
                      tone: TactileTone.amethyst,
                      height: 38,
                      radius: 12,
                      lipHeight: 4,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      onPressed: () async {
                        _triggerWheelSpinAnimation();
                        final reward =
                            await vm.spinLuckyWheel(useAd: !canSpin);
                        if (reward != null) {
                          _showStatus('Prism Wheel won: ${reward.label}!');
                        }
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          meta.pendingBonusSpins > 0
                              ? 'Bonus Spin Ready!'
                              : (canSpin
                                  ? 'Free Daily Spin'
                                  : (meta.vipAdFree
                                      ? 'VIP Bonus Spin'
                                      : 'Bonus Spin (Ad)')),
                          fontSize: 11.5,
                          strokeWidth: 2.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 2b. Prize Drop Peg Plinko & Landmark Rush Live-Ops
        _SectionCard(
          title: 'PRIZE DROP PEG PLINKO (${meta.prizeDropTokens} TOKENS)',
          accent: const Color(0xFFFF80AB),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Collect Tokens on the Board or Drop Pegs for Coins & Shards!',
                    style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                  ),
                  if (meta.isLandmarkRushActive())
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: const Color(0xFFFF6D00),
                      ),
                      child: const Text(
                        'LANDMARK RUSH -25% ACTIVE',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 102,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: PrizeDropMilestone.catalog.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final m = PrizeDropMilestone.catalog[idx];
                    final claimed = meta.prizeDropClaimedStage > m.stage;
                    final ready = !claimed &&
                        meta.prizeDropClaimedStage <= m.stage &&
                        meta.prizeDropTokens >= m.tokensRequired;
                    return Container(
                      width: 144,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: claimed
                            ? const Color(0x3300E676)
                            : (ready
                                ? const Color(0x33FF80AB)
                                : const Color(0x990A1022)),
                        border: Border.all(
                          color: claimed
                              ? const Color(0xFF69F0AE)
                              : (ready
                                  ? const Color(0xFFFF80AB)
                                  : Colors.white12),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${m.tokensRequired} Tokens • ${m.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '+${m.rewardCoins}c • +${m.rewardShards}✦ • +${m.rewardDice}d',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFFD54F),
                            ),
                          ),
                          const Spacer(),
                          TactileButton(
                            key: Key('prize_drop_claim_${m.stage}'),
                            tone: ready
                                ? TactileTone.emerald
                                : TactileTone.slate,
                            height: 28,
                            radius: 9,
                            lipHeight: 2.5,
                            enabled: ready,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: ready
                                ? () {
                                    if (vm.claimPrizeDropStage(m.stage)) {
                                      _showStatus(
                                        'Prize Drop "${m.title}": +${m.rewardCoins} Coins & +${m.rewardDice} Dice!',
                                      );
                                    }
                                  }
                                : null,
                            child: Text(
                              claimed
                                  ? 'Claimed'
                                  : (ready
                                      ? 'Claim Reward'
                                      : '${min(meta.prizeDropTokens, m.tokensRequired)}/${m.tokensRequired}'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: ready ? Colors.white : Colors.white54,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              TactileButton(
                key: const Key('prize_drop_peg_btn'),
                tone: meta.shards >= 20
                    ? TactileTone.amethyst
                    : TactileTone.slate,
                height: 36,
                radius: 12,
                lipHeight: 3.5,
                enabled: meta.shards >= 20,
                onPressed: meta.shards >= 20
                    ? () {
                        final res = vm.spinPrizeDropPeg();
                        if (res != null) {
                          _showStatus(
                            'Peg Drop: +${res.tokensAdded} Tokens, +${res.coinsAdded} Coins, +${res.shardsAdded}✦!',
                          );
                        }
                      }
                    : null,
                child: GleamStrokeText(
                  'DROP PEG PLINKO (20✦)',
                  fontSize: 11.5,
                  strokeWidth: 2.2,
                  fillColor: meta.shards >= 20 ? Colors.white : Colors.white54,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 3. Daily Missions
        _SectionCard(
          title: 'DAILY MISSIONS',
          accent: PrismTheme.cyanGlow,
          child: Column(
            children: [
              for (final m in meta.missions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const GleamSpriteIcon(
                        spriteKey: 'quests',
                        fallbackGlyph: GleamGlyph.sparkles,
                        size: 22,
                        fallbackColor: Color(0xFFFFD54F),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.title,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            TactileProgressBar(
                              value: m.ratio,
                              height: 7,
                              colors: const [
                                Color(0xFF40E0FF),
                                Color(0xFF2979FF),
                              ],
                              borderColor: const Color(0xFF40E0FF),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${min(m.progress, m.target)}/${m.target} • +${m.rewardShards}✦',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 78,
                        child: TactileButton(
                          tone: (m.isComplete && !m.claimed)
                              ? TactileTone.emerald
                              : TactileTone.slate,
                          height: 34,
                          radius: 10,
                          lipHeight: 3.5,
                          enabled: m.isComplete && !m.claimed,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          onPressed: (m.isComplete && !m.claimed)
                              ? () async {
                                  final r = await vm.claimMission(m.id);
                                  _showStatus('Mission reward: +$r ✦!');
                                }
                              : null,
                          child: GleamStrokeText(
                            m.claimed
                                ? 'Done'
                                : (m.isComplete
                                    ? 'Claim'
                                    : '${m.rewardShards}✦'),
                            fontSize: 11.5,
                            strokeWidth: 2.0,
                            fillColor: (m.isComplete && !m.claimed)
                                ? Colors.white
                                : Colors.white54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 4. Season Journey Milestones (Free + Royal Pass Tracks)
        _SectionCard(
          title: 'SEASON JOURNEY (LV.${meta.level})',
          accent: PrismTheme.goldAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      meta.royalPassOwned
                          ? 'ROYAL PASS ACTIVE — Dual Bonus Chests Unlocked!'
                          : 'Royal Pass doubles Season Shards & Dice per tier.',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: meta.royalPassOwned
                            ? const Color(0xFF69F0AE)
                            : const Color(0xFFFFF59D),
                      ),
                    ),
                  ),
                  if (!meta.royalPassOwned) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 104,
                      child: TactileButton(
                        key: const Key('royal_pass_unlock_btn'),
                        tone: TactileTone.royalGold,
                        height: 28,
                        radius: 9,
                        lipHeight: 2.5,
                        onPressed: () async {
                          final pass = StoreProductItem.catalog
                              .firstWhere((e) => e.grantsRoyalPass);
                          final out = await vm.purchaseStoreProduct(pass);
                          _showStatus(out.message);
                        },
                        child: const GleamStrokeText(
                          'Royal Pass',
                          fontSize: 10.5,
                          strokeWidth: 2.0,
                          strokeColor: Color(0xFF3E2200),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 168,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: SeasonRewardTier.catalog.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final tier = SeasonRewardTier.catalog[idx];
                    final claimed =
                        meta.claimedSeasonTiers.contains(tier.levelRequired);
                    final unlocked = meta.level >= tier.levelRequired;
                    final royalClaimed =
                        meta.claimedRoyalTiers.contains(tier.levelRequired);
                    final royalReady =
                        meta.royalPassOwned && unlocked && !royalClaimed;
                    final extras = <String>[
                      '+${tier.rewardShards}✦',
                      if (tier.boosterReward != null)
                        '+1 ${tier.boosterReward!.shortLabel}',
                      if (tier.bonusSpinReward > 0)
                        '+${tier.bonusSpinReward} Spin',
                      if (tier.streakFreezeReward > 0)
                        '+${tier.streakFreezeReward} Freeze',
                    ].join(' • ');

                    return Container(
                      width: 148,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: unlocked && !claimed
                              ? const [Color(0xFF1F3868), Color(0xFF0E1B3B)]
                              : (claimed
                                  ? const [Color(0xFF123B24), Color(0xFF0A1D12)]
                                  : const [
                                      Color(0xFF141B30),
                                      Color(0xFF0A0E1B),
                                    ]),
                        ),
                        border: Border.all(
                          color: unlocked && !claimed
                              ? PrismTheme.goldAccent
                              : (claimed
                                  ? const Color(0xFF00E676)
                                      .withValues(alpha: 0.55)
                                  : Colors.white12),
                          width: unlocked && !claimed ? 1.6 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(7),
                                  color: unlocked
                                      ? PrismTheme.goldAccent
                                          .withValues(alpha: 0.2)
                                      : Colors.white10,
                                ),
                                child: Text(
                                  'Lv.${tier.levelRequired}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: unlocked
                                        ? PrismTheme.goldAccent
                                        : Colors.white54,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              GleamVectorIcon(
                                claimed
                                    ? GleamGlyph.starFilled
                                    : (unlocked
                                        ? GleamGlyph.gift
                                        : GleamGlyph.trophy),
                                size: 13,
                                color: claimed
                                    ? const Color(0xFF69F0AE)
                                    : (unlocked
                                        ? const Color(0xFFFFD54F)
                                        : Colors.white38),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            tier.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            extras,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFFD54F),
                            ),
                          ),
                          const Spacer(),
                          TactileButton(
                            key: Key('season_claim_${tier.levelRequired}'),
                            tone: unlocked && !claimed
                                ? TactileTone.emerald
                                : TactileTone.slate,
                            height: 29,
                            radius: 9,
                            lipHeight: 2.5,
                            enabled: unlocked && !claimed,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: unlocked && !claimed
                                ? () async {
                                    final r = await vm
                                        .claimSeasonTier(tier.levelRequired);
                                    if (r > 0) {
                                      _showStatus(
                                        'Season Tier Lv.${tier.levelRequired}: +$r ✦!',
                                      );
                                    }
                                  }
                                : null,
                            child: GleamStrokeText(
                              claimed
                                  ? 'Free ✓'
                                  : (unlocked
                                      ? 'Claim Free'
                                      : 'Lv.${tier.levelRequired}'),
                              fontSize: 10.5,
                              strokeWidth: 2.0,
                              fillColor: unlocked && !claimed
                                  ? Colors.white
                                  : Colors.white54,
                            ),
                          ),
                          const SizedBox(height: 4),
                          TactileButton(
                            key: Key('royal_claim_${tier.levelRequired}'),
                            tone: royalReady
                                ? TactileTone.royalGold
                                : TactileTone.slate,
                            height: 27,
                            radius: 9,
                            lipHeight: 2.0,
                            enabled: royalReady,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: royalReady
                                ? () async {
                                    final r = await vm
                                        .claimRoyalPassTier(tier.levelRequired);
                                    if (r > 0) {
                                      _showStatus(
                                        'Royal Tier Lv.${tier.levelRequired}: +$r ✦!',
                                      );
                                    }
                                  }
                                : null,
                            child: GleamStrokeText(
                              royalClaimed
                                  ? 'Royal ✓'
                                  : (meta.royalPassOwned
                                      ? 'Royal Claim'
                                      : 'Royal Lock'),
                              fontSize: 10,
                              strokeWidth: 1.8,
                              fillColor: royalReady
                                  ? Colors.white
                                  : Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLeaguesTab(MetaState meta) {
    final div = meta.division;
    final nextDiv = LeagueDivision.nextAfter(div);
    final rivals = meta.buildLeagueRivals();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionCard(
          title: 'PLAYER MASTERY & DIVISION',
          accent: div.accentColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const GleamSpriteIcon(
                    spriteKey: 'crown',
                    fallbackGlyph: GleamGlyph.crown,
                    size: 24,
                    fallbackColor: PrismTheme.goldAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lv.${meta.level} • ${meta.rankTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: div.accentColor.withValues(alpha: 0.22),
                        border: Border.all(color: div.accentColor),
                      ),
                      child: Text(
                        div.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: div.accentColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TactileProgressBar(
                value: meta.levelProgress,
                height: 8,
                colors: [div.accentColor, PrismTheme.goldAccent],
                borderColor: div.accentColor,
              ),
              const SizedBox(height: 6),
              Text(
                nextDiv == null
                    ? 'Top Legend Tier Reached (${meta.leaguePoints} LP)'
                    : '${meta.leaguePoints} LP • ${nextDiv.minPoints - meta.leaguePoints} LP to ${nextDiv.name}',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      tone: TactileTone.sapphire,
                      height: 36,
                      radius: 11,
                      lipHeight: 3.5,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      onPressed: () async {
                        final ok = await vm.openPlayGamesLeaderboards();
                        if (!ok) {
                          _showStatus(
                            'Google Play Games unavailable offline — local league active.',
                          );
                        }
                      },
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GleamVectorIcon(
                              GleamGlyph.trophy,
                              size: 15,
                              color: Colors.white,
                            ),
                            SizedBox(width: 5),
                            GleamStrokeText(
                              'Play Leaderboards',
                              fontSize: 11.5,
                              strokeWidth: 2.0,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactileButton(
                      tone: TactileTone.royalGold,
                      height: 36,
                      radius: 11,
                      lipHeight: 3.5,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      onPressed: () async {
                        final ok = await vm.openPlayGamesAchievements();
                        if (!ok) {
                          _showStatus(
                            'Achievements synced locally until Play Games connects.',
                          );
                        }
                      },
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GleamVectorIcon(
                              GleamGlyph.crown,
                              size: 15,
                              color: Color(0xFF3E2200),
                            ),
                            SizedBox(width: 5),
                            GleamStrokeText(
                              'Play Badges',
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
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SectionCard(
          title: 'DIVISION RIVALS STANDINGS',
          accent: PrismTheme.goldAccent,
          child: Column(
            children: [
              for (var i = 0; i < rivals.length; i++)
                _buildRivalPodiumRow(i, rivals[i]),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SectionCard(
          title: 'ACHIEVEMENTS & CAREER STATS',
          accent: PrismTheme.cyanGlow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Crystals: ${meta.stats.totalGemsCleared} • Max Chain: ${meta.stats.maxCascade}× • Stages: ${meta.stats.stagesCleared}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF80D8FF)),
              ),
              const SizedBox(height: 8),
              for (final a in AchievementDef.catalog)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.title,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '${a.description} (${min(a.statSelector(meta.stats), a.targetValue)}/${a.targetValue})',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 74,
                        child: TactileButton(
                          tone: !meta.claimedAchievements.contains(a.id) &&
                                  a.statSelector(meta.stats) >= a.targetValue
                              ? TactileTone.emerald
                              : TactileTone.slate,
                          height: 32,
                          radius: 10,
                          lipHeight: 3.0,
                          enabled: !meta.claimedAchievements.contains(a.id) &&
                              a.statSelector(meta.stats) >= a.targetValue,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          onPressed: !meta.claimedAchievements.contains(a.id) &&
                                  a.statSelector(meta.stats) >= a.targetValue
                              ? () async {
                                  final r = await vm.claimAchievement(a.id);
                                  _showStatus('Achievement claimed: +$r ✦!');
                                }
                              : null,
                          child: GleamStrokeText(
                            meta.claimedAchievements.contains(a.id)
                                ? 'Done'
                                : '+${a.rewardShards}✦',
                            fontSize: 11,
                            strokeWidth: 2.0,
                            fillColor: (!meta.claimedAchievements
                                        .contains(a.id) &&
                                    a.statSelector(meta.stats) >= a.targetValue)
                                ? Colors.white
                                : Colors.white54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRivalPodiumRow(int rankIdx, RivalEntry rival) {
    final podiumColor = switch (rankIdx) {
      0 => PrismTheme.goldAccent,
      1 => const Color(0xFFE0E6F0),
      2 => const Color(0xFFD4885C),
      _ => Colors.white38,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: rival.isPlayer
            ? LinearGradient(
                colors: [
                  PrismTheme.cyanGlow.withValues(alpha: 0.24),
                  const Color(0xCC0D1836),
                ],
              )
            : (rankIdx < 3
                ? LinearGradient(
                    colors: [
                      podiumColor.withValues(alpha: 0.14),
                      const Color(0x990A1022),
                    ],
                  )
                : null),
        color: rival.isPlayer || rankIdx < 3 ? null : Colors.black26,
        border: Border.all(
          color: rival.isPlayer
              ? PrismTheme.cyanGlow
              : (rankIdx < 3
                  ? podiumColor.withValues(alpha: 0.45)
                  : Colors.transparent),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              color: podiumColor.withValues(alpha: rankIdx < 3 ? 0.22 : 0.10),
              border: Border.all(color: podiumColor.withValues(alpha: 0.7)),
            ),
            child: Text(
              '#${rankIdx + 1}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: podiumColor,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              rival.name,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          Text(
            '${rival.points} LP',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: rival.division.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAtelierAxisRows(MetaState meta) =>
      _buildAtelierAxisRowsFor(meta, _atelierAxis);

  List<Widget> _buildAtelierAxisRowsFor(MetaState meta, int axis) {
    switch (axis) {
      case 0:
        return [
          for (final skin in GemSkinId.values)
            _CosmeticRow(
              preview: _SkinPreviewBadge(skin: skin),
              title: skin.title,
              subtitle: skin.subtitle,
              unlocked: meta.unlockedSkins.contains(skin),
              equipped: meta.equippedSkin == skin,
              trialActive: vm.trialSkin == skin,
              cost: skin.shardCost,
              onTrial: meta.unlockedSkins.contains(skin)
                  ? null
                  : () async {
                      if (await vm.activateSkinTrial(skin)) {
                        _showStatus('Trying ${skin.title} for this run!');
                      }
                    },
              trialLabel: meta.vipAdFree ? 'Try' : 'Try (Ad)',
              onTap: () async {
                if (meta.unlockedSkins.contains(skin)) {
                  vm.equipSkin(skin);
                  _showStatus('Equipped ${skin.title}!');
                } else if (await vm.buySkin(skin)) {
                  _showStatus('Unlocked & Equipped ${skin.title}!');
                } else {
                  _showStatus(
                    'Need ${skin.shardCost} ✦ to unlock ${skin.title}.',
                  );
                }
              },
            ),
        ];
      case 1:
        return [
          for (final theme in BoardThemeId.values)
            _CosmeticRow(
              preview: _ThemePreviewSwatch(theme: theme),
              title: theme.title,
              subtitle: theme.subtitle,
              unlocked: meta.unlockedThemes.contains(theme),
              equipped: meta.equippedTheme == theme,
              trialActive: vm.trialTheme == theme,
              cost: theme.shardCost,
              onTrial: meta.unlockedThemes.contains(theme)
                  ? null
                  : () async {
                      if (await vm.activateThemeTrial(theme)) {
                        _showStatus('Trying ${theme.title} for this run!');
                      }
                    },
              trialLabel: meta.vipAdFree ? 'Try' : 'Try (Ad)',
              onTap: () async {
                if (meta.unlockedThemes.contains(theme)) {
                  vm.equipTheme(theme);
                  _showStatus('Equipped ${theme.title}!');
                } else if (await vm.buyTheme(theme)) {
                  _showStatus('Unlocked & Equipped ${theme.title}!');
                } else {
                  _showStatus(
                    'Need ${theme.shardCost} ✦ for ${theme.title}.',
                  );
                }
              },
            ),
        ];
      case 2:
        return [
          for (final pawn in PawnSkinId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: const Color(0xFF0A1020),
                  border: Border.all(
                    color: pawn.glowColor.withValues(alpha: 0.72),
                  ),
                ),
                child: Center(
                  child: GleamSpriteIcon(
                    spriteKey: pawn.spriteKey,
                    isBoardProp: true,
                    fallbackGlyph: GleamGlyph.compass,
                    size: 26,
                    fallbackColor: pawn.glowColor,
                  ),
                ),
              ),
              title: pawn.title,
              subtitle: 'Ruins Expedition Token',
              unlocked: meta.unlockedPawns.contains(pawn),
              equipped: meta.equippedPawn == pawn,
              cost: pawn.shardCost,
              onTap: () async {
                if (meta.unlockedPawns.contains(pawn)) {
                  vm.equipPawn(pawn);
                  _showStatus('Equipped ${pawn.title}!');
                } else if (await vm.buyPawn(pawn)) {
                  _showStatus('Unlocked & Equipped ${pawn.title}!');
                } else {
                  _showStatus('Need ${pawn.shardCost} ✦ for ${pawn.title}.');
                }
              },
            ),
        ];
      case 3:
        return [
          for (final dice in DiceSkinId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: dice.faceTint.withValues(alpha: 0.24),
                  border: Border.all(color: dice.faceTint),
                ),
                child: Center(
                  child: GleamVectorIcon(
                    GleamGlyph.dice,
                    size: 22,
                    color: dice.faceTint,
                  ),
                ),
              ),
              title: dice.title,
              subtitle: 'Custom Twin Dice Tint',
              unlocked: meta.unlockedDiceSkins.contains(dice),
              equipped: meta.equippedDiceSkin == dice,
              cost: dice.shardCost,
              onTap: () async {
                if (meta.unlockedDiceSkins.contains(dice)) {
                  vm.equipDiceSkin(dice);
                  _showStatus('Equipped ${dice.title}!');
                } else if (await vm.buyDiceSkin(dice)) {
                  _showStatus('Unlocked & Equipped ${dice.title}!');
                } else {
                  _showStatus('Need ${dice.shardCost} ✦ for ${dice.title}.');
                }
              },
            ),
        ];
      case 4:
        return [
          for (final vfx in VfxThemeId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: const Color(0xFF141E3B),
                  border: Border.all(
                    color: PrismTheme.cyanGlow.withValues(alpha: 0.6),
                  ),
                ),
                child: const Center(
                  child: GleamVectorIcon(
                    GleamGlyph.sparkles,
                    size: 20,
                    color: PrismTheme.cyanGlow,
                  ),
                ),
              ),
              title: vfx.title,
              subtitle: 'Cascade Shatter Particle Set',
              unlocked: meta.unlockedVfxThemes.contains(vfx),
              equipped: meta.equippedVfxTheme == vfx,
              cost: vfx.shardCost,
              onTap: () async {
                if (meta.unlockedVfxThemes.contains(vfx)) {
                  vm.equipVfxTheme(vfx);
                  _showStatus('Equipped ${vfx.title}!');
                } else if (await vm.buyVfxTheme(vfx)) {
                  _showStatus('Unlocked & Equipped ${vfx.title}!');
                } else {
                  _showStatus('Need ${vfx.shardCost} ✦ for ${vfx.title}.');
                }
              },
            ),
        ];
      default:
        return [
          for (final avatar in AvatarId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: const Color(0xFF0A1020),
                  border: Border.all(
                    color: PrismTheme.goldAccent.withValues(alpha: 0.6),
                  ),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: VisualAssets.instance.readyNotifier,
                  builder: (_, _, _) {
                    final img =
                        VisualAssets.instance.resolveAny(avatar.spriteKey);
                    if (img != null) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: RawImage(image: img, fit: BoxFit.cover),
                      );
                    }
                    return const Center(
                      child: GleamVectorIcon(
                        GleamGlyph.crown,
                        size: 20,
                        color: PrismTheme.goldAccent,
                      ),
                    );
                  },
                ),
              ),
              title: avatar.title,
              subtitle: 'Explorer Avatar Crest',
              unlocked: meta.unlockedAvatars.contains(avatar),
              equipped: meta.equippedAvatar == avatar,
              cost: avatar.shardCost,
              onTap: () async {
                if (meta.unlockedAvatars.contains(avatar)) {
                  vm.equipAvatar(avatar);
                  _showStatus('Equipped ${avatar.title}!');
                } else if (await vm.buyAvatar(avatar)) {
                  _showStatus('Unlocked & Equipped ${avatar.title}!');
                } else {
                  _showStatus('Need ${avatar.shardCost} ✦ for ${avatar.title}.');
                }
              },
            ),
          for (final t in PlayerTitleId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: const Color(0xFF1A1436),
                  border: Border.all(
                    color: const Color(0xFFEA80FC).withValues(alpha: 0.65),
                  ),
                ),
                child: const Center(
                  child: GleamVectorIcon(
                    GleamGlyph.crown,
                    size: 20,
                    color: PrismTheme.goldAccent,
                  ),
                ),
              ),
              title: t.title,
              subtitle: 'Profile Rank Title',
              unlocked: meta.unlockedTitles.contains(t),
              equipped: meta.equippedTitle == t,
              cost: t.shardCost,
              onTap: () async {
                if (meta.unlockedTitles.contains(t)) {
                  vm.equipTitle(t);
                  _showStatus('Equipped title "${t.title}"!');
                } else if (await vm.buyTitle(t)) {
                  _showStatus('Unlocked title "${t.title}"!');
                } else {
                  _showStatus('Need ${t.shardCost} ✦ for "${t.title}".');
                }
              },
            ),
          for (final bd in SanctuaryBackdropId.values)
            _CosmeticRow(
              preview: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: const Color(0xFF0E1D38),
                  border: Border.all(
                    color: PrismTheme.cyanGlow.withValues(alpha: 0.55),
                  ),
                ),
                child: const Center(
                  child: GleamVectorIcon(
                    GleamGlyph.globe,
                    size: 22,
                    color: PrismTheme.cyanGlow,
                  ),
                ),
              ),
              title: bd.title,
              subtitle: 'Sanctuary Scenic Vista',
              unlocked: meta.unlockedBackdrops.contains(bd),
              equipped: meta.equippedBackdrop == bd,
              cost: bd.shardCost,
              onTap: () async {
                if (meta.unlockedBackdrops.contains(bd)) {
                  vm.equipBackdrop(bd);
                  _showStatus('Equipped ${bd.title}!');
                } else if (await vm.buyBackdrop(bd)) {
                  _showStatus('Unlocked & Equipped ${bd.title}!');
                } else {
                  _showStatus('Need ${bd.shardCost} ✦ for ${bd.title}.');
                }
              },
            ),
        ];
    }
  }

  Widget _buildVaultShopTab(MetaState meta) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Free Shards + Boosters
        _SectionCard(
          title: 'CRYSTAL BOOSTERS & FREE SHARDS',
          accent: PrismTheme.cyanGlow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TactileButton(
                key: const Key('vault_free_shards_btn'),
                tone: TactileTone.emerald,
                height: 42,
                radius: 14,
                lipHeight: 4.5,
                onPressed: () async {
                  final r = await vm.claimVaultFreeShards();
                  if (r > 0) _showStatus('Received +$r Free ✦ Shards!');
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GleamSpriteIcon(
                      spriteKey: 'shard',
                      fallbackGlyph: GleamGlyph.playArrow,
                      size: 20,
                      fallbackColor: Colors.white,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: GleamStrokeText(
                          meta.vipAdFree
                              ? 'Collect +25 VIP Shards'
                              : 'Free +25 Shards (Rewarded Ad)',
                          fontSize: 12.5,
                          strokeWidth: 2.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  for (final b in BoosterType.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: TactileButton(
                          tone: switch (b) {
                            BoosterType.hammer => TactileTone.crimson,
                            BoosterType.shuffle => TactileTone.sapphire,
                            BoosterType.novaWand => TactileTone.amethyst,
                          },
                          height: 48,
                          radius: 12,
                          lipHeight: 3.5,
                          enabled: meta.shards >= b.shardCost,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          onPressed: meta.shards >= b.shardCost
                              ? () async {
                                  if (await vm.buyBooster(b)) {
                                    _showStatus('Bought +1 ${b.title}!');
                                  }
                                }
                              : null,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (b == BoosterType.hammer) ...[
                                    const GleamSpriteIcon(
                                      spriteKey: 'hammer',
                                      fallbackGlyph: GleamGlyph.hammer,
                                      size: 14,
                                      fallbackColor: Colors.white,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Flexible(
                                    child: Text(
                                      '${b.shortLabel} (${meta.boosterCount(b)})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${b.shardCost} ✦',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFFFD54F),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2. 6-Axis Live Sanctuary Atelier
        _SectionCard(
          title: '6-AXIS SANCTUARY ATELIER',
          accent: PrismTheme.goldAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Live 3x3 Diorama Stage + Cosmetic Set Resonance Badge
              Container(
                padding: const EdgeInsets.all(10),
                decoration: PrismTheme.insetCard(
                  radius: 14,
                  borderColor: vm.activeTheme.filigreeColor,
                  borderOpacity: 0.65,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: vm.activeTheme.frameGradient,
                        ),
                        border: Border.all(
                          color: vm.activeTheme.filigreeColor,
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: CustomPaint(
                          painter: _AtelierStagePainter(
                            skin: vm.activeSkin,
                            theme: vm.activeTheme,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vm.activeTitle.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${vm.activeSkin.title} • ${vm.activeTheme.title}\n${vm.activePawn.title} • ${vm.activeDiceSkin.title}\n${vm.activeVfx.title} • ${vm.activeBackdrop.title}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: Colors.white70,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: meta.hasCosmeticResonance
                                  ? const Color(0x33FFD54F)
                                  : Colors.white10,
                              border: Border.all(
                                color: meta.hasCosmeticResonance
                                    ? PrismTheme.goldAccent
                                    : Colors.white24,
                              ),
                            ),
                            child: Text(
                              meta.hasCosmeticResonance
                                  ? 'Set Resonance Active • Cosmetic Only'
                                  : 'Equip Non-Default Set for Resonance',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: meta.hasCosmeticResonance
                                    ? PrismTheme.goldAccent
                                    : Colors.white54,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      (0, 'Gems'),
                      (1, 'Boards'),
                      (2, 'Pawns'),
                      (3, 'Dice'),
                      (4, 'VFX'),
                      (5, 'Identity'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: Key('atelier_axis_${entry.$1}'),
                          label: Text(
                            entry.$2,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          selected: _atelierAxis == entry.$1,
                          onSelected: (_) =>
                              setState(() => _atelierAxis = entry.$1),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ..._buildAtelierAxisRows(meta),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2b. Gem Skins (Preserved direct showcase for quick browse & tests)
        _SectionCard(
          title: 'GEM SKINS',
          accent: PrismTheme.goldAccent,
          child: Column(
            children: _buildAtelierAxisRowsFor(meta, 0),
          ),
        ),
        const SizedBox(height: 10),

        // 3. Board Frames & Themes
        _SectionCard(
          title: 'BOARD FRAMES & THEMES',
          accent: const Color(0xFFEA80FC),
          child: Column(
            children: _buildAtelierAxisRowsFor(meta, 1),
          ),
        ),
        const SizedBox(height: 10),

        // 4. Google Play Store Packs, Coin Sinks & 3-Tap Piggy Vault
        _SectionCard(
          title: 'GLEAM STORE (GOOGLE PLAY)',
          accent: PrismTheme.goldAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: const Key('piggy_shatter_btn'),
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  if (meta.piggyBankCoins <= 0 && meta.piggyBankShards <= 0) {
                    _showStatus('Play Match-3 & Board rolls to fill Piggy Vault!');
                    return;
                  }
                  if (_piggyTaps < 2) {
                    setState(() => _piggyTaps++);
                    _showStatus(
                      'Piggy crack $_piggyTaps/3 — tap ${3 - _piggyTaps} more time(s) to smash (${meta.shards >= 95 ? "95✦" : "Shop IAP"})!',
                    );
                    return;
                  }
                  setState(() => _piggyTaps = 0);
                  final ok = await vm.breakPiggyBankWithShards();
                  _showStatus(
                    ok
                        ? 'Piggy Bank SMASHED! Banked Coins & Shards claimed!'
                        : 'Need 95✦ Shards (or use Break Piggy Bank offer below)!',
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: PrismTheme.insetCard(
                    radius: 14,
                    borderColor: _piggyTaps > 0
                        ? const Color(0xFFFF8F00)
                        : PrismTheme.goldAccent,
                    borderOpacity: _piggyTaps > 0 ? 0.9 : 0.6,
                  ),
                  child: Row(
                    children: [
                      const GleamSpriteIcon(
                        spriteKey: 'piggy',
                        fallbackGlyph: GleamGlyph.crown,
                        size: 32,
                        fallbackColor: PrismTheme.goldAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  _piggyTaps > 0
                                      ? 'PIGGY BANK (CRACK $_piggyTaps/3!)'
                                      : 'PIGGY BANK VAULT (TAP 3× TO SMASH)',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFFFD54F),
                                  ),
                                ),
                                Text(
                                  '${meta.piggyBankCoins}/${MetaState.piggyBankCoinCap} Coins • ${meta.piggyBankShards}✦',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            TactileProgressBar(
                              value: (meta.piggyBankCoins /
                                      MetaState.piggyBankCoinCap)
                                  .clamp(0.0, 1.0),
                              height: 8,
                              colors: const [
                                Color(0xFFFFF59D),
                                PrismTheme.goldDark,
                              ],
                              borderColor: PrismTheme.goldAccent,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TactileButton(
                      key: const Key('vault_coin_pack_btn'),
                      tone: meta.expedition.ruinCoins >= 900
                          ? TactileTone.emerald
                          : TactileTone.slate,
                      height: 32,
                      radius: 10,
                      lipHeight: 2.5,
                      enabled: meta.expedition.ruinCoins >= 900,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      onPressed: meta.expedition.ruinCoins >= 900
                          ? () {
                              if (vm.buyStickerPackWithCoins(1)) {
                                _showStatus(
                                  'Bought Relic Sticker Pack (900 Coins)! Open in Album.',
                                );
                              }
                            }
                          : null,
                      child: Text(
                        'Coin Pack (900 Coins)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: meta.expedition.ruinCoins >= 900
                              ? Colors.white
                              : Colors.white54,
                        ),
                      ),
                    ),
                    if (meta.expedition.damagedLandmarks.isNotEmpty)
                      TactileButton(
                        key: const Key('vault_repair_landmark_btn'),
                        tone: meta.expedition.ruinCoins >= 250
                            ? TactileTone.royalGold
                            : TactileTone.slate,
                        height: 32,
                        radius: 10,
                        lipHeight: 2.5,
                        enabled: meta.expedition.ruinCoins >= 250,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        onPressed: meta.expedition.ruinCoins >= 250
                            ? () async {
                                final idx =
                                    meta.expedition.damagedLandmarks.first;
                                if (await vm.repairDamagedLandmarkWithCoins(
                                  idx,
                                )) {
                                  _showStatus('Repaired Landmark #${idx + 1} (250 Coins)!');
                                }
                              }
                            : null,
                        child: const Text(
                          'Repair Landmark (250c)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final item in StoreProductItem.catalog)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: PrismTheme.insetCard(
                    radius: 13,
                    borderColor: item.highlightTag != null
                        ? PrismTheme.goldAccent
                        : Colors.white,
                    borderOpacity: item.highlightTag != null ? 0.55 : 0.14,
                  ),
                  child: Row(
                    children: [
                      if (item.highlightTag != null)
                        GleamShaderShimmerOverlay(
                          color: PrismTheme.goldAccent,
                          lowFx: vm.isLowFxActive,
                          child: const GleamSpriteIcon(
                            spriteKey: 'shop',
                            fallbackGlyph: GleamGlyph.gift,
                            size: 24,
                            fallbackColor: PrismTheme.goldAccent,
                          ),
                        )
                      else
                        const GleamSpriteIcon(
                          spriteKey: 'shop',
                          fallbackGlyph: GleamGlyph.gift,
                          size: 24,
                          fallbackColor: PrismTheme.goldAccent,
                        ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 2,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (item.highlightTag != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(6),
                                      color: const Color(0xFFFF6D00),
                                    ),
                                    child: Text(
                                      item.highlightTag!,
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              item.description,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 84,
                        child: TactileButton(
                          tone: (item.isStarterBundle &&
                                      meta.starterPackPurchased) ||
                                  (item.grantsVipAdFree && meta.vipAdFree) ||
                                  (item.grantsRoyalPass && meta.royalPassOwned)
                              ? TactileTone.slate
                              : TactileTone.emerald,
                          height: 36,
                          radius: 11,
                          lipHeight: 3.5,
                          enabled: !((item.isStarterBundle &&
                                  meta.starterPackPurchased) ||
                              (item.grantsVipAdFree && meta.vipAdFree) ||
                              (item.grantsRoyalPass && meta.royalPassOwned)),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          onPressed: (item.isStarterBundle &&
                                      meta.starterPackPurchased) ||
                                  (item.grantsVipAdFree && meta.vipAdFree) ||
                                  (item.grantsRoyalPass && meta.royalPassOwned)
                              ? null
                              : () async {
                                  final out =
                                      await vm.purchaseStoreProduct(item);
                                  _showStatus(out.message);
                                },
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GleamStrokeText(
                              (item.isStarterBundle &&
                                          meta.starterPackPurchased) ||
                                      (item.grantsVipAdFree && meta.vipAdFree) ||
                                      (item.grantsRoyalPass &&
                                          meta.royalPassOwned)
                                  ? 'Owned'
                                  : vm.billingService.displayPriceFor(item),
                              fontSize: 11.5,
                              strokeWidth: 2.0,
                              fillColor: ((item.isStarterBundle &&
                                          meta.starterPackPurchased) ||
                                      (item.grantsVipAdFree &&
                                          meta.vipAdFree) ||
                                      (item.grantsRoyalPass &&
                                          meta.royalPassOwned))
                                  ? Colors.white54
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              TactileButton(
                tone: TactileTone.slate,
                height: 34,
                radius: 10,
                lipHeight: 3.0,
                onPressed: () async {
                  await vm.restorePurchases();
                  _showStatus('Checked Google Play for existing purchases.');
                },
                child: const Text(
                  'Restore Play Store Purchases',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF9BE7FF),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 5. 7-Color Crystal Codex
        _SectionCard(
          title: '7-COLOR CRYSTAL CODEX',
          accent: PrismTheme.cyanGlow,
          child: Column(
            children: [
              for (final color in GemColor.values)
                Builder(
                  builder: (context) {
                    var activeTier = ColorMasteryCatalog.targets.length - 1;
                    for (var i = 0;
                        i < ColorMasteryCatalog.targets.length;
                        i++) {
                      final key = ColorMasteryCatalog.milestoneKey(color, i);
                      if (!meta.claimedColorMilestones.contains(key)) {
                        activeTier = i;
                        break;
                      }
                    }
                    final activeKey =
                        ColorMasteryCatalog.milestoneKey(color, activeTier);
                    final allDone =
                        meta.claimedColorMilestones.contains(activeKey);
                    final clears = meta.colorClearCount(color);
                    final target = ColorMasteryCatalog.targets[activeTier];
                    final reward = ColorMasteryCatalog.rewards[activeTier];
                    final ratio = (clears / target).clamp(0.0, 1.0);
                    final canClaim = !allDone && clears >= target;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          GleamGemGlyph(
                            color: color,
                            skin: vm.activeSkin,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        color.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Tier ${activeTier + 1}/3',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: color.primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                TactileProgressBar(
                                  value: allDone ? 1.0 : ratio,
                                  height: 6,
                                  colors: [
                                    color.primaryColor,
                                    color.highlightColor,
                                  ],
                                  borderColor: color.primaryColor,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  allDone
                                      ? 'Mastered ($clears cleared)'
                                      : '${min(clears, target)}/$target • +$reward✦',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 78,
                            child: TactileButton(
                              key: Key('codex_claim_${color.name}'),
                              tone: canClaim
                                  ? TactileTone.emerald
                                  : TactileTone.slate,
                              height: 34,
                              radius: 10,
                              lipHeight: 3.0,
                              enabled: canClaim,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              onPressed: canClaim
                                  ? () async {
                                      final r = await vm.claimColorMastery(
                                        color,
                                        activeTier,
                                      );
                                      if (r > 0) {
                                        _showStatus(
                                          '${color.label} Codex: +$r ✦!',
                                        );
                                      }
                                    }
                                  : null,
                              child: GleamStrokeText(
                                allDone
                                    ? 'Maxed'
                                    : (canClaim ? 'Claim' : '+$reward✦'),
                                fontSize: 11,
                                strokeWidth: 2.0,
                                fillColor:
                                    canClaim ? Colors.white : Colors.white54,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.accent = PrismTheme.goldAccent,
  });

  final String title;
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: PrismTheme.insetCard(
        radius: 16,
        borderColor: accent,
        borderOpacity: 0.42,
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
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.3,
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

class _SkinPreviewBadge extends StatelessWidget {
  const _SkinPreviewBadge({required this.skin});

  final GemSkinId skin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        color: const Color(0xFF0A1020),
        border: Border.all(
          color: PrismTheme.goldAccent.withValues(alpha: 0.45),
        ),
      ),
      child: CustomPaint(
        painter: _SkinPreviewPainter(skin: skin),
      ),
    );
  }
}

class _SkinPreviewPainter extends CustomPainter {
  _SkinPreviewPainter({required this.skin});

  final GemSkinId skin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    GemRenderer.drawTile(
      canvas,
      tile: const Tile(
        id: 0,
        kind: CellKind.gem,
        color: GemColor.sapphire,
      ),
      center: size.center(Offset.zero),
      cellSize: min(size.width, size.height) * 0.92,
      timeSec: 0.4,
      skin: skin,
    );
  }

  @override
  bool shouldRepaint(covariant _SkinPreviewPainter oldDelegate) =>
      oldDelegate.skin != skin;
}

class _ThemePreviewSwatch extends StatelessWidget {
  const _ThemePreviewSwatch({required this.theme});

  final BoardThemeId theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.frameGradient,
        ),
        border: Border.all(
          color: theme.filigreeColor.withValues(alpha: 0.9),
          width: 1.4,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: ColoredBox(color: theme.cellDark)),
                  Expanded(child: ColoredBox(color: theme.cellLight)),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: ColoredBox(color: theme.cellLight)),
                  Expanded(child: ColoredBox(color: theme.cellDark)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LuckyWheelPainter extends CustomPainter {
  _LuckyWheelPainter({required this.angle});

  final double angle;

  static const _wedgeColors = [
    Color(0xFFFF1744),
    Color(0xFFFF9100),
    Color(0xFFFFEA00),
    Color(0xFF00E676),
    Color(0xFF00B0FF),
    Color(0xFFD500F9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) * 0.44;
    final rect = Rect.fromCircle(center: c, radius: r);
    const sweep = (2 * pi) / 6;

    for (var i = 0; i < 6; i++) {
      canvas.drawArc(
        rect,
        angle + i * sweep,
        sweep,
        true,
        Paint()..color = _wedgeColors[i].withValues(alpha: 0.92),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = PrismTheme.goldAccent,
    );
    // Brass stud rivets along wheel bezel
    for (var i = 0; i < 6; i++) {
      final a = angle + i * sweep;
      final stud = Offset(c.dx + cos(a) * r, c.dy + sin(a) * r);
      canvas.drawCircle(stud, 1.5, Paint()..color = Colors.white);
    }
    canvas.drawCircle(
      c,
      r * 0.30,
      Paint()..color = const Color(0xFF0E162B),
    );
    canvas.drawCircle(
      c,
      r * 0.20,
      Paint()..color = PrismTheme.goldAccent,
    );
    // Top gold pointer triangle
    final pointer = Path()
      ..moveTo(c.dx, c.dy - r - 1)
      ..lineTo(c.dx - 4.0, c.dy - r - 7)
      ..lineTo(c.dx + 4.0, c.dy - r - 7)
      ..close();
    canvas.drawPath(pointer, Paint()..color = PrismTheme.goldAccent);
  }

  @override
  bool shouldRepaint(covariant _LuckyWheelPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

class _CosmeticRow extends StatelessWidget {
  const _CosmeticRow({
    required this.preview,
    required this.title,
    required this.subtitle,
    required this.unlocked,
    required this.equipped,
    required this.cost,
    required this.onTap,
    this.trialActive = false,
    this.onTrial,
    this.trialLabel = 'Try',
  });

  final Widget preview;
  final String title;
  final String subtitle;
  final bool unlocked;
  final bool equipped;
  final int cost;
  final VoidCallback onTap;
  final bool trialActive;
  final VoidCallback? onTrial;
  final String trialLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          preview,
          const SizedBox(width: 10),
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
                  subtitle,
                  style: const TextStyle(fontSize: 10, color: Colors.white60),
                ),
              ],
            ),
          ),
          if (!unlocked && onTrial != null) ...[
            const SizedBox(width: 6),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: 96,
                  child: TactileButton(
                    tone: TactileTone.royalGold,
                    height: 30,
                    radius: 10,
                    lipHeight: 3.0,
                    enabled: !equipped,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    onPressed: equipped ? null : onTap,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: GleamStrokeText(
                        'Unlock $cost✦',
                        fontSize: 10.5,
                        strokeWidth: 2.0,
                        strokeColor: const Color(0xFF3E2200),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 96,
                  child: TactileButton(
                    tone: trialActive ? TactileTone.slate : TactileTone.sapphire,
                    height: 26,
                    radius: 9,
                    lipHeight: 2.5,
                    enabled: !trialActive,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    onPressed: trialActive ? null : onTrial,
                    child: Text(
                      trialActive ? 'Trial Active' : trialLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: trialActive ? Colors.white54 : Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(width: 6),
            SizedBox(
              width: 96,
              child: TactileButton(
                tone: equipped
                    ? TactileTone.slate
                    : (unlocked ? TactileTone.emerald : TactileTone.royalGold),
                height: 34,
                radius: 10,
                lipHeight: 3.0,
                enabled: !equipped,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                onPressed: equipped ? null : onTap,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: GleamStrokeText(
                    equipped
                        ? 'Equipped'
                        : (unlocked ? 'Equip' : 'Unlock $cost✦'),
                    fontSize: 11,
                    strokeWidth: 2.0,
                    fillColor: equipped ? Colors.white54 : Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AtelierStagePainter extends CustomPainter {
  const _AtelierStagePainter({
    required this.skin,
    required this.theme,
  });

  final GemSkinId skin;
  final BoardThemeId theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final cell = min(size.width, size.height) / 3.0;
    const colors = [
      GemColor.ruby,
      GemColor.topaz,
      GemColor.sapphire,
      GemColor.emerald,
      GemColor.diamond,
      GemColor.amethyst,
      GemColor.citrine,
      GemColor.ruby,
      GemColor.sapphire,
    ];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        canvas.drawRect(
          rect,
          Paint()..color = (r + c).isEven ? theme.cellDark : theme.cellLight,
        );
        final idx = r * 3 + c;
        GemRenderer.drawTile(
          canvas,
          tile: Tile(
            id: idx,
            kind: CellKind.gem,
            color: colors[idx],
            special: idx == 4 ? SpecialType.powerBlaster : SpecialType.none,
          ),
          center: rect.center,
          cellSize: cell * 0.94,
          timeSec: 0.4,
          skin: skin,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AtelierStagePainter oldDelegate) =>
      oldDelegate.skin != skin || oldDelegate.theme != theme;
}
