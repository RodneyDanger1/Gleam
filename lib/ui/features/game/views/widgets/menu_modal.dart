import 'package:flutter/services.dart';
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

/// Custom sculpted setting row wrapping a [GleamTactileSwitch] so tests and UI
/// share clean semantics without stock Material SwitchListTile chrome.
class GleamTactileSettingRow extends StatelessWidget {
  const GleamTactileSettingRow({
    super.key,
    required this.title,
    required this.glyph,
    required this.glyphColor,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.trailingPreview,
  });

  final String title;
  final GleamGlyph glyph;
  final Color glyphColor;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  final Widget? trailingPreview;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: glyphColor.withValues(alpha: 0.14),
                border: Border.all(
                  color: glyphColor.withValues(alpha: 0.45),
                ),
              ),
              child: Center(
                child: GleamVectorIcon(
                  glyph,
                  size: 16,
                  color: glyphColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white54,
                      ),
                    ),
                ],
              ),
            ),
            if (trailingPreview != null) ...[
              trailingPreview!,
              const SizedBox(width: 8),
            ],
            GleamTactileSwitch(
              value: value,
              activeColor: glyphColor,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class MenuModal extends StatefulWidget {
  const MenuModal({
    super.key,
    required this.vm,
    required this.onClose,
    this.onOpenHub,
    this.onReturnToTitle,
    this.onOpenHelp,
    this.onOpenCampaignMap,
    this.initialTab = 0,
  });

  final GameViewModel vm;
  final VoidCallback onClose;
  final void Function(int initialTab)? onOpenHub;
  final VoidCallback? onReturnToTitle;
  final VoidCallback? onOpenHelp;
  final VoidCallback? onOpenCampaignMap;
  final int initialTab;

  @override
  State<MenuModal> createState() => _MenuModalState();
}

class _MenuModalState extends State<MenuModal> {
  late int _tabIndex;
  String? _backupBanner;
  bool _importExpanded = false;
  final TextEditingController _importCtrl = TextEditingController();

  GameViewModel get vm => widget.vm;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
  }

  @override
  void dispose() {
    _importCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyBackup() async {
    final json = vm.exportSaveBackupJson();
    try {
      await Clipboard.setData(ClipboardData(text: json));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _backupBanner = 'Save backup JSON copied (${json.length} chars). Keep it safe!';
    });
  }

  Future<void> _applyImport() async {
    final ok = await vm.importSaveBackupJson(_importCtrl.text);
    if (!mounted) return;
    setState(() {
      _backupBanner = ok
          ? 'Save restored cleanly! Progress, settings & high scores synced.'
          : 'Invalid backup JSON. Paste the full Gleam backup string.';
      if (ok) {
        _importExpanded = false;
        _importCtrl.clear();
      }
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
        color: Colors.black.withValues(alpha: 0.72),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: CarvedModalFrame(
                title: 'GLEAM',
                subtitle: 'COMMAND & SETTINGS',
                accentColor: PrismTheme.goldAccent,
                useSciFiBorder: true,
                leading: GleamBrandEmblem(size: 36, lowFx: vm.isLowFxActive),
                maxWidth: 468,
                maxHeight: screenH - 24 < 680 ? screenH - 24 : 680,
                lowFx: vm.isLowFxActive,
                onClose: widget.onClose,
                child: ListenableBuilder(
                  listenable: vm,
                  builder: (context, _) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                          child: TactileTabBar(
                            labels: const [
                              'Modes',
                              'Audio & Feel',
                              'Codex & Data',
                            ],
                            selectedIndex: _tabIndex,
                            onSelect: (i) => setState(() => _tabIndex = i),
                          ),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                            child: switch (_tabIndex) {
                              0 => _buildCommandModesTab(),
                              1 => _buildAudioAndFeelTab(),
                              _ => _buildCodexAndDataTab(),
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCommandModesTab() {
    final skin = vm.activeSkin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Primary Actions
        Row(
          children: [
            Expanded(
              child: TactileButton(
                onPressed: widget.onClose,
                tone: TactileTone.emerald,
                height: 44,
                radius: 14,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GleamVectorIcon(GleamGlyph.playArrow, size: 15),
                      SizedBox(width: 6),
                      GleamStrokeText(
                        'Resume',
                        fontSize: 13.5,
                        strokeWidth: 2.5,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TactileButton(
                onPressed: () {
                  vm.startMode(vm.engine.mode);
                  widget.onClose();
                },
                tone: TactileTone.sapphire,
                height: 44,
                radius: 14,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GleamVectorIcon(GleamGlyph.refresh, size: 15),
                      SizedBox(width: 6),
                      GleamStrokeText(
                        'Restart',
                        fontSize: 13.5,
                        strokeWidth: 2.5,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.onReturnToTitle != null ||
            widget.onOpenHelp != null ||
            widget.onOpenCampaignMap != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (widget.onReturnToTitle != null)
                Expanded(
                  child: TactileButton(
                    key: const Key('menu_title_screen_btn'),
                    onPressed: widget.onReturnToTitle,
                    tone: TactileTone.slate,
                    height: 39,
                    radius: 13,
                    lipHeight: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GleamVectorIcon(
                          GleamGlyph.compass,
                          size: 15,
                          color: Color(0xFF80D8FF),
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GleamStrokeText(
                              'Title Screen',
                              fontSize: 12,
                              strokeWidth: 2.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (widget.onOpenCampaignMap != null) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: TactileButton(
                    key: const Key('menu_campaign_map_btn'),
                    onPressed: widget.onOpenCampaignMap,
                    tone: TactileTone.amethyst,
                    height: 39,
                    radius: 13,
                    lipHeight: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GleamVectorIcon(
                          GleamGlyph.starFilled,
                          size: 15,
                          color: PrismTheme.goldAccent,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GleamStrokeText(
                              'World Map',
                              fontSize: 12,
                              strokeWidth: 2.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.onOpenHelp != null) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: TactileButton(
                    key: const Key('menu_help_btn'),
                    onPressed: widget.onOpenHelp,
                    tone: TactileTone.royalGold,
                    height: 39,
                    radius: 13,
                    lipHeight: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GleamVectorIcon(
                          GleamGlyph.sparkles,
                          size: 15,
                          color: Color(0xFF3E2200),
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GleamStrokeText(
                              'Help & Guide',
                              fontSize: 12,
                              strokeWidth: 2.2,
                              strokeColor: Color(0xFF3E2200),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
        if (widget.onOpenHub != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TactileButton(
                  key: const Key('menu_open_hub_btn'),
                  onPressed: () => widget.onOpenHub!(0),
                  tone: TactileTone.slate,
                  height: 38,
                  radius: 12,
                  lipHeight: 3.5,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GleamStrokeText(
                      vm.metaState.claimableCount > 0
                          ? 'Quests (${vm.metaState.claimableCount})'
                          : 'Quests & Spin',
                      fontSize: 11.5,
                      strokeWidth: 2.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TactileButton(
                  onPressed: () => widget.onOpenHub!(1),
                  tone: TactileTone.sapphire,
                  height: 38,
                  radius: 12,
                  lipHeight: 3.5,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GleamStrokeText(
                      'Leagues',
                      fontSize: 11.5,
                      strokeWidth: 2.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TactileButton(
                  onPressed: () => widget.onOpenHub!(2),
                  tone: TactileTone.royalGold,
                  height: 38,
                  radius: 12,
                  lipHeight: 3.5,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const GleamGemGlyph(
                        color: GemColor.diamond,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: GleamStrokeText(
                            'Vault ${vm.metaState.shards}✦',
                            fontSize: 11.5,
                            strokeWidth: 2.2,
                            strokeColor: const Color(0xFF3E2200),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        TactileButton(
          onPressed: () {
            vm.startDailyChallenge();
            widget.onClose();
          },
          tone: TactileTone.amethyst,
          height: 41,
          radius: 14,
          lipHeight: 4,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const GleamVectorIcon(GleamGlyph.trophy, size: 15),
              const SizedBox(width: 7),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: GleamStrokeText(
                    'Daily Challenge (Best: ${vm.metaState.dailyChallengeBestScore})',
                    fontSize: 12,
                    strokeWidth: 2.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Quick Audio Bar (direct 1-tap mute controls inside Tab 0)
        Container(
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.cyanGlow,
            borderOpacity: 0.34,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(
            children: [
              GleamTactileSettingRow(
                title: 'Adaptive Music',
                glyph: GleamGlyph.musicNote,
                glyphColor: const Color(0xFFEA80FC),
                value: vm.settings.musicEnabled,
                onChanged: (_) => vm.toggleMusic(),
              ),
              GleamTactileSettingRow(
                title: 'Crystal Sound Effects',
                glyph: GleamGlyph.volumeOn,
                glyphColor: const Color(0xFF80D8FF),
                value: vm.settings.sfxEnabled,
                onChanged: (_) => vm.toggleSfx(),
              ),
              GleamTactileSettingRow(
                title: 'Ambient Soundscape',
                glyph: GleamGlyph.sparkles,
                glyphColor: const Color(0xFF80CBC4),
                value: vm.settings.ambientEnabled,
                onChanged: (_) => vm.toggleAmbient(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        const Text(
          'GAME MODES',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: PrismTheme.goldAccent,
          ),
        ),
        const SizedBox(height: 6),

        for (final m in GameMode.values)
          _ModeCard(
            mode: m,
            isActive: vm.engine.mode == m,
            bestScore: vm.highScores[m] ?? 0,
            skin: skin,
            onSelect: () {
              vm.startMode(m);
              widget.onClose();
            },
          ),
      ],
    );
  }

  Widget _buildAudioAndFeelTab() {
    final unlockedThemes = vm.metaState.unlockedThemes.toList();
    final unlockedSkins = vm.metaState.unlockedSkins.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Audio Mixers
        Container(
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.cyanGlow,
            borderOpacity: 0.42,
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'STEREO AUDIO MIXER',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  color: PrismTheme.cyanGlow,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const GleamVectorIcon(
                    GleamGlyph.musicNote,
                    size: 16,
                    color: Color(0xFFEA80FC),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Music Volume',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${(vm.settings.musicVolume * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: Color(0xFFEA80FC),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              GleamTactileSlider(
                key: const Key('music_volume_slider'),
                value: vm.settings.musicVolume,
                accentColor: const Color(0xFFEA80FC),
                onChanged: (v) => vm.setMusicVolume(v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const GleamVectorIcon(
                    GleamGlyph.volumeOn,
                    size: 16,
                    color: Color(0xFF80D8FF),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'SFX & Chimes Volume',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${(vm.settings.sfxVolume * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: Color(0xFF80D8FF),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              GleamTactileSlider(
                key: const Key('sfx_volume_slider'),
                value: vm.settings.sfxVolume,
                accentColor: const Color(0xFF80D8FF),
                onChanged: (v) => vm.setSfxVolume(v),
              ),
              const SizedBox(height: 8),
              const GleamDivider(gold: false, height: 10),
              const SizedBox(height: 6),
              // Haptic Strength Selector
              Row(
                children: [
                  const GleamVectorIcon(
                    GleamGlyph.haptics,
                    size: 16,
                    color: PrismTheme.goldAccent,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    flex: 4,
                    child: Text(
                      'Haptic Touch',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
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
                            for (final opt in const [
                              (0, 'Off'),
                              (1, 'Light'),
                              (2, 'Crisp'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(left: 5),
                                child: GestureDetector(
                                  key: Key('haptic_strength_${opt.$1}'),
                                  onTap: () => vm.setHapticStrength(opt.$1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color:
                                          vm.settings.hapticStrength == opt.$1
                                              ? PrismTheme.goldAccent
                                                  .withValues(alpha: 0.25)
                                              : const Color(0xFF0A1022),
                                      border: Border.all(
                                        color:
                                            vm.settings.hapticStrength == opt.$1
                                                ? PrismTheme.goldAccent
                                                : Colors.white24,
                                      ),
                                    ),
                                    child: Text(
                                      opt.$2,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color:
                                            vm.settings.hapticStrength == opt.$1
                                                ? PrismTheme.goldAccent
                                                : Colors.white70,
                                      ),
                                    ),
                                  ),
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

        // Accessibility & Visual Performance
        Container(
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.35,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            children: [
              GleamTactileSettingRow(
                title: 'Colorblind Gem Symbols',
                subtitle: 'Engraved runic slabs on each gem',
                glyph: GleamGlyph.eyeRune,
                glyphColor: PrismTheme.cyanGlow,
                value: vm.settings.colorblindRunes,
                onChanged: (_) => vm.toggleColorblindRunes(),
                trailingPreview: ValueListenableBuilder<int>(
                  valueListenable: VisualAssets.instance.readyNotifier,
                  builder: (_, _, _) {
                    final r1 = VisualAssets.instance.runeSprite(1);
                    final r2 = VisualAssets.instance.runeSprite(2);
                    if (r1 == null || r2 == null) return const SizedBox.shrink();
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RawImage(image: r1, width: 15, height: 15),
                        const SizedBox(width: 2),
                        RawImage(image: r2, width: 15, height: 15),
                      ],
                    );
                  },
                ),
              ),
              GleamTactileSettingRow(
                title: 'Reduced Backdrop Motion',
                glyph: GleamGlyph.snowflake,
                glyphColor: const Color(0xFF9FB4D6),
                value: vm.settings.reducedMotion,
                onChanged: (_) => vm.toggleReducedMotion(),
              ),
              GleamTactileSettingRow(
                title: 'Safe Mode (Offline & Light FX)',
                glyph: GleamGlyph.bugShield,
                glyphColor: PrismTheme.emeraldMint,
                value: vm.crashShield.safeMode,
                onChanged: (v) => vm.setSafeMode(v),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: GleamDivider(height: 8),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const GleamVectorIcon(
                      GleamGlyph.sparkles,
                      size: 16,
                      color: PrismTheme.cyanGlow,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      flex: 4,
                      child: Text(
                        'FX Quality',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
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
                              for (final q in const [
                                ('auto', 'Auto'),
                                ('high', 'High'),
                                ('smooth', 'Smooth'),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(left: 5),
                                  child: GestureDetector(
                                    onTap: () => vm.setFxQuality(q.$1),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        color: vm.settings.fxQuality == q.$1
                                            ? PrismTheme.cyanGlow
                                                .withValues(alpha: 0.24)
                                            : const Color(0xFF0A1022),
                                        border: Border.all(
                                          color: vm.settings.fxQuality == q.$1
                                              ? PrismTheme.cyanGlow
                                              : Colors.white24,
                                        ),
                                      ),
                                      child: Text(
                                        q.$2,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: vm.settings.fxQuality == q.$1
                                              ? PrismTheme.cyanGlow
                                              : Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
        const SizedBox(height: 10),

        // Quick Cosmetics Strip (Instant Theme & Skin Swap)
        Container(
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.34,
          ),
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'QUICK SKIN & FRAME SWAP',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  color: PrismTheme.goldAccent,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in unlockedSkins)
                    GestureDetector(
                      onTap: () => vm.equipSkin(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: vm.activeSkin == s
                              ? PrismTheme.goldAccent.withValues(alpha: 0.22)
                              : const Color(0xFF0A1024),
                          border: Border.all(
                            color: vm.activeSkin == s
                                ? PrismTheme.goldAccent
                                : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GleamGemGlyph(
                              color: GemColor.ruby,
                              skin: s,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              s.title,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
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
                  for (final t in unlockedThemes)
                    GestureDetector(
                      onTap: () => vm.equipTheme(t),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: vm.activeTheme == t
                              ? t.filigreeColor.withValues(alpha: 0.22)
                              : const Color(0xFF0A1024),
                          border: Border.all(
                            color: vm.activeTheme == t
                                ? t.filigreeColor
                                : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: t.filigreeColor,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              t.title,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCodexAndDataTab() {
    final skin = vm.activeSkin;
    final hasDiag = vm.crashShield.lastNativeCrashReport != null ||
        vm.crashShield.recentDartErrors.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Career Stats
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.40,
          ),
          child: Row(
            children: [
              for (final stat in [
                _CareerMiniStat(
                  label: 'Games',
                  value: '${vm.metaState.stats.gamesPlayed}',
                ),
                _CareerMiniStat(
                  label: 'Max Chain',
                  value: '${vm.metaState.stats.maxCascade}×',
                ),
                _CareerMiniStat(
                  label: 'Shards',
                  value: '${vm.metaState.shards}✦',
                ),
                _CareerMiniStat(
                  label: 'Campaign ★',
                  value: '${vm.metaState.totalCampaignStars}',
                ),
              ])
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: stat,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Special Recipes & Poker Hand Payouts
        Container(
          padding: const EdgeInsets.all(12),
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.goldAccent,
            borderOpacity: 0.32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SPECIAL TILES & POKER HANDS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: PrismTheme.goldAccent,
                ),
              ),
              const SizedBox(height: 8),
              _CompactRecipeRow(
                skin: skin,
                color: GemColor.ruby,
                special: SpecialType.powerBlaster,
                text: '4-Match / 2×2 Quad → Power-Blaster (3×3 blast)',
              ),
              const SizedBox(height: 5),
              _CompactRecipeRow(
                skin: skin,
                color: GemColor.sapphire,
                special: SpecialType.crossNova,
                text: 'L/T Match → Cross-Nova (Row + Col beam)',
              ),
              const SizedBox(height: 5),
              _CompactRecipeRow(
                skin: skin,
                color: GemColor.diamond,
                special: SpecialType.prismaticOrb,
                text: '5-Straight → Prismatic Orb (Color zap)',
              ),
              const SizedBox(height: 5),
              _CompactRecipeRow(
                skin: skin,
                color: GemColor.amethyst,
                special: SpecialType.superNova,
                text: '6+ Straight → Super-Nova (3 Rows + 3 Cols)',
              ),
              const SizedBox(height: 8),
              const GleamDivider(height: 8),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final rank in PokerRank.values.reversed)
                    Text(
                      '${rank.label}: +${rank.bonusPoints}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: PrismTheme.goldAccent,
                      ),
                    ),
                ],
              ),
              if (widget.onOpenHelp != null) ...[
                const SizedBox(height: 10),
                TactileButton(
                  onPressed: widget.onOpenHelp,
                  tone: TactileTone.royalGold,
                  height: 38,
                  radius: 12,
                  lipHeight: 3.5,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GleamVectorIcon(
                        GleamGlyph.sparkles,
                        size: 15,
                        color: Color(0xFF3E2200),
                      ),
                      SizedBox(width: 6),
                      GleamStrokeText(
                        'Open Full Visual Codex',
                        fontSize: 12,
                        strokeWidth: 2.2,
                        strokeColor: Color(0xFF3E2200),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Save Backup & Restore Panel
        Container(
          padding: const EdgeInsets.all(12),
          decoration: PrismTheme.insetCard(
            radius: 16,
            borderColor: PrismTheme.cyanGlow,
            borderOpacity: 0.35,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  GleamVectorIcon(
                    GleamGlyph.backup,
                    size: 16,
                    color: PrismTheme.cyanGlow,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SAVE BACKUP & RESTORE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        color: PrismTheme.cyanGlow,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Export your local Coins, Shards, Album Cards & High Scores as JSON before updating or switching devices.',
                style: TextStyle(fontSize: 11, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TactileButton(
                      key: const Key('export_save_backup_btn'),
                      onPressed: _copyBackup,
                      tone: TactileTone.sapphire,
                      height: 36,
                      radius: 11,
                      lipHeight: 3,
                      child: const GleamStrokeText(
                        'Copy Save JSON',
                        fontSize: 11.5,
                        strokeWidth: 2.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactileButton(
                      key: const Key('toggle_import_backup_btn'),
                      onPressed: () =>
                          setState(() => _importExpanded = !_importExpanded),
                      tone: TactileTone.slate,
                      height: 36,
                      radius: 11,
                      lipHeight: 3,
                      child: const GleamStrokeText(
                        'Restore JSON',
                        fontSize: 11.5,
                        strokeWidth: 2.2,
                      ),
                    ),
                  ),
                ],
              ),
              if (_importExpanded) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('import_save_input'),
                  controller: _importCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Paste exported Gleam save JSON here...',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF070C1A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TactileButton(
                  key: const Key('confirm_import_backup_btn'),
                  onPressed: _applyImport,
                  tone: TactileTone.emerald,
                  height: 36,
                  radius: 11,
                  lipHeight: 3,
                  child: const GleamStrokeText(
                    'Verify & Apply Backup',
                    fontSize: 11.5,
                    strokeWidth: 2.2,
                  ),
                ),
              ],
              if (_backupBanner != null) ...[
                const SizedBox(height: 8),
                Text(
                  _backupBanner!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF80F8FF),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Crash & Stability Log Viewer
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: hasDiag
                ? const Color(0x33FF5252)
                : const Color(0x2400E676),
            border: Border.all(
              color: hasDiag
                  ? const Color(0xFFFF8A80)
                  : PrismTheme.emeraldMint.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GleamVectorIcon(
                    GleamGlyph.bugShield,
                    size: 16,
                    color: hasDiag
                        ? const Color(0xFFFF8A80)
                        : PrismTheme.emeraldMint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasDiag
                          ? 'Diagnostic Log Recorded (Safe-Recovered)'
                          : 'All Systems Nominal — Zero Crashes',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: hasDiag
                            ? const Color(0xFFFFCDD2)
                            : const Color(0xFFB9F6CA),
                      ),
                    ),
                  ),
                  if (hasDiag)
                    TextButton(
                      onPressed: () {
                        vm.crashShield.clearDiagnostics();
                        setState(() {});
                      },
                      child: const Text('Clear'),
                    ),
                ],
              ),
              if (hasDiag) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (vm.crashShield.lastNativeCrashReport != null)
                      vm.crashShield.lastNativeCrashReport!,
                    ...vm.crashShield.recentDartErrors,
                  ].join('\n').split('\n').take(6).join('\n'),
                  style: const TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    color: Colors.white70,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactRecipeRow extends StatelessWidget {
  const _CompactRecipeRow({
    required this.skin,
    required this.color,
    required this.special,
    required this.text,
  });

  final GemSkinId skin;
  final GemColor color;
  final SpecialType special;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GleamGemGlyph(
          color: color,
          special: special,
          size: 22,
          skin: skin,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 11.5, color: Colors.white70),
          ),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.isActive,
    required this.bestScore,
    required this.skin,
    required this.onSelect,
  });

  final GameMode mode;
  final bool isActive;
  final int bestScore;
  final GemSkinId skin;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final accent = switch (mode) {
      GameMode.classic => const Color(0xFF40E0FF),
      GameMode.blitz => const Color(0xFFFFAB40),
      GameMode.zen => const Color(0xFF64FFDA),
      GameMode.excavation => const Color(0xFFFFD54F),
      GameMode.iceDefense => const Color(0xFF80D8FF),
      GameMode.cardMatch => const Color(0xFFEA80FC),
    };
    final stars = ModeMasteryHelper.starsFor(mode, bestScore);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isActive
            ? accent.withValues(alpha: 0.18)
            : const Color(0xB80E152B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isActive
                ? PrismTheme.goldAccent
                : accent.withValues(alpha: 0.25),
            width: isActive ? 1.8 : 1.1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                ModePortalMedallion(
                  mode: mode,
                  size: 42,
                  skin: skin,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                if (isActive) ...[
                                  const GleamVectorIcon(
                                    GleamGlyph.playArrow,
                                    color: PrismTheme.goldAccent,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Expanded(
                                  child: Text(
                                    mode.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var s = 0; s < 3; s++)
                                GleamVectorIcon(
                                  s < stars
                                      ? GleamGlyph.starFilled
                                      : GleamGlyph.starEmpty,
                                  size: 11,
                                  color: s < stars
                                      ? PrismTheme.goldAccent
                                      : Colors.white24,
                                ),
                              const SizedBox(width: 5),
                              Text(
                                'Best: $bestScore',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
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

class _CareerMiniStat extends StatelessWidget {
  const _CareerMiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
            color: PrismTheme.goldAccent,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Colors.white60,
          ),
        ),
      ],
    );
  }
}
