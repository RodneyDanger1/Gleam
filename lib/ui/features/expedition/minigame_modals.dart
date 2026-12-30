import 'package:material_ui/material_ui.dart';

import '../../../domain/engine/expedition_controller.dart';
import '../../core/gleam_brand_widgets.dart';
import '../../core/tactile_ui.dart';
import '../../core/theme.dart';

class VaultHeistModal extends StatefulWidget {
  const VaultHeistModal({
    super.key,
    required this.multiplier,
    required this.onComplete,
    this.onUrnTap,
    this.onJackpot,
  });

  final int multiplier;
  final void Function(VaultHeistSession session) onComplete;
  final VoidCallback? onUrnTap;
  final VoidCallback? onJackpot;

  @override
  State<VaultHeistModal> createState() => _VaultHeistModalState();
}

class _VaultHeistModalState extends State<VaultHeistModal> {
  late final VaultHeistSession _session;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    _session = VaultHeistSession.create(multiplier: widget.multiplier);
  }

  void _tapCell(int index) {
    if (_session.isComplete || _session.revealed[index]) return;
    setState(() {
      _session.revealTile(index);
    });
    if (_session.isComplete) {
      widget.onJackpot?.call();
      if (!_reported) {
        _reported = true;
        widget.onComplete(_session);
      }
    } else {
      widget.onUrnTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final compact = screen.height < 480;

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: CarvedModalFrame(
          title: 'TEMPLE VAULT HEIST (${_session.multiplier}×)',
          subtitle: 'Smash urns until 3 identical relics match!',
          accentColor: PrismTheme.goldAccent,
          leading: Image.asset(
            'assets/sprites/prop_chest.png',
            width: 30,
            height: 30,
            errorBuilder: (_, _, _) => const GleamSpriteIcon(
              spriteKey: 'coin',
              fallbackGlyph: GleamGlyph.sparkles,
              size: 24,
            ),
          ),
          maxWidth: 428,
          maxHeight: screen.height * 0.92,
          onClose: () => Navigator.of(context).maybePop(),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 10 : 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final kind in VaultRelicKind.values)
                      _RelicTallyChip(
                        kind: kind,
                        count: _session.countRevealed(kind),
                        isWinner: _session.winningRelic == kind,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: compact ? 276 : 388,
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 12,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.0,
                    ),
                    itemBuilder: (context, index) {
                      final revealed = _session.revealed[index];
                      final kind = _session.board[index];
                      final color = _colorForRelic(kind);
                      return GestureDetector(
                        key: Key('heist_cell_$index'),
                        onTap: () => _tapCell(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: revealed
                                  ? [
                                      color.withValues(alpha: 0.36),
                                      const Color(0xFF0E162B),
                                    ]
                                  : const [
                                      Color(0xFF28355E),
                                      Color(0xFF10172C),
                                    ],
                            ),
                            border: Border.all(
                              color: revealed
                                  ? color
                                  : PrismTheme.goldAccent
                                      .withValues(alpha: 0.55),
                              width: revealed ? 2.0 : 1.3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF050814),
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: revealed
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GleamVectorIcon(
                                        _glyphForRelic(kind),
                                        color: color,
                                        size: compact ? 20 : 25,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        kind.title.split(' ').first,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          color: color,
                                        ),
                                      ),
                                    ],
                                  )
                                : Image.asset(
                                    'assets/sprites/prop_chest.png',
                                    width: compact ? 28 : 38,
                                    height: compact ? 28 : 38,
                                    errorBuilder: (_, _, _) =>
                                        const GleamVectorIcon(
                                      GleamGlyph.gift,
                                      color: PrismTheme.goldAccent,
                                      size: 24,
                                    ),
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_session.isComplete) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: PrismTheme.insetCard(
                      radius: 14,
                      borderColor: PrismTheme.goldAccent,
                      borderOpacity: 0.65,
                    ),
                    child: Column(
                      children: [
                        OrnateRibbonBanner(
                          title:
                              '${_session.winningRelic!.title.toUpperCase()} JACKPOT!',
                          accentColor: PrismTheme.goldAccent,
                          fontSize: 13,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '+${_session.totalCoinsAwarded} Coins • +${_session.totalShardsAwarded}✦ • Tier ${_session.packTierAwarded} Pack',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TactileButton(
                          key: const Key('heist_collect_btn'),
                          tone: TactileTone.emerald,
                          height: 42,
                          radius: 13,
                          onPressed: () => Navigator.of(context).pop(),
                          child: const GleamStrokeText(
                            'COLLECT VAULT LOOT',
                            fontSize: 13,
                            strokeWidth: 2.5,
                          ),
                        ),
                      ],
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

  Color _colorForRelic(VaultRelicKind k) => switch (k) {
        VaultRelicKind.emeraldUrn => const Color(0xFF00E676),
        VaultRelicKind.rubyCrown => const Color(0xFFFF5252),
        VaultRelicKind.solarIdol => PrismTheme.goldAccent,
      };

  GleamGlyph _glyphForRelic(VaultRelicKind k) => switch (k) {
        VaultRelicKind.emeraldUrn => GleamGlyph.sparkles,
        VaultRelicKind.rubyCrown => GleamGlyph.crown,
        VaultRelicKind.solarIdol => GleamGlyph.starFilled,
      };
}

class _RelicTallyChip extends StatelessWidget {
  const _RelicTallyChip({
    required this.kind,
    required this.count,
    required this.isWinner,
  });

  final VaultRelicKind kind;
  final int count;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final color = switch (kind) {
      VaultRelicKind.emeraldUrn => const Color(0xFF00E676),
      VaultRelicKind.rubyCrown => const Color(0xFFFF5252),
      VaultRelicKind.solarIdol => PrismTheme.goldAccent,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color:
            isWinner ? color.withValues(alpha: 0.28) : const Color(0xAA0C1324),
        border: Border.all(
          color: color.withValues(alpha: isWinner ? 1.0 : 0.48),
        ),
      ),
      child: Text(
        '${kind.title}: $count/3',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class CursedChestModal extends StatefulWidget {
  const CursedChestModal({
    super.key,
    required this.multiplier,
    required this.onComplete,
    this.onChestOpen,
    this.onCurse,
    this.onCashOut,
  });

  final int multiplier;
  final void Function(CursedChestSession session) onComplete;
  final VoidCallback? onChestOpen;
  final VoidCallback? onCurse;
  final VoidCallback? onCashOut;

  @override
  State<CursedChestModal> createState() => _CursedChestModalState();
}

class _CursedChestModalState extends State<CursedChestModal> {
  late final CursedChestSession _session;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    _session = CursedChestSession(multiplier: widget.multiplier);
  }

  void _pick(int idx) {
    if (_session.isFinished) return;
    setState(() {
      _session.pickChest(idx);
    });
    if (_session.curseHit) {
      widget.onCurse?.call();
    } else {
      widget.onChestOpen?.call();
    }
    if (_session.isFinished && !_reported) {
      _reported = true;
      widget.onComplete(_session);
    }
  }

  void _cashOut() {
    if (_session.isFinished || _session.bankedCoins <= 0) return;
    setState(() {
      _session.cashOut();
    });
    widget.onCashOut?.call();
    if (!_reported) {
      _reported = true;
      widget.onComplete(_session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final title = _session.isFinished
        ? (_session.curseHit
            ? 'PHANTOM CURSE TRIGGERED!'
            : 'TREASURE SECURED!')
        : 'CURSED CRYPT • DEPTH ${_session.currentDepth + 1}/5';

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: CarvedModalFrame(
          title: title,
          subtitle: _session.currentDepth == 0 && !_session.isFinished
              ? 'Depth 1 is 100% curse-free! Open a chest:'
              : 'Pick deeper for bigger Dice & Packs, or Bank anytime!',
          accentColor: _session.curseHit
              ? const Color(0xFFFF5252)
              : const Color(0xFFEA80FC),
          leading: const GleamSpriteIcon(
            spriteKey: 'tile_cursed',
            isBoardProp: true,
            fallbackGlyph: GleamGlyph.gift,
            size: 26,
          ),
          maxWidth: 408,
          maxHeight: screen.height * 0.90,
          onClose: () => Navigator.of(context).maybePop(),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: PrismTheme.insetCard(
                    radius: 14,
                    borderColor: PrismTheme.goldAccent,
                    borderOpacity: 0.6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          const Text(
                            'BANKED COINS',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: Colors.white60,
                            ),
                          ),
                          GleamStrokeText(
                            '${_session.bankedCoins}',
                            fontSize: 17,
                            strokeWidth: 2.2,
                            fillColor: PrismTheme.goldAccent,
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          const Text(
                            'BONUS DICE',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: Colors.white60,
                            ),
                          ),
                          GleamStrokeText(
                            '+${_session.bankedDice}',
                            fontSize: 17,
                            strokeWidth: 2.2,
                            fillColor: const Color(0xFF69F0AE),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (!_session.isFinished)
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: InkWell(
                              key: Key('cursed_chest_$i'),
                              onTap: () => _pick(i),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF3A1E64),
                                      Color(0xFF141229),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: PrismTheme.goldAccent
                                        .withValues(alpha: 0.72),
                                    width: 1.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0xFF070514),
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    Image.asset(
                                      'assets/sprites/prop_chest.png',
                                      width: 44,
                                      height: 44,
                                      errorBuilder: (_, _, _) =>
                                          const GleamVectorIcon(
                                        GleamGlyph.gift,
                                        color: Color(0xFFEA80FC),
                                        size: 36,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    GleamStrokeText(
                                      'CHEST ${i + 1}',
                                      fontSize: 10.5,
                                      strokeWidth: 2.0,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                if (!_session.isFinished && _session.bankedCoins > 0)
                  TactileButton(
                    key: const Key('cursed_cashout_btn'),
                    tone: TactileTone.royalGold,
                    height: 44,
                    radius: 13,
                    onPressed: _cashOut,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: GleamStrokeText(
                        'BANK & ESCAPE (+${_session.bankedCoins} Coins)',
                        fontSize: 13,
                        strokeWidth: 2.4,
                        strokeColor: const Color(0xFF3E2200),
                      ),
                    ),
                  )
                else if (_session.isFinished)
                  TactileButton(
                    key: const Key('cursed_done_btn'),
                    tone: _session.curseHit
                        ? TactileTone.royalGold
                        : TactileTone.emerald,
                    height: 44,
                    radius: 13,
                    onPressed: () => Navigator.of(context).pop(),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: GleamStrokeText(
                        _session.curseHit
                            ? 'SALVAGE ${_session.bankedCoins} COINS'
                            : 'COLLECT ${_session.bankedCoins} COINS',
                        fontSize: 13,
                        strokeWidth: 2.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
