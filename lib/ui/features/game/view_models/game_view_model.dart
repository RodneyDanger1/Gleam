import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/game_repository.dart';
import '../../../../data/repositories/meta_repository.dart';
import '../../../../data/services/audio_service.dart';
import '../../../../data/services/crash_shield_service.dart';
import '../../../../data/services/haptic_service.dart';
import '../../../../data/services/play_store_services.dart';
import '../../../../data/services/social_cloud_service.dart';
import '../../../../domain/algorithms/swipe_intent_resolver.dart';
import '../../../../domain/engine/campaign_blueprint.dart';
import '../../../../domain/engine/expedition_controller.dart';
import '../../../../domain/engine/game_controller.dart';
import '../../../../domain/models/expedition_board.dart';
import '../../../../domain/models/game_events.dart';
import '../../../../domain/models/game_mode.dart';
import '../../../../domain/models/gem_type.dart';
import '../../../../domain/models/grid_coord.dart';
import '../../../../domain/models/meta_progression.dart';
import '../../../../domain/models/sticker_album.dart';
import '../../../core/visual_assets.dart';
import '../views/painters/effects_painter.dart';

class ActiveSwapAnim {
  ActiveSwapAnim({
    required this.a,
    required this.b,
    required this.tileA,
    required this.tileB,
    required this.isValid,
    this.duration = 0.155,
  });

  final GridCoord a;
  final GridCoord b;
  final Tile tileA;
  final Tile tileB;
  final bool isValid;
  final double duration;
  double elapsed = 0.0;
  bool reverting = false;

  double get t => (elapsed / duration).clamp(0.0, 1.0);
}

class FallingTileAnim {
  FallingTileAnim({
    required this.tileId,
    required this.col,
    required this.currentRow,
    required this.targetRow,
    this.delayRemaining = 0.0,
    this.isScrollUp = false,
  });

  final int tileId;
  final int col;
  double currentRow;
  final int targetRow;
  double delayRemaining;
  final bool isScrollUp;
  double velocity = 0.0;
}

class LandingBounce {
  LandingBounce({required this.impactSpeed});

  final double impactSpeed;
  double elapsed = 0.0;
  static const double duration = 0.055;

  double get progress => (elapsed / duration).clamp(0.0, 1.0);
}

class RecoilImpulse {
  RecoilImpulse({required this.offsetCells});

  Offset offsetCells;
}

class HitStopFlash {
  HitStopFlash({
    required this.cells,
    required this.waves,
    required this.affectedCols,
    this.hitStopSec = 0.06,
    this.elapsed = 0.0,
    this.waveIndex = 0,
    this.staggerTimer = 0.0,
    this.inHitStop = true,
  });

  final Set<GridCoord> cells;
  final List<DetonationWave> waves;
  final Set<int> affectedCols;
  final double hitStopSec;
  double elapsed;
  int waveIndex;
  double staggerTimer;
  bool inHitStop;
}

class ActiveBanner {
  ActiveBanner({required this.text, required this.color});
  final String text;
  final Color color;
  double age = 0.0;
  static const double duration = 1.25;
  static const double minQueueHold = 0.28;
}

class ActiveTooltip {
  ActiveTooltip({required this.message, this.specialType});
  final String message;
  final SpecialType? specialType;
  double age = 0.0;
  static const double duration = 4.2;
}

class FateCoinOverlayState {
  FateCoinOverlayState({
    required this.banished,
    required this.label,
  });

  final bool banished;
  final String label;
  double age = 0.0;
  static const double duration = 1.1;
}

class GameViewModel extends ChangeNotifier {
  GameViewModel({
    required this._repository,
    required AudioService audioService,
    MetaRepository? metaRepository,
    BillingService? billingService,
    AdService? adService,
    PlayGamesService? playGamesService,
    CrashShieldService? crashShieldService,
    HapticService? hapticService,
  })  : _audio = audioService,
        _metaRepository =
            metaRepository ?? MetaRepository(storage: _repository.storage),
        _billingService = billingService ?? BillingService(),
        _adService = adService ?? AdService(),
        _playGamesService = playGamesService ?? PlayGamesService(),
        _crashShield = crashShieldService ?? CrashShieldService(),
        _haptic = hapticService ?? HapticService() {
    engine = GameEngine();
  }

  final GameRepository _repository;
  final AudioService _audio;
  final MetaRepository _metaRepository;
  final BillingService _billingService;
  final AdService _adService;
  final PlayGamesService _playGamesService;
  final CrashShieldService _crashShield;
  final HapticService _haptic;
  final Random _rng = Random();

  late final GameEngine engine;

  BillingService get billingService => _billingService;
  PlayGamesService get playGamesService => _playGamesService;
  CrashShieldService get crashShield => _crashShield;
  HapticService get hapticService => _haptic;
  AudioService get audioService => _audio;

  /// High-frequency repaint notifier for 60/120fps CustomPaint canvas layers
  /// without rebuilding the surrounding Flutter widget tree every frame.
  final ValueNotifier<int> boardRepaintNotifier = ValueNotifier<int>(0);

  /// High-frequency camera shake notifier isolating board transform updates.
  final ValueNotifier<Offset> cameraShakeNotifier =
      ValueNotifier<Offset>(Offset.zero);

  /// Subtle camera zoom-punch scaler for heavy detonations.
  final ValueNotifier<double> cameraZoomNotifier = ValueNotifier<double>(1.0);

  /// Overlay notifier for banners, discovery tooltips, fate coin, and game over modals.
  final ValueNotifier<int> overlayNotifier = ValueNotifier<int>(0);

  // Persistent state
  Map<GameMode, int> highScores = {for (final m in GameMode.values) m: 0};
  PlayerSettings settings = const PlayerSettings();
  MetaState metaState = const MetaState();
  GemSkinId? trialSkin;
  BoardThemeId? trialTheme;
  PawnSkinId? trialPawn;
  DiceSkinId? trialDiceSkin;
  VfxThemeId? trialVfxTheme;
  SanctuaryBackdropId? trialBackdrop;
  BoosterType? armedBooster;
  GridCoord? hoveredBoosterCell;
  final List<BoosterType> selectedPreRunBoosters = [];
  bool isPaused = false;
  bool _menuDucked = false;
  bool _disposed = false;
  bool _timingsAttached = false;
  int _bestScoreBeforeRun = 0;
  int _runScoreCommitted = 0;
  bool _telemetryDirty = false;
  bool _wasFeverActive = false;
  bool _announcedNewRecordInRun = false;
  bool _warnedLastMove = false;
  bool _bonusFinaleTriggered = false;
  bool get handRedrawUsed => engine.handRedrawUsed;
  int lostStreakCount = 0;
  final ExpeditionController expeditionController = ExpeditionController();
  final SocialCloudService socialService = SocialCloudService();
  int activeCascadePeak = 1;
  int runShardsEarned = 0;
  int runXpEarned = 0;
  int runLpEarned = 0;
  int runGemsCleared = 0;
  int runSpecialsTriggered = 0;
  int flowStreak = 0;
  double flowTimer = 0.0;
  int _slowFrameStreak = 0;
  int _smoothFrameStreak = 0;
  bool _adaptiveLowFx = false;
  static const int secondWindShardCost = 25;
  static const int streakRescueShardCost = 30;

  bool get isLowFxActive =>
      _crashShield.safeMode ||
      settings.reducedMotion ||
      settings.fxQuality == 'smooth' ||
      (settings.fxQuality == 'auto' && _adaptiveLowFx);

  GemSkinId get activeSkin => trialSkin ?? metaState.equippedSkin;
  BoardThemeId get activeTheme => trialTheme ?? metaState.equippedTheme;
  PawnSkinId get activePawn => trialPawn ?? metaState.equippedPawn;
  DiceSkinId get activeDiceSkin => trialDiceSkin ?? metaState.equippedDiceSkin;
  VfxThemeId get activeVfx => trialVfxTheme ?? metaState.equippedVfxTheme;
  AvatarId get activeAvatar => metaState.equippedAvatar;
  PlayerTitleId get activeTitle => metaState.equippedTitle;
  SanctuaryBackdropId get activeBackdrop =>
      trialBackdrop ?? metaState.equippedBackdrop;

  bool get hasCosmeticResonance => metaState.hasCosmeticResonance;
  bool get isGoldenBlitzActive => DateTime.now().toUtc().day.isEven;

  bool get isNewHighScore =>
      engine.score > 0 && engine.score > _bestScoreBeforeRun;

  int get bestTargetScore => max(_bestScoreBeforeRun, highScores[engine.mode] ?? 0);
  int get livePointsToBest => max(0, bestTargetScore - engine.score);

  // Rolling odometer display score & smooth stage tube fill
  double displayedScore = 0.0;
  double scorePulseTimer = 0.0;
  double displayStageRatio = 0.0;
  int _lastHudDisplayScore = 0;
  int _lastHudClockSecond = -1;
  double _lastHudStageRatio = 0.0;

  // Global animation clock
  double timeSec = 0.0;
  double idleSeconds = 0.0;
  double cameraShakeRemaining = 0.0;
  double cameraShakeIntensity = 0.0;
  Offset cameraShakeOffset = Offset.zero;
  double cameraZoomPunch = 1.0;

  // Interactive selection, drag-follow, anticipation & hints
  GridCoord? selectedCell;
  GridCoord? dragOriginCoord;
  Offset dragPreviewOffsetCells = Offset.zero;
  Set<GridCoord> anticipationCells = const {};
  Set<GridCoord> dragGhostMatchCells = const {};
  SpecialType anticipationSpecial = SpecialType.none;
  MovePair? hintMove;
  bool hintCreatesSpecial = false;
  MovePair? idleHintMove;
  MovePair? onboardingMove;

  // Dual-input drag tracking + 2-slot buffer
  int? _activePointerId;
  GridCoord? _dragStartCoord;
  Offset _dragStartPx = Offset.zero;
  double _maxDragExcursionPx = 0.0;
  bool _dragTriggered = false;
  final List<MovePair> _inputQueue = [];

  // Animation states
  final List<ActiveSwapAnim> activeSwaps = [];
  final Map<int, FallingTileAnim> fallingTiles = {};
  final Map<int, LandingBounce> landingBounces = {};
  final Map<GridCoord, RecoilImpulse> recoilImpulses = {};
  final List<HitStopFlash> activeFlashes = [];
  final Set<int> lockedColumns = {};
  final Map<int, int> columnCascadeSteps = {};
  final Map<int, double> spawnPopTimers = {};
  double stageTransitionPause = 0.0;

  // Visual effects
  final List<CrystalShardParticle> shards = [];
  final ParticlePool particlePool = ParticlePool();
  final List<ShaderRippleEffect> activeShaderRipples = [];
  final List<ForgeWisp> forgeWisps = [];
  final List<ActiveSeekerFlight> seekerFlights = [];
  final List<ShockwaveRing> shockwaves = [];
  final List<BeamFlash> beams = [];
  final List<LightningFlash> lightnings = [];
  final List<FloatingScorePopup> popups = [];
  final List<ActiveBanner> _bannerQueue = [];
  ActiveBanner? activeBanner;
  ActiveTooltip? activeTooltip;
  FateCoinOverlayState? fateCoinOverlay;

  // Latest board pixel cell size for pointer & threshold mapping
  double lastCellSize = 42.0;

  void _triggerHaptic(
    VoidCallback action, {
    GleamHapticPattern? pattern,
  }) {
    if (!settings.hapticsEnabled) return;
    if (pattern != null) {
      unawaited(_haptic.play(pattern));
      return;
    }
    try {
      action();
    } catch (_) {}
  }

  void setMenuDucked(bool ducked) {
    if (_menuDucked == ducked) return;
    _menuDucked = ducked;
    unawaited(_syncAudioConfig());
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (_disposed) return;
    for (final t in timings) {
      reportFrameDurationMs(t.totalSpan.inMicroseconds / 1000.0);
    }
  }

  void reportFrameDurationMs(double totalMs) {
    if (settings.fxQuality != 'auto') return;
    if (totalMs > 22.0) {
      _slowFrameStreak++;
      _smoothFrameStreak = 0;
      if (_slowFrameStreak >= 16 && !_adaptiveLowFx) {
        _adaptiveLowFx = true;
        _markDirty(hud: false);
      }
    } else if (totalMs < 14.5) {
      _smoothFrameStreak++;
      if (_smoothFrameStreak >= 48) {
        _slowFrameStreak = 0;
        if (_adaptiveLowFx) {
          _adaptiveLowFx = false;
          _markDirty(hud: false);
        }
      }
    }
  }

  Future<void> initialize() async {
    unawaited(VisualAssets.instance.warmUp());
    await _crashShield.initialize();
    if (_disposed) return;
    _audio.safeMode = _crashShield.safeMode;
    _haptic.safeMode = _crashShield.safeMode;

    if (!_timingsAttached && !kIsWeb) {
      try {
        WidgetsBinding.instance.addTimingsCallback(_onFrameTimings);
        _timingsAttached = true;
      } catch (_) {}
    }

    highScores = await _repository.loadHighScores();
    if (_disposed) return;
    if (engine.score == 0) {
      _bestScoreBeforeRun = highScores[engine.mode] ?? 0;
    }
    settings = await _repository.loadSettings();
    if (_disposed) return;
    unawaited(_haptic.setStrength(settings.hapticStrength));
    unawaited(_haptic.setEnabled(settings.hapticsEnabled));
    if (!settings.hasSeenOnboardingHand) {
      onboardingMove = engine.getHintMove();
    }
    metaState = await _metaRepository.loadMetaState();
    if (_disposed) return;
    await _syncAudioConfig();
    if (_disposed) return;
    _markDirty(hud: true, overlay: true);
    if (metaState.friendCode.isEmpty || metaState.friends.isEmpty) {
      metaState = metaState.copyWith(
        friendCode: metaState.friendCode.isEmpty
            ? SocialCloudService.generateFriendCode()
            : metaState.friendCode,
        friends: metaState.friends.isEmpty
            ? SocialCloudService.defaultFriends()
            : metaState.friends,
      );
      unawaited(_metaRepository.saveMetaState(metaState));
    }
    unawaited(_billingService.initialize(
      onVerifiedPurchase: _applyPurchasedSku,
      safeMode: _crashShield.safeMode,
    ));
    unawaited(_adService.initialize(safeMode: _crashShield.safeMode));
    unawaited(_playGamesService.signInSilently(safeMode: _crashShield.safeMode));
    _markDirty(hud: true);
  }

  Future<void> _syncAudioConfig() async {
    final intensity = engine.mode == GameMode.classic
        ? (engine.stageProgress / max(1, engine.stageTarget)).clamp(0.0, 1.0)
        : (engine.mode == GameMode.blitz
            ? ((engine.speedMultiplier - 1) / 9.0).clamp(0.0, 1.0)
            : (engine.feverActiveRemaining > 0 ? 1.0 : 0.35));
    await _audio.updateConfig(
      sfxEnabled: settings.sfxEnabled,
      ambientEnabled: settings.ambientEnabled,
      zenMode: engine.mode == GameMode.zen,
      intensity: engine.mode == GameMode.classic ? intensity : 0.0,
      sfxVolume: settings.sfxVolume,
    );
    var threat = 0.0;
    if (engine.mode == GameMode.blitz || engine.mode == GameMode.excavation) {
      if (engine.remainingSeconds > 0 && engine.remainingSeconds < 12.0) {
        threat = (1.0 - engine.remainingSeconds / 12.0).clamp(0.0, 1.0);
      }
    } else if (engine.mode == GameMode.iceDefense) {
      final maxIce = engine.iceHeight.reduce(max);
      threat = engine.iceWarningCountdown >= 0
          ? 1.0
          : (maxIce / 8.0).clamp(0.0, 0.9);
    }
    await _audio.updateMusicState(
      musicEnabled: settings.musicEnabled,
      mode: engine.mode.name,
      intensity: intensity,
      speedMultiplier: engine.speedMultiplier,
      threatLevel: threat,
      menuDucked: _menuDucked ? true : null,
      theme: activeTheme != BoardThemeId.cosmicObsidian ? activeTheme.name : null,
      musicVolume: settings.musicVolume,
    );
  }

  void _resetUiBoardState({ActiveBanner? initialBanner}) {
    displayedScore = 0.0;
    scorePulseTimer = 0.0;
    displayStageRatio = 0.0;
    _lastHudDisplayScore = 0;
    _lastHudClockSecond = -1;
    _lastHudStageRatio = 0.0;
    _runScoreCommitted = 0;
    _telemetryDirty = false;
    _wasFeverActive = false;
    _announcedNewRecordInRun = false;
    _warnedLastMove = false;
    _bonusFinaleTriggered = false;
    lostStreakCount = 0;
    activeCascadePeak = 1;
    runShardsEarned = 0;
    runXpEarned = 0;
    runLpEarned = 0;
    runGemsCleared = 0;
    runSpecialsTriggered = 0;
    flowStreak = 0;
    flowTimer = 0.0;
    armedBooster = null;
    selectedCell = null;
    _clearDragState();
    hintMove = null;
    hintCreatesSpecial = false;
    idleHintMove = null;
    idleSeconds = 0.0;
    _inputQueue.clear();
    activeSwaps.clear();
    fallingTiles.clear();
    landingBounces.clear();
    recoilImpulses.clear();
    activeFlashes.clear();
    lockedColumns.clear();
    columnCascadeSteps.clear();
    spawnPopTimers.clear();
    shards.clear();
    particlePool.clear();
    activeShaderRipples.clear();
    forgeWisps.clear();
    seekerFlights.clear();
    shockwaves.clear();
    beams.clear();
    lightnings.clear();
    popups.clear();
    _bannerQueue.clear();
    activeBanner = initialBanner;
    activeTooltip = null;
    fateCoinOverlay = null;
    isPaused = false;
    stageTransitionPause = 0.0;
    cameraShakeRemaining = 0.0;
    cameraShakeIntensity = 0.0;
    cameraShakeOffset = Offset.zero;
    cameraShakeNotifier.value = Offset.zero;
    cameraZoomPunch = 1.0;
    cameraZoomNotifier.value = 1.0;

    if (!settings.hasSeenOnboardingHand) {
      onboardingMove = engine.getHintMove();
    } else {
      onboardingMove = null;
    }
    _syncAudioConfig();
    _markDirty(hud: true, overlay: true);
  }

  void togglePreRunBooster(BoosterType type) {
    if (selectedPreRunBoosters.contains(type)) {
      selectedPreRunBoosters.remove(type);
    } else if (metaState.boosterCount(type) > 0) {
      selectedPreRunBoosters.add(type);
    }
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  List<BoosterType> _consumeVerifiedPreRunBoosters(
    List<BoosterType>? explicitBoosters,
  ) {
    final requested = List<BoosterType>.from(
      explicitBoosters ?? selectedPreRunBoosters,
    );
    selectedPreRunBoosters.clear();
    if (requested.isEmpty) return const [];
    final verified = <BoosterType>[];
    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    for (final b in requested) {
      final cur = nextBoosters[b] ?? 0;
      if (cur > 0) {
        nextBoosters[b] = cur - 1;
        verified.add(b);
      }
    }
    if (verified.isNotEmpty) {
      metaState = metaState.copyWith(boosters: nextBoosters);
      unawaited(_metaRepository.saveMetaState(metaState));
    }
    return verified;
  }

  void startMode(
    GameMode mode, {
    List<BoosterType>? preRunBoosters,
  }) {
    _syncLiveHighScore();
    _bestScoreBeforeRun = highScores[mode] ?? 0;
    final launched = _consumeVerifiedPreRunBoosters(preRunBoosters);
    engine.startNewGame(mode, preRunBoosters: launched);
    _resetUiBoardState(
      initialBanner: mode == GameMode.blitz
          ? ActiveBanner(text: '1:00 GO!', color: const Color(0xFFFFD54F))
          : null,
    );
  }

  void startDailyChallenge([DateTime? nowUtc]) {
    _syncLiveHighScore();
    _bestScoreBeforeRun = highScores[GameMode.blitz] ?? 0;
    engine.startDailyChallenge(nowUtc);
    metaState = metaState.copyWith(
      lastDailyChallengeKey: engine.dailyChallengeKey,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _resetUiBoardState(
      initialBanner: ActiveBanner(
        text: 'DAILY CHALLENGE!',
        color: const Color(0xFF40E0FF),
      ),
    );
  }

  void startCampaignLevel([
    int? explicitLevel,
    List<BoosterType>? preRunBoosters,
  ]) {
    _syncLiveHighScore();
    _bestScoreBeforeRun = 0;
    final lvl = explicitLevel ?? metaState.campaignLevel;
    final launched = _consumeVerifiedPreRunBoosters(preRunBoosters);
    engine.startCampaignLevel(
      lvl,
      prismStreak: metaState.prismStreak,
      preRunBoosters: launched,
    );
    _resetUiBoardState(
      initialBanner: ActiveBanner(
        text: metaState.prismStreak > 0
            ? 'RUINS LV $lvl • STREAK ×${metaState.prismStreak}!'
            : 'RUINS STAGE $lvl!',
        color: const Color(0xFFEA80FC),
      ),
    );
  }

  void setPaused(bool paused) {
    if (paused) {
      _syncLiveHighScore();
      _clearDragState();
      selectedCell = null;
      armedBooster = null;
    }
    if (isPaused == paused) return;
    isPaused = paused;
    unawaited(_crashShield.setKeepScreenOn(!paused));
    _markDirty(hud: true, overlay: true);
  }

  void _syncLiveHighScore() {
    final prevBest = highScores[engine.mode] ?? 0;
    if (engine.score > prevBest) {
      highScores[engine.mode] = engine.score;
      _repository.saveHighScore(engine.mode, engine.score);
    }
  }

  Future<void> toggleSfx() async {
    settings = settings.copyWith(sfxEnabled: !settings.sfxEnabled);
    await _repository.saveSettings(settings);
    await _syncAudioConfig();
    _markDirty(hud: true);
  }

  Future<void> toggleAmbient() async {
    settings = settings.copyWith(ambientEnabled: !settings.ambientEnabled);
    await _repository.saveSettings(settings);
    await _syncAudioConfig();
    _markDirty(hud: true);
  }

  Future<void> toggleMusic() async {
    settings = settings.copyWith(musicEnabled: !settings.musicEnabled);
    await _repository.saveSettings(settings);
    await _syncAudioConfig();
    _markDirty(hud: true);
  }

  Future<void> setSfxVolume(double value) async {
    final next = value.clamp(0.0, 1.0);
    settings = settings.copyWith(
      sfxVolume: next,
      sfxEnabled: next > 0.01 ? settings.sfxEnabled : false,
    );
    await _repository.saveSettings(settings);
    await _syncAudioConfig();
    _markDirty(hud: true);
  }

  Future<void> setMusicVolume(double value) async {
    final next = value.clamp(0.0, 1.0);
    settings = settings.copyWith(
      musicVolume: next,
      musicEnabled: next > 0.01 ? settings.musicEnabled : false,
    );
    await _repository.saveSettings(settings);
    await _syncAudioConfig();
    _markDirty(hud: true);
  }

  Future<void> toggleHaptics() async {
    final nextEnabled = !settings.hapticsEnabled;
    final nextStrength = nextEnabled
        ? (settings.hapticStrength == 0 ? 2 : settings.hapticStrength)
        : 0;
    settings = settings.copyWith(
      hapticsEnabled: nextEnabled,
      hapticStrength: nextStrength,
    );
    await _repository.saveSettings(settings);
    await _haptic.setStrength(nextStrength);
    await _haptic.setEnabled(nextEnabled);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true);
  }

  Future<void> setHapticStrength(int strength) async {
    final clamped = strength.clamp(0, 2);
    settings = settings.copyWith(
      hapticStrength: clamped,
      hapticsEnabled: clamped > 0,
    );
    await _repository.saveSettings(settings);
    await _haptic.setStrength(clamped);
    await _haptic.setEnabled(clamped > 0);
    if (clamped > 0) {
      _triggerHaptic(
        HapticFeedback.selectionClick,
        pattern: GleamHapticPattern.swapSnap,
      );
    }
    _markDirty(hud: true);
  }

  Future<void> toggleColorblindRunes() async {
    settings = settings.copyWith(colorblindRunes: !settings.colorblindRunes);
    await _repository.saveSettings(settings);
    _markDirty(hud: true, overlay: false);
  }

  Future<void> toggleReducedMotion() async {
    settings = settings.copyWith(reducedMotion: !settings.reducedMotion);
    await _repository.saveSettings(settings);
    _markDirty(hud: true, overlay: false);
  }

  String exportSaveBackupJson() {
    return jsonEncode({
      'app': 'gleam',
      'backupVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'highScores': {
        for (final entry in highScores.entries) entry.key.name: entry.value,
      },
      'settings': {
        'sfxEnabled': settings.sfxEnabled,
        'ambientEnabled': settings.ambientEnabled,
        'musicEnabled': settings.musicEnabled,
        'hasSeenOnboardingHand': settings.hasSeenOnboardingHand,
        'hapticsEnabled': settings.hapticsEnabled,
        'colorblindRunes': settings.colorblindRunes,
        'reducedMotion': settings.reducedMotion,
        'fxQuality': settings.fxQuality,
        'sfxVolume': settings.sfxVolume,
        'musicVolume': settings.musicVolume,
        'hapticStrength': settings.hapticStrength,
      },
      'metaState': metaState.toJson(),
    });
  }

  Future<bool> importSaveBackupJson(String raw) async {
    try {
      final decoded = jsonDecode(raw.trim());
      if (decoded is! Map) return false;
      final metaMap = decoded['metaState'];
      if (metaMap is! Map) return false;
      final restoredMeta = MetaState.fromJson(
        Map<String, Object?>.from(metaMap),
      );
      metaState = restoredMeta;
      await _metaRepository.saveMetaState(metaState);

      final scoresRaw = decoded['highScores'];
      if (scoresRaw is Map) {
        for (final m in GameMode.values) {
          final v = scoresRaw[m.name];
          if (v is num && v.toInt() > (highScores[m] ?? 0)) {
            highScores[m] = v.toInt();
            await _repository.saveHighScore(m, v.toInt());
          }
        }
      }

      final settingsRaw = decoded['settings'];
      if (settingsRaw is Map) {
        settings = settings.copyWith(
          sfxEnabled: settingsRaw['sfxEnabled'] is bool
              ? settingsRaw['sfxEnabled'] as bool
              : settings.sfxEnabled,
          ambientEnabled: settingsRaw['ambientEnabled'] is bool
              ? settingsRaw['ambientEnabled'] as bool
              : settings.ambientEnabled,
          musicEnabled: settingsRaw['musicEnabled'] is bool
              ? settingsRaw['musicEnabled'] as bool
              : settings.musicEnabled,
          hapticsEnabled: settingsRaw['hapticsEnabled'] is bool
              ? settingsRaw['hapticsEnabled'] as bool
              : settings.hapticsEnabled,
          colorblindRunes: settingsRaw['colorblindRunes'] is bool
              ? settingsRaw['colorblindRunes'] as bool
              : settings.colorblindRunes,
          reducedMotion: settingsRaw['reducedMotion'] is bool
              ? settingsRaw['reducedMotion'] as bool
              : settings.reducedMotion,
          sfxVolume: settingsRaw['sfxVolume'] is num
              ? (settingsRaw['sfxVolume'] as num).toDouble()
              : settings.sfxVolume,
          musicVolume: settingsRaw['musicVolume'] is num
              ? (settingsRaw['musicVolume'] as num).toDouble()
              : settings.musicVolume,
          hapticStrength: settingsRaw['hapticStrength'] is num
              ? (settingsRaw['hapticStrength'] as num).toInt()
              : settings.hapticStrength,
        );
        await _repository.saveSettings(settings);
        await _haptic.setStrength(settings.hapticStrength);
        await _haptic.setEnabled(settings.hapticsEnabled);
        await _syncAudioConfig();
      }
      _markDirty(hud: true, overlay: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  bool activateBooster(BoosterType type) {
    if (engine.isGameOver || isPaused) return false;
    if (metaState.boosterCount(type) <= 0) return false;

    if (type == BoosterType.shuffle) {
      if (!isBoardFullyIdle) return false;
      engine.rescrambleBoard();
      final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
      nextBoosters[type] = max(0, (nextBoosters[type] ?? 0) - 1);
      metaState = metaState.copyWith(boosters: nextBoosters);
      unawaited(_metaRepository.saveMetaState(metaState));
      armedBooster = null;
      _inputQueue.clear();
      _enqueueBanner(
        ActiveBanner(
          text: 'PRISM SHUFFLE!',
          color: const Color(0xFF80D8FF),
        ),
      );
      _audio.playSound(SoundEffectType.stageClear);
      _triggerHaptic(HapticFeedback.mediumImpact);
      _markDirty(hud: true, overlay: true);
      return true;
    }

    armedBooster = armedBooster == type ? null : type;
    hoveredBoosterCell = null;
    selectedCell = null;
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(HapticFeedback.selectionClick);
    _markDirty(hud: true);
    return true;
  }

  void triggerHint() {
    if (engine.isGameOver || isPaused) return;
    hintMove = engine.getHintMove();
    if (hintMove != null) {
      final impact = engine.previewMoveImpact(hintMove!);
      hintCreatesSpecial = impact.createdSpecial != SpecialType.none;
    } else {
      hintCreatesSpecial = false;
    }
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(HapticFeedback.selectionClick);
    _markDirty(hud: false);
  }

  bool isColumnBusy(int col) {
    if (!engine.mode.allowsConcurrentInput) {
      return activeSwaps.isNotEmpty ||
          fallingTiles.isNotEmpty ||
          activeFlashes.isNotEmpty ||
          stageTransitionPause > 0;
    }
    return lockedColumns.contains(col) ||
        activeSwaps.any((s) => s.a.col == col || s.b.col == col) ||
        activeFlashes.any((f) => f.affectedCols.contains(col)) ||
        fallingTiles.values.any((f) => f.col == col);
  }

  Set<int> _computeBusyColumns({
    HitStopFlash? excludingFlash,
    Set<int> excludingSettledCols = const {},
  }) {
    final busy = <int>{};
    for (final s in activeSwaps) {
      busy.add(s.a.col);
      busy.add(s.b.col);
    }
    for (final f in activeFlashes) {
      if (!identical(f, excludingFlash)) {
        busy.addAll(f.affectedCols);
      }
    }
    for (final f in fallingTiles.values) {
      busy.add(f.col);
    }
    for (final c in lockedColumns) {
      if (!excludingSettledCols.contains(c)) {
        busy.add(c);
      }
    }
    return busy;
  }

  void _releaseIdleColumns(Set<int> candidateCols) {
    if (!engine.mode.allowsConcurrentInput) {
      if (activeSwaps.isEmpty && activeFlashes.isEmpty && fallingTiles.isEmpty) {
        lockedColumns.clear();
        columnCascadeSteps.clear();
      }
      return;
    }
    for (final c in candidateCols) {
      final stillInSwap = activeSwaps.any((s) => s.a.col == c || s.b.col == c);
      final stillInFlash =
          activeFlashes.any((f) => f.affectedCols.contains(c));
      final stillFalling = fallingTiles.values.any((f) => f.col == c);
      if (!stillInSwap && !stillInFlash && !stillFalling) {
        lockedColumns.remove(c);
        columnCascadeSteps.remove(c);
      }
    }
  }

  bool get isBoardFullyIdle =>
      activeSwaps.isEmpty &&
      fallingTiles.isEmpty &&
      activeFlashes.isEmpty &&
      stageTransitionPause <= 0;

  void _clearDragState() {
    _activePointerId = null;
    _dragStartCoord = null;
    dragOriginCoord = null;
    dragPreviewOffsetCells = Offset.zero;
    anticipationCells = const {};
    dragGhostMatchCells = const {};
    anticipationSpecial = SpecialType.none;
    _dragTriggered = false;
    _maxDragExcursionPx = 0.0;
  }

  // --- Dual-Input Pointer Handling ---

  void handlePointerHover(Offset localPos, double boardSize) {
    if (armedBooster == null ||
        !boardSize.isFinite ||
        boardSize <= 8.0 ||
        !localPos.dx.isFinite ||
        !localPos.dy.isFinite) {
      return;
    }
    final cellSize = boardSize / 8.0;
    final col = (localPos.dx / cellSize).floor().clamp(0, 7);
    final row = (localPos.dy / cellSize).floor().clamp(0, 7);
    final next = GridCoord(row, col);
    if (hoveredBoosterCell != next) {
      hoveredBoosterCell = next;
      _markDirty(hud: false);
    }
  }

  void clearHoveredBooster() {
    if (hoveredBoosterCell != null) {
      hoveredBoosterCell = null;
      _markDirty(hud: false);
    }
  }

  void handlePointerDown(
    Offset localPos,
    double boardSize, {
    int pointerId = 0,
  }) {
    if (isPaused ||
        engine.isGameOver ||
        stageTransitionPause > 0 ||
        engine.inputPenaltyLockRemaining > 0) {
      return;
    }
    if (_activePointerId != null) return;
    if (!boardSize.isFinite ||
        boardSize <= 8.0 ||
        !localPos.dx.isFinite ||
        !localPos.dy.isFinite) {
      return;
    }

    lastCellSize = boardSize / 8.0;
    idleSeconds = 0.0;
    idleHintMove = null;
    if (hintMove != null) {
      hintMove = null;
      hintCreatesSpecial = false;
    }

    final col = (localPos.dx / lastCellSize).floor();
    final row = (localPos.dy / lastCellSize).floor();
    final coord = GridCoord(row, col);
    if (!coord.isValid) return;

    final tile = engine.grid[row][col];
    if (tile == null) return;
    if (!tile.isSwappable && armedBooster != BoosterType.hammer) return;

    _activePointerId = pointerId;
    _dragStartCoord = coord;
    _dragStartPx = localPos;
    _maxDragExcursionPx = 0.0;
    _dragTriggered = false;
    dragOriginCoord = coord;
    dragPreviewOffsetCells = Offset.zero;
    anticipationCells = const {};
    dragGhostMatchCells = const {};
    anticipationSpecial = SpecialType.none;
    _markDirty(hud: false);
  }

  void handlePointerMove(
    Offset localPos,
    double boardSize, {
    int pointerId = 0,
  }) {
    if (armedBooster != null) return;
    if (_activePointerId != pointerId ||
        _dragStartCoord == null ||
        _dragTriggered ||
        isPaused ||
        engine.isGameOver ||
        stageTransitionPause > 0 ||
        engine.inputPenaltyLockRemaining > 0) {
      return;
    }
    if (!boardSize.isFinite ||
        boardSize <= 8.0 ||
        !localPos.dx.isFinite ||
        !localPos.dy.isFinite) {
      return;
    }

    lastCellSize = boardSize / 8.0;
    final delta = localPos - _dragStartPx;
    _maxDragExcursionPx = max(_maxDragExcursionPx, delta.distance);

    final res = SwipeIntentResolver.evaluateDrag(
      origin: _dragStartCoord!,
      deltaPx: delta,
      cellSize: lastCellSize,
    );

    if (res.triggeredTarget != null) {
      final origin = _dragStartCoord!;
      _dragTriggered = true;
      selectedCell = null;
      dragOriginCoord = null;
      dragPreviewOffsetCells = Offset.zero;
      anticipationCells = const {};
      dragGhostMatchCells = const {};
      anticipationSpecial = SpecialType.none;
      attemptSwap(origin, res.triggeredTarget!);
    } else {
      dragPreviewOffsetCells = res.previewOffsetCells;
      _updateDragAnticipation(_dragStartCoord!, res.previewOffsetCells);
      _markDirty(hud: false);
    }
  }

  void _updateDragAnticipation(GridCoord origin, Offset previewOffsetCells) {
    final dx = previewOffsetCells.dx;
    final dy = previewOffsetCells.dy;
    if (dx.abs() < 0.06 && dy.abs() < 0.06) {
      anticipationCells = const {};
      dragGhostMatchCells = const {};
      anticipationSpecial = SpecialType.none;
      return;
    }
    final dc = dx.abs() >= dy.abs() ? (dx > 0 ? 1 : -1) : 0;
    final dr = dy.abs() > dx.abs() ? (dy > 0 ? 1 : -1) : 0;
    final target = GridCoord(origin.row + dr, origin.col + dc);
    if (!target.isValid) {
      anticipationCells = const {};
      dragGhostMatchCells = const {};
      anticipationSpecial = SpecialType.none;
      return;
    }
    final impact = engine.previewMoveImpact(MovePair(origin, target));
    dragGhostMatchCells = impact.matchedCells;
    if (impact.createdSpecial != SpecialType.none &&
        impact.matchedCells.isNotEmpty) {
      anticipationCells = impact.matchedCells;
      anticipationSpecial = impact.createdSpecial;
    } else {
      anticipationCells = const {};
      anticipationSpecial = SpecialType.none;
    }
  }

  void handlePointerUp({
    int pointerId = 0,
    Offset? localPos,
  }) {
    if (_activePointerId != pointerId) return;
    if (localPos != null) {
      _maxDragExcursionPx = max(
        _maxDragExcursionPx,
        (localPos - _dragStartPx).distance,
      );
    }
    final origin = _dragStartCoord;
    final wasTriggered = _dragTriggered;
    final exceededTapSlop = _maxDragExcursionPx > lastCellSize * 0.15;
    _clearDragState();

    if (origin != null &&
        !wasTriggered &&
        !exceededTapSlop &&
        !isPaused &&
        !engine.isGameOver &&
        stageTransitionPause <= 0 &&
        engine.inputPenaltyLockRemaining <= 0) {
      if (armedBooster != null) {
        _executeArmedBoosterAt(origin);
        return;
      }
      if (selectedCell == null) {
        selectedCell = origin;
        _audio.playSoundSpatial(SoundEffectType.selectTick, col: origin.col);
        _triggerHaptic(
          HapticFeedback.selectionClick,
          pattern: GleamHapticPattern.selectTick,
        );
      } else if (selectedCell == origin) {
        selectedCell = null;
      } else if (selectedCell!.isAdjacentTo(origin)) {
        final first = selectedCell!;
        selectedCell = null;
        attemptSwap(first, origin);
      } else {
        selectedCell = origin;
        _audio.playSoundSpatial(SoundEffectType.selectTick, col: origin.col);
        _triggerHaptic(
          HapticFeedback.selectionClick,
          pattern: GleamHapticPattern.selectTick,
        );
      }
    }
    _markDirty(hud: false);
  }

  void _executeArmedBoosterAt(GridCoord origin) {
    final active = armedBooster;
    if (active == null || metaState.boosterCount(active) <= 0) {
      armedBooster = null;
      _markDirty(hud: true);
      return;
    }

    if (active == BoosterType.hammer) {
      if (isColumnBusy(origin.col)) return;
      final waves = engine.applyCrystalHammer(origin);
      if (waves.isNotEmpty) {
        final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
        nextBoosters[active] = max(0, (nextBoosters[active] ?? 0) - 1);
        metaState = metaState.copyWith(boosters: nextBoosters);
        unawaited(_metaRepository.saveMetaState(metaState));
        armedBooster = null;
        _startDetonationWaves(waves, affectedCols: {origin.col});
        _triggerHaptic(
          HapticFeedback.heavyImpact,
          pattern: GleamHapticPattern.hammerBuild,
        );
        _markDirty(hud: true);
      }
      return;
    }

    if (active == BoosterType.novaWand) {
      if (isColumnBusy(origin.col)) return;
      if (engine.applyNovaWand(origin)) {
        final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
        nextBoosters[active] = max(0, (nextBoosters[active] ?? 0) - 1);
        metaState = metaState.copyWith(boosters: nextBoosters);
        unawaited(_metaRepository.saveMetaState(metaState));
        armedBooster = null;
        final t = engine.grid[origin.row][origin.col];
        if (t != null) {
          spawnPopTimers[t.id] = 0.24;
          _spawnShards(origin, t.color.highlightColor, count: 6);
        }
        _audio.playSoundSpatial(SoundEffectType.powerBlaster, col: origin.col);
        _triggerHaptic(
          HapticFeedback.mediumImpact,
          pattern: GleamHapticPattern.hammerBuild,
        );
        _markDirty(hud: true);
      }
    }
  }

  void handlePointerCancel({int pointerId = 0}) {
    if (_activePointerId != pointerId) return;
    _clearDragState();
    _markDirty(hud: false);
  }

  void attemptSwap(GridCoord a, GridCoord b) {
    if (isPaused || engine.isGameOver || stageTransitionPause > 0) return;
    if (!a.isValid || !b.isValid || !a.isAdjacentTo(b)) return;
    if (engine.inputPenaltyLockRemaining > 0) return;

    final tileA = engine.grid[a.row][a.col];
    final tileB = engine.grid[b.row][b.col];
    if (tileA == null ||
        tileB == null ||
        !tileA.isSwappable ||
        !tileB.isSwappable) {
      return;
    }

    if (isColumnBusy(a.col) || isColumnBusy(b.col)) {
      if (_inputQueue.length < 2) {
        _inputQueue.add(MovePair(a, b));
      }
      return;
    }

    hintMove = null;
    idleHintMove = null;
    idleSeconds = 0.0;

    final valid = engine.canSwap(a, b);
    lockedColumns.add(a.col);
    lockedColumns.add(b.col);

    engine.performRawSwap(a, b);
    _audio.playSoundSpatial(SoundEffectType.swapWhoosh, col: b.col);
    if (valid) {
      _triggerHaptic(
        HapticFeedback.selectionClick,
        pattern: GleamHapticPattern.swapSnap,
      );
      if (!isLowFxActive) {
        _spawnLandingDust(a.col, a.row);
        _spawnLandingDust(b.col, b.row);
      }
    }

    activeSwaps.add(ActiveSwapAnim(
      a: a,
      b: b,
      tileA: tileA,
      tileB: tileB,
      isValid: valid,
    ));

    if (valid && onboardingMove != null) {
      onboardingMove = null;
      if (!settings.hasSeenOnboardingHand) {
        settings = settings.copyWith(hasSeenOnboardingHand: true);
        _repository.saveSettings(settings);
      }
    }

    _markDirty(hud: false);
  }

  /// Called every animation frame (~60-120fps) from GameScreen's Ticker.
  void tick(double dt) {
    if (_disposed || !dt.isFinite || dt <= 0) return;

    // Adaptive performance governor: auto-throttle blur/particle overhead on slow frames
    if (settings.fxQuality == 'auto') {
      if (dt > 0.026) {
        _slowFrameStreak++;
        _smoothFrameStreak = 0;
        if (_slowFrameStreak >= 4 && !_adaptiveLowFx) {
          _adaptiveLowFx = true;
        }
      } else if (dt < 0.019 && _adaptiveLowFx) {
        _smoothFrameStreak++;
        if (_smoothFrameStreak >= 45) {
          _adaptiveLowFx = false;
          _slowFrameStreak = 0;
        }
      } else {
        _slowFrameStreak = max(0, _slowFrameStreak - 1);
      }
    }

    final clampedDt = dt.clamp(0.0, 0.05);
    timeSec += clampedDt;

    if (isPaused) return;

    var hudNeedsRebuild = false;
    var overlayNeedsRebuild = false;

    // Detect live Personal Best crossover mid-run
    if (!_announcedNewRecordInRun &&
        _bestScoreBeforeRun > 0 &&
        engine.score > _bestScoreBeforeRun) {
      _announcedNewRecordInRun = true;
      _enqueuePriorityBanner(
        ActiveBanner(
          text: '★ NEW RECORD! ★',
          color: const Color(0xFFFFD54F),
        ),
      );
      if (!isLowFxActive) {
        for (var c = 1; c <= 6; c += 2) {
          _spawnShards(
            GridCoord(0, c),
            const Color(0xFFFFD54F),
            count: 4,
          );
        }
      }
      _audio.playSound(SoundEffectType.stageClear);
      _triggerHaptic(HapticFeedback.mediumImpact);
      hudNeedsRebuild = true;
      overlayNeedsRebuild = true;
    }

    if (isBoardFullyIdle && activeCascadePeak > 1) {
      activeCascadePeak = 1;
      hudNeedsRebuild = true;
    }

    // 1. Real-time mode timers & engine events
    if (!engine.isGameOver) {
      final wasGameOver = engine.isGameOver;
      final wasLastHurrah = engine.inLastHurrah;
      final prevSpeed = engine.speedMultiplier;
      final modeChanged = engine.tickRealTime(
        clampedDt,
        deferGameOver: engine.mode == GameMode.excavation && !isBoardFullyIdle,
      );

      final pendingEvents = engine.drainPendingEvents();
      if (pendingEvents.isNotEmpty) {
        if (_processEvents(pendingEvents)) overlayNeedsRebuild = true;
      }

      final curClock = engine.mode == GameMode.iceDefense
          ? engine.iceWarningCountdown.ceil()
          : engine.remainingSeconds.ceil();
      if (curClock != _lastHudClockSecond) {
        _lastHudClockSecond = curClock;
        hudNeedsRebuild = true;
      }
      if (engine.speedMultiplier != prevSpeed) {
        hudNeedsRebuild = true;
      }

      final feverActive = engine.feverActiveRemaining > 0;
      if (feverActive != _wasFeverActive) {
        _wasFeverActive = feverActive;
        hudNeedsRebuild = true;
        overlayNeedsRebuild = true;
      }

      if (!wasLastHurrah && engine.inLastHurrah) {
        _enqueueBanner(
          ActiveBanner(
            text: 'LAST HURRAH!',
            color: const Color(0xFFFF6D00),
          ),
        );
        _audio.playSound(SoundEffectType.stageClear);
        hudNeedsRebuild = true;
        overlayNeedsRebuild = true;
      }
      if (!wasGameOver && engine.isGameOver) {
        _onGameOver();
        hudNeedsRebuild = true;
        overlayNeedsRebuild = true;
      } else if (modeChanged) {
        hudNeedsRebuild = true;
      }
    }

    // 2. Idle assist after 13 seconds without input
    if (!engine.isGameOver &&
        isBoardFullyIdle &&
        hintMove == null &&
        onboardingMove == null) {
      idleSeconds += clampedDt;
      if (idleSeconds >= 13.0 && idleHintMove == null) {
        idleHintMove = engine.getHintMove();
      }
    }

    // 3. Rolling score odometer & smooth stage progress interpolation
    final targetScore = engine.score.toDouble();
    if (displayedScore < targetScore) {
      final diff = targetScore - displayedScore;
      displayedScore += max(diff * min(1.0, clampedDt * 14.0), min(diff, 25.0));
      if (displayedScore > targetScore) displayedScore = targetScore;
      if (displayedScore.round() != _lastHudDisplayScore) {
        _lastHudDisplayScore = displayedScore.round();
        hudNeedsRebuild = true;
      }
    } else if (displayedScore > targetScore) {
      displayedScore = targetScore;
      _lastHudDisplayScore = displayedScore.round();
      hudNeedsRebuild = true;
    }

    final targetStageRatio = engine.mode == GameMode.classic
        ? (engine.stageJustCompleted || stageTransitionPause > 0
            ? 1.0
            : (engine.stageProgress / max(1, engine.stageTarget)).clamp(0.0, 1.0))
        : 0.0;
    if ((targetStageRatio - displayStageRatio).abs() > 0.0005) {
      displayStageRatio +=
          (targetStageRatio - displayStageRatio) * min(1.0, clampedDt * 10.0);
      if ((displayStageRatio - _lastHudStageRatio).abs() > 0.01) {
        _lastHudStageRatio = displayStageRatio;
        hudNeedsRebuild = true;
      }
    } else {
      displayStageRatio = targetStageRatio;
    }

    if (scorePulseTimer > 0) {
      scorePulseTimer = max(0.0, scorePulseTimer - clampedDt);
      hudNeedsRebuild = true;
    }
    if (flowTimer > 0) {
      flowTimer = max(0.0, flowTimer - clampedDt);
      if (flowTimer == 0.0 && flowStreak != 0) {
        flowStreak = 0;
        hudNeedsRebuild = true;
      }
    }

    // 4. Camera shake & zoom punch
    if (cameraShakeRemaining > 0) {
      cameraShakeRemaining = max(0.0, cameraShakeRemaining - clampedDt);
      if (cameraShakeRemaining <= 0) {
        cameraShakeRemaining = 0.0;
        cameraShakeIntensity = 0.0;
        cameraShakeOffset = Offset.zero;
      } else {
        final decay = (cameraShakeRemaining / 0.25).clamp(0.0, 1.0);
        final mag = cameraShakeIntensity * decay;
        cameraShakeOffset = Offset(
          (_rng.nextDouble() * 2 - 1) * mag,
          (_rng.nextDouble() * 2 - 1) * mag,
        );
      }
      cameraShakeNotifier.value = cameraShakeOffset;
    } else if (cameraShakeOffset != Offset.zero || cameraShakeIntensity != 0.0) {
      cameraShakeIntensity = 0.0;
      cameraShakeOffset = Offset.zero;
      cameraShakeNotifier.value = Offset.zero;
    }

    if ((cameraZoomPunch - 1.0).abs() > 0.0004) {
      cameraZoomPunch = 1.0 + (cameraZoomPunch - 1.0) * exp(-14.0 * clampedDt);
      if ((cameraZoomPunch - 1.0).abs() <= 0.0005) {
        cameraZoomPunch = 1.0;
      }
      cameraZoomNotifier.value = cameraZoomPunch;
    } else if (cameraZoomNotifier.value != 1.0) {
      cameraZoomPunch = 1.0;
      cameraZoomNotifier.value = 1.0;
    }

    // 4b. Special tile spawn pop timers, decoupled landing bounces, & radial recoils
    if (spawnPopTimers.isNotEmpty) {
      final expired = <int>[];
      for (final entry in spawnPopTimers.entries) {
        final next = entry.value - clampedDt;
        if (next <= 0) {
          expired.add(entry.key);
        } else {
          spawnPopTimers[entry.key] = next;
        }
      }
      for (final k in expired) {
        spawnPopTimers.remove(k);
      }
    }

    if (landingBounces.isNotEmpty) {
      final doneBounces = <int>[];
      for (final entry in landingBounces.entries) {
        entry.value.elapsed += clampedDt;
        if (entry.value.elapsed >= LandingBounce.duration) {
          doneBounces.add(entry.key);
        }
      }
      for (final id in doneBounces) {
        landingBounces.remove(id);
      }
    }

    if (recoilImpulses.isNotEmpty) {
      final decay = exp(-18.0 * clampedDt);
      final doneRecoils = <GridCoord>[];
      for (final entry in recoilImpulses.entries) {
        entry.value.offsetCells = entry.value.offsetCells * decay;
        if (entry.value.offsetCells.distance < 0.004) {
          doneRecoils.add(entry.key);
        }
      }
      for (final c in doneRecoils) {
        recoilImpulses.remove(c);
      }
    }

    // 5. Stage completion celebratory pause + radial prism shatter & column-staggered drop-in
    if (stageTransitionPause > 0 && !engine.isGameOver) {
      stageTransitionPause -= clampedDt;
      if (stageTransitionPause <= 0) {
        stageTransitionPause = 0;
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = engine.grid[r][c];
            if (t != null) {
              _spawnShards(GridCoord(r, c), t.color.primaryColor, count: 4);
            }
          }
        }
        shockwaves.add(ShockwaveRing(
          centerCell: const Offset(4.0, 4.0),
          maxRadiusCells: 6.5,
          color: const Color(0xFFFFD54F),
          duration: 0.55,
        ));
        engine.completeStageTransition();
        _commitMetaTelemetry(stagesDelta: 1);
        displayStageRatio = 0.0;
        _lastHudStageRatio = 0.0;
        _inputQueue.clear();
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = engine.grid[r][c];
            if (t != null) {
              fallingTiles[t.id] = FallingTileAnim(
                tileId: t.id,
                col: c,
                currentRow: r - 8.5,
                targetRow: r,
                delayRemaining: c * 0.025 + (7 - r) * 0.01,
              );
            }
          }
        }
        _syncAudioConfig();
        hudNeedsRebuild = true;
      }
    }

    // 6. Active swaps
    if (!engine.isGameOver && _tickSwaps(clampedDt)) {
      hudNeedsRebuild = true;
    }

    // 7. Hit-stop flash & 100ms staggered special detonation chains
    if (!engine.isGameOver && _tickFlashes(clampedDt)) {
      hudNeedsRebuild = true;
      overlayNeedsRebuild = true;
    }

    // 8. Gravity drops & decoupled landing bounce
    if (!engine.isGameOver && _tickFalls(clampedDt)) {
      hudNeedsRebuild = true;
      overlayNeedsRebuild = true;
    }

    // 9. Particles, shockwaves, beams, lightning, popups, banners, tooltips, coin flip
    if (_tickEffects(clampedDt)) {
      hudNeedsRebuild = true;
      overlayNeedsRebuild = true;
    }

    // 10. Execute buffered swap only when safe & target columns are free
    if (_inputQueue.isNotEmpty &&
        !engine.isGameOver &&
        stageTransitionPause <= 0 &&
        engine.inputPenaltyLockRemaining <= 0) {
      final next = _inputQueue.first;
      if (!isColumnBusy(next.a.col) && !isColumnBusy(next.b.col)) {
        _inputQueue.removeAt(0);
        attemptSwap(next.a, next.b);
      }
    }

    _markDirty(hud: hudNeedsRebuild, overlay: overlayNeedsRebuild);
  }

  bool _tickSwaps(double dt) {
    if (engine.isGameOver) return false;
    var hudChanged = false;
    final completed = <ActiveSwapAnim>[];
    for (final swap in activeSwaps) {
      swap.elapsed += dt;
      if (swap.elapsed >= swap.duration) {
        completed.add(swap);
      }
    }

    for (final swap in completed) {
      if (swap.isValid) {
        activeSwaps.remove(swap);
        columnCascadeSteps[swap.a.col] = 0;
        columnCascadeSteps[swap.b.col] = 0;
        final waves = engine.resolveSwap(swap.a, swap.b, cascadeStepOverride: 0);
        if (waves.isNotEmpty) {
          _startDetonationWaves(
            waves,
            affectedCols: {swap.a.col, swap.b.col},
          );
          hudChanged = true;
        } else {
          _releaseIdleColumns({swap.a.col, swap.b.col});
        }
      } else if (!swap.reverting) {
        swap.reverting = true;
        swap.elapsed = 0.0;
        engine.performRawSwap(swap.a, swap.b);
        engine.registerInvalidSwap();
        _audio.playSound(SoundEffectType.invalidThud);
        _triggerHaptic(HapticFeedback.lightImpact);
        hudChanged = true;
      } else {
        activeSwaps.remove(swap);
        _releaseIdleColumns({swap.a.col, swap.b.col});
      }
    }
    return hudChanged;
  }

  void _startDetonationWaves(
    List<DetonationWave> waves, {
    required Set<int> affectedCols,
  }) {
    final wave0 = waves.first;
    final cols = <int>{...affectedCols};
    for (final w in waves) {
      for (final c in w.clearedCells) {
        cols.add(c.col);
      }
      for (final c in w.spawnedSpecials.keys) {
        cols.add(c.col);
      }
    }
    if (!engine.mode.allowsConcurrentInput) {
      for (var c = 0; c < 8; c++) {
        cols.add(c);
      }
    }
    lockedColumns.addAll(cols);

    var totalWavePts = 0;
    for (final w in waves) {
      totalWavePts += w.pointsAwarded;
    }
    if (totalWavePts >= 300) {
      scorePulseTimer = 0.24;
    }

    activeFlashes.add(HitStopFlash(
      cells: wave0.clearedCells,
      waves: waves,
      affectedCols: cols,
      hitStopSec: (wave0.hitStopMs / 1000.0).clamp(0.035, 0.12),
    ));
  }

  bool _tickFlashes(double dt) {
    if (engine.isGameOver) return false;
    var hudChanged = false;
    final finished = <HitStopFlash>[];
    for (final flash in activeFlashes) {
      flash.elapsed += dt;

      if (flash.inHitStop) {
        if (flash.elapsed >= flash.hitStopSec) {
          flash.inHitStop = false;
          _emitWaveVisualsAndAudio(flash.waves[0]);
          hudChanged = true;
          flash.waveIndex = 1;
          flash.staggerTimer = 0.0;
          if (flash.waveIndex >= flash.waves.length) {
            finished.add(flash);
          }
        }
      } else {
        flash.staggerTimer += dt;
        while (flash.waveIndex < flash.waves.length &&
            flash.staggerTimer >= 0.10) {
          flash.staggerTimer -= 0.10;
          _emitWaveVisualsAndAudio(flash.waves[flash.waveIndex]);
          hudChanged = true;
          flash.waveIndex++;
        }
        if (flash.waveIndex >= flash.waves.length) {
          finished.add(flash);
        }
      }
    }

    for (final done in finished) {
      activeFlashes.remove(done);
      final busyOtherCols = engine.mode.allowsConcurrentInput
          ? _computeBusyColumns(
              excludingSettledCols: done.affectedCols,
            )
          : const <int>{};
      final drops = engine.applyGravityAndRefill(
        onlyColumns: engine.mode.allowsConcurrentInput ? done.affectedCols : null,
        excludedCols: busyOtherCols,
      );
      if (drops.isNotEmpty) {
        _enqueueGravityDrops(drops);
      } else {
        if (_onDropsSettled(done.affectedCols)) hudChanged = true;
      }
    }
    return hudChanged;
  }

  void _enqueueGravityDrops(List<GravityDrop> drops) {
    final byCol = <int, List<GravityDrop>>{};
    for (final d in drops) {
      byCol.putIfAbsent(d.col, () => []).add(d);
    }
    final avgCol = byCol.keys.isEmpty
        ? 3.5
        : byCol.keys.reduce((a, b) => a + b) / byCol.length;

    for (final entry in byCol.entries) {
      final list = entry.value..sort((a, b) => b.toRow.compareTo(a.toRow));
      final colDelay = (entry.key - avgCol).abs() * 0.008;
      for (var i = 0; i < list.length; i++) {
        final d = list[i];
        fallingTiles[d.tileId] = FallingTileAnim(
          tileId: d.tileId,
          col: d.col,
          currentRow: d.fromRow,
          targetRow: d.toRow,
          delayRemaining: colDelay + i * 0.015,
        );
      }
    }
  }

  bool _tickFalls(double dt) {
    if (engine.isGameOver || fallingTiles.isEmpty) return false;

    const gravity = 46.0;
    const scrollUpSpeed = 14.5;
    final finishedIds = <int>[];
    final colsJustLanded = <int>{};
    var playedLandClink = false;
    var hudChanged = false;

    for (final entry in fallingTiles.entries) {
      final f = entry.value;
      if (f.delayRemaining > 0) {
        f.delayRemaining = max(0.0, f.delayRemaining - dt);
        continue;
      }
      if (f.isScrollUp) {
        f.currentRow -= scrollUpSpeed * dt;
        if (f.currentRow <= f.targetRow) {
          f.currentRow = f.targetRow.toDouble();
          finishedIds.add(entry.key);
          colsJustLanded.add(f.col);
        }
      } else {
        f.velocity += gravity * dt;
        f.currentRow += f.velocity * dt;
        if (f.currentRow >= f.targetRow) {
          f.currentRow = f.targetRow.toDouble();
          landingBounces[f.tileId] = LandingBounce(impactSpeed: f.velocity);
          _spawnLandingDust(f.col, f.targetRow);
          if (!playedLandClink) {
            _audio.playSound(SoundEffectType.landClink);
            playedLandClink = true;
          }
          finishedIds.add(entry.key);
          colsJustLanded.add(f.col);
        }
      }
    }

    for (final id in finishedIds) {
      fallingTiles.remove(id);
    }

    if (colsJustLanded.isNotEmpty) {
      final settledCols = colsJustLanded
          .where((c) => !fallingTiles.values.any((f) => f.col == c))
          .toSet();
      if (settledCols.isNotEmpty) {
        if (_onDropsSettled(settledCols)) hudChanged = true;
      }
    }
    return hudChanged;
  }

  bool _onDropsSettled(Set<int> cols) {
    if (engine.isGameOver) return false;
    var hudChanged = false;
    final prevCascade = engine.cascadeStep;

    if (engine.checkExcavationDepthScroll()) {
      _inputQueue.clear();
      if (_processEvents(engine.drainPendingEvents())) hudChanged = true;
      // If DepthScrollEvent didn't enqueue tiles, mark HUD changed cleanly.
      hudChanged = true;
    }

    if (fallingTiles.isNotEmpty && !engine.mode.allowsConcurrentInput) {
      return hudChanged;
    }

    final busyCols = engine.mode.allowsConcurrentInput
        ? _computeBusyColumns(excludingSettledCols: cols)
        : const <int>{};

    final canCheckCascade = engine.mode.allowsConcurrentInput
        ? !activeFlashes.any((f) => f.affectedCols.any(cols.contains)) &&
            !activeSwaps
                .any((s) => cols.contains(s.a.col) || cols.contains(s.b.col))
        : (activeSwaps.isEmpty &&
            activeFlashes.isEmpty &&
            fallingTiles.isEmpty);

    if (canCheckCascade) {
      var nextStep = engine.cascadeStep + 1;
      if (engine.mode.allowsConcurrentInput && cols.isNotEmpty) {
        nextStep = cols.map((c) => (columnCascadeSteps[c] ?? 0) + 1).reduce(max);
      }
      final cascadeWaves = engine.resolveCascadeMatches(
        stepOverride: nextStep,
        excludedCols: busyCols,
      );
      if (cascadeWaves.isNotEmpty) {
        for (final c in cols) {
          columnCascadeSteps[c] = nextStep;
        }
        _startDetonationWaves(cascadeWaves, affectedCols: cols);
        return true;
      }
    }

    _releaseIdleColumns({...cols, ...lockedColumns});
    if (isBoardFullyIdle &&
        activeSwaps.isEmpty &&
        activeFlashes.isEmpty &&
        fallingTiles.isEmpty) {
      final leftoverStep = max(1, engine.cascadeStep + 1);
      final leftoverWaves = engine.resolveCascadeMatches(
        stepOverride: leftoverStep,
        excludedCols: const {},
      );
      if (leftoverWaves.isNotEmpty) {
        final affected = <int>{};
        for (final w in leftoverWaves) {
          for (final c in w.clearedCells) {
            affected.add(c.col);
          }
        }
        _startDetonationWaves(leftoverWaves, affectedCols: affected);
        return true;
      }
    }
    if (engine.cascadeStep != prevCascade || isBoardFullyIdle) {
      hudChanged = true;
    }

    if (engine.stageJustCompleted && isBoardFullyIdle) {
      _inputQueue.clear();
      _enqueuePriorityBanner(
        ActiveBanner(
          text: 'STAGE ${engine.stage} CLEAR!',
          color: const Color(0xFFFFD54F),
        ),
      );
      _audio.playSound(SoundEffectType.stageClear);
      _triggerHaptic(HapticFeedback.mediumImpact);
      stageTransitionPause = 0.8;
      return true;
    }

    if (isBoardFullyIdle &&
        !engine.isGameOver &&
        engine.isCampaignObjectiveMet &&
        engine.movesRemaining > 0 &&
        !_bonusFinaleTriggered) {
      _bonusFinaleTriggered = true;
      final finaleWaves = engine.resolveBonusMovesFinale();
      if (finaleWaves.isNotEmpty) {
        _enqueuePriorityBanner(
          ActiveBanner(
            text: 'BONUS TIME!',
            color: const Color(0xFFFFD54F),
          ),
        );
        _audio.playSound(SoundEffectType.stageClear);
        _triggerHaptic(
          HapticFeedback.heavyImpact,
          pattern: GleamHapticPattern.stageClear,
        );
        _startDetonationWaves(
          finaleWaves,
          affectedCols: const {0, 1, 2, 3, 4, 5, 6, 7},
        );
        return true;
      }
    }

    if (isBoardFullyIdle && !engine.isGameOver) {
      final scrambled = engine.checkDeadlockAfterTurn();
      final turnEndEvents = engine.drainPendingEvents();
      if (turnEndEvents.isNotEmpty) {
        if (_processEvents(turnEndEvents)) hudChanged = true;
      }
      if (scrambled) {
        _inputQueue.clear();
        _enqueueBanner(
          ActiveBanner(
            text: 'BOARD REFRESHED',
            color: const Color(0xFF80D8FF),
          ),
        );
        hudChanged = true;
      }
      if (engine.isGameOver) {
        _onGameOver();
        hudChanged = true;
      } else {
        if (engine.mode == GameMode.classic) {
          if (engine.validMovesCached == 1 && !_warnedLastMove) {
            _warnedLastMove = true;
            _enqueueBanner(
              ActiveBanner(
                text: '1 MOVE LEFT!',
                color: const Color(0xFFFFB74D),
              ),
            );
            hudChanged = true;
            _markDirty(hud: true, overlay: true);
          } else if (engine.validMovesCached > 1) {
            _warnedLastMove = false;
          }
        }
        _commitMetaTelemetry();
        _syncAudioConfig();
      }
    } else if (engine.isGameOver) {
      _onGameOver();
      hudChanged = true;
    }

    return hudChanged;
  }

  void _onGameOver() {
    _inputQueue.clear();
    _clearDragState();
    selectedCell = null;
    armedBooster = null;
    activeSwaps.clear();
    activeFlashes.clear();
    fallingTiles.clear();
    lockedColumns.clear();
    columnCascadeSteps.clear();
    stageTransitionPause = 0.0;
    _audio.playSound(SoundEffectType.gameOver);
    _syncLiveHighScore();

    final prevBest = metaState.dailyChallengeBestScore;
    final lpGain = max(10, engine.score ~/ 150);
    final completionShards =
        (engine.score > 0 ? max(3, engine.score ~/ 600) : 1) +
            (isNewHighScore ? 10 : 0);
    runLpEarned = lpGain;
    runShardsEarned += completionShards;
    _commitMetaTelemetry(forceSave: true);
    final wonCampaign =
        engine.isCampaignStage && engine.gameOverReason == GameOverReason.campaignCleared;
    final lostCampaign =
        engine.isCampaignStage && engine.gameOverReason == GameOverReason.outOfMoves;
    lostStreakCount = lostCampaign ? metaState.prismStreak : 0;
    final nextCampaignStars = Map<int, int>.from(metaState.campaignStars);
    var firstTimeThreeStarShards = 0;
    var firstTimeThreeStarDice = 0;
    var advanceFrontier = false;
    if (wonCampaign) {
      final lvl = engine.campaignLevel;
      final blueprint = CampaignStageBlueprint.forLevel(lvl);
      final earnedStars = max(1, blueprint.starsForScore(engine.score));
      final prevStars = metaState.starsForStage(lvl);
      if (earnedStars > prevStars) {
        nextCampaignStars[lvl] = earnedStars;
        if (earnedStars == 3 && prevStars < 3) {
          firstTimeThreeStarShards = 15;
          firstTimeThreeStarDice = 2;
        }
      }
      advanceFrontier = lvl == metaState.campaignLevel;
    }
    final earnedDice =
        (wonCampaign ? 6 : (engine.score > 0 ? 3 : 1)) + firstTimeThreeStarDice;
    final earnedCoins = 120 + (engine.score ~/ 25) + (wonCampaign ? 280 : 0);
    final piggyCoinsAdd = 60 + (engine.score ~/ 120);
    final piggyShardsAdd = 4 + (engine.score ~/ 1200);
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (wonCampaign || engine.score >= 2500) {
      nextPacks.add(wonCampaign ? 2 : 1);
    }
    final prizeTokenAdd =
        wonCampaign ? 4 : (engine.score >= 1500 ? 2 : (engine.score > 0 ? 1 : 0));
    final guildStarAdd = wonCampaign ? 4 : (engine.score > 0 ? 1 : 0);
    final nextPartner = metaState.partnerMonument.copyWith(
      playerContribution: metaState.partnerMonument.playerContribution +
          max(15, engine.score ~/ 160),
      partnerContribution: metaState.partnerMonument.partnerContribution +
          socialService.rollPartnerAssist(),
    );

    if (wonCampaign) {
      _triggerHaptic(
        HapticFeedback.heavyImpact,
        pattern: GleamHapticPattern.stageClear,
      );
    }

    metaState = metaState.copyWith(
      shards: metaState.shards +
          completionShards +
          (wonCampaign ? 15 : 0) +
          firstTimeThreeStarShards,
      leaguePoints: metaState.leaguePoints + lpGain,
      dailyChallengeBestScore: engine.isDailyChallenge
          ? max(prevBest, engine.score)
          : prevBest,
      stats: metaState.stats.copyWith(
        gamesPlayed: metaState.stats.gamesPlayed + 1,
      ),
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + earnedDice,
        ruinCoins: metaState.expedition.ruinCoins + earnedCoins,
      ),
      pendingStickerPacks: nextPacks,
      campaignLevel: advanceFrontier
          ? metaState.campaignLevel + 1
          : metaState.campaignLevel,
      campaignStars: nextCampaignStars,
      prismStreak: wonCampaign
          ? min(3, metaState.prismStreak + 1)
          : (lostCampaign ? 0 : metaState.prismStreak),
      piggyBankCoins: min(
        MetaState.piggyBankCoinCap,
        metaState.piggyBankCoins + piggyCoinsAdd,
      ),
      piggyBankShards: min(
        MetaState.piggyBankShardCap,
        metaState.piggyBankShards + piggyShardsAdd,
      ),
      tournamentPoints: metaState.tournamentPoints + max(8, engine.score ~/ 250),
      partnerMonument: nextPartner,
      prizeDropTokens: metaState.prizeDropTokens + prizeTokenAdd,
      guildStars: metaState.guildStars + guildStarAdd,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    unawaited(_playGamesService.submitScore(engine.mode, engine.score));
    for (final a in AchievementDef.catalog) {
      if (a.statSelector(metaState.stats) >= a.targetValue) {
        unawaited(_playGamesService.unlockAchievement(a.id));
      }
    }
  }

  void _emitWaveVisualsAndAudio(DetonationWave wave) {
    for (final spawned in wave.spawnedSpecials.values) {
      spawnPopTimers[spawned.id] = 0.22;
    }
    if (!isLowFxActive && wave.spawnedSpecials.isNotEmpty) {
      for (final entry in wave.spawnedSpecials.entries) {
        final target = Offset(entry.key.col + 0.5, entry.key.row + 0.5);
        var count = 0;
        for (final src in wave.clearedCells) {
          if (src == entry.key) continue;
          forgeWisps.add(ForgeWisp(
            startCell: Offset(src.col + 0.5, src.row + 0.5),
            endCell: target,
            color: entry.value.color.highlightColor,
          ));
          if (++count >= 4) break;
        }
      }
    }
    _processEvents(wave.events);
  }

  bool _processEvents(List<GameEvent> events) {
    var overlayChanged = false;
    final lowFx = isLowFxActive;
    final maxPopups = lowFx ? 6 : 10;
    final maxWaves = lowFx ? 4 : 6;
    final maxBeams = lowFx ? 4 : 8;
    final maxArcs = lowFx ? 6 : 12;

    for (final ev in events) {
      switch (ev) {
        case TileShatterEvent():
          _spawnShards(
            ev.coord,
            ev.color,
            count: lowFx ? (ev.isSpecial ? 6 : 4) : (ev.isSpecial ? 10 : 6),
          );
          if (!lowFx) {
            _spawnPoolBurst(ev.coord, ev.color, isSpecial: ev.isSpecial);
          }
          if (ev.isSpecial) {
            _applyNeighborRecoil(ev.coord, strengthCells: 0.16, radius: 2);
          }
        case ScorePopupEvent():
          if (popups.length >= maxPopups) {
            popups.removeAt(0);
          }
          popups.add(FloatingScorePopup(
            posCell: Offset(ev.coord.col + 0.5, ev.coord.row + 0.5),
            text: '+${ev.points}',
            color: ev.color,
            isBig: ev.isBig,
            dxJitterCells: (_rng.nextDouble() - 0.5) * 0.34,
          ));
        case ShockwaveEvent():
          if (shockwaves.length >= maxWaves) {
            shockwaves.removeAt(0);
          }
          shockwaves.add(ShockwaveRing(
            centerCell: Offset(ev.center.col + 0.5, ev.center.row + 0.5),
            maxRadiusCells: ev.radiusCells,
            color: ev.color,
          ));
          if (!lowFx && ev.shakeIntensity >= 2.2) {
            if (activeShaderRipples.length >= 2) {
              activeShaderRipples.removeAt(0);
            }
            activeShaderRipples.add(ShaderRippleEffect(
              centerNorm: Offset(
                (ev.center.col + 0.5) / 8.0,
                (ev.center.row + 0.5) / 8.0,
              ),
              color: ev.color,
              strength: (ev.shakeIntensity / 5.0).clamp(0.35, 1.0),
            ));
          }
          cameraZoomPunch = max(
            cameraZoomPunch,
            1.0 + 0.011 * ev.shakeIntensity.clamp(1.0, 2.4),
          );
          cameraZoomNotifier.value = cameraZoomPunch;
          _applyNeighborRecoil(ev.center, strengthCells: 0.22, radius: 3);
          cameraShakeRemaining = 0.25;
          cameraShakeIntensity = max(cameraShakeIntensity, ev.shakeIntensity);
          if (ev.shakeIntensity >= 4.0) {
            _triggerHaptic(
              HapticFeedback.heavyImpact,
              pattern: GleamHapticPattern.megaBoomWave,
            );
          } else {
            _triggerHaptic(
              HapticFeedback.mediumImpact,
              pattern: GleamHapticPattern.matchPop,
            );
          }
        case CrossBeamEvent():
          if (beams.length >= maxBeams) {
            beams.removeAt(0);
          }
          beams.add(BeamFlash(
            centerCell: Offset(ev.center.col + 0.5, ev.center.row + 0.5),
            rowSpan: ev.rowSpan,
            colSpan: ev.colSpan,
            color: ev.color,
          ));
        case LightningArcEvent():
          if (lightnings.length >= maxArcs) {
            lightnings.removeAt(0);
          }
          lightnings.add(LightningFlash(
            originCell: Offset(ev.origin.col + 0.5, ev.origin.row + 0.5),
            targetCells: ev.targets
                .map((t) => Offset(t.col + 0.5, t.row + 0.5))
                .toList(),
            color: ev.color,
          ));
        case CascadeBannerEvent():
          _enqueueBanner(ActiveBanner(text: ev.text, color: ev.accentColor));
          overlayChanged = true;
        case HandEvaluatedEvent():
          if (ev.evaluation.wasCursed) {
            fateCoinOverlay = FateCoinOverlayState(
              banished: ev.curseDismissed,
              label:
                  ev.curseDismissed ? 'CURSE BANISHED!' : 'SKULL CLAIMED!',
            );
            overlayChanged = true;
          }
        case DepthScrollEvent():
          _inputQueue.clear();
          _enqueueBanner(
            ActiveBanner(
              text: 'DEPTH ${ev.depthMeters}m! +${ev.bonusSeconds}s',
              color: const Color(0xFF40E0FF),
            ),
          );
          _audio.playSound(SoundEffectType.stageClear);
          for (final d in ev.scrollDrops) {
            fallingTiles[d.tileId] = FallingTileAnim(
              tileId: d.tileId,
              col: d.col,
              currentRow: d.fromRow,
              targetRow: d.toRow,
              isScrollUp: true,
            );
          }
          overlayChanged = true;
        case IceCrackEvent():
          _audio.playSound(SoundEffectType.iceCrack);
          if (ev.isWarning) {
            cameraShakeRemaining = 0.2;
            cameraShakeIntensity = max(cameraShakeIntensity, 2.5);
          }
          final impactRow = (8 - max<int>(1, ev.newHeight)).clamp(0, 7).toInt();
          _spawnShards(
            GridCoord(impactRow, ev.col),
            const Color(0xFF80D8FF),
            count: ev.cleared ? 10 : 6,
          );
          overlayChanged = true;
        case DiscoveryTooltipEvent():
          activeTooltip = ActiveTooltip(
            message: ev.message,
            specialType: ev.specialType,
          );
          overlayChanged = true;
          _triggerHaptic(HapticFeedback.mediumImpact);
        case FeverSurgeEvent():
          metaState = metaState.copyWith(
            shards: metaState.shards + ev.bonusShards,
            xp: metaState.xp + 30,
          );
          runShardsEarned += ev.bonusShards;
          runXpEarned += 30;
          _telemetryDirty = true;
          _enqueueBanner(
            ActiveBanner(
              text: 'FEVER SURGE! +${ev.bonusShards} ✦',
              color: const Color(0xFFFFD54F),
            ),
          );
          _audio.playSound(SoundEffectType.prismaticZap);
          _triggerHaptic(HapticFeedback.heavyImpact);
          overlayChanged = true;
        case SeekerFlightEvent():
          if (seekerFlights.length >= 8) {
            seekerFlights.removeAt(0);
          }
          seekerFlights.add(ActiveSeekerFlight(
            startCell: Offset(ev.origin.col + 0.5, ev.origin.row + 0.5),
            endCell: Offset(ev.target.col + 0.5, ev.target.row + 0.5),
            color: ev.color,
          ));
          overlayChanged = true;
        case ResonanceOverdriveEvent():
          if (ev.activated) {
            cameraZoomPunch = max(cameraZoomPunch, 1.022);
            cameraZoomNotifier.value = cameraZoomPunch;
            shockwaves.add(ShockwaveRing(
              centerCell: const Offset(4.0, 4.0),
              maxRadiusCells: 5.5,
              color: const Color(0xFF40E0FF),
              duration: 0.48,
            ));
            _triggerHaptic(
              HapticFeedback.heavyImpact,
              pattern: GleamHapticPattern.megaBoomWave,
            );
          }
          overlayChanged = true;
        case BossHazardEvent():
          cameraShakeRemaining = 0.24;
          cameraShakeIntensity = max(cameraShakeIntensity, 3.2);
          for (final t in ev.targets) {
            shockwaves.add(ShockwaveRing(
              centerCell: Offset(t.col + 0.5, t.row + 0.5),
              maxRadiusCells: 1.6,
              color: const Color(0xFFFF5252),
            ));
          }
          _triggerHaptic(
            HapticFeedback.heavyImpact,
            pattern: GleamHapticPattern.invalidBuzz,
          );
          overlayChanged = true;
        case TurnTelemetryEvent():
          final prevStats = metaState.stats;
          final cascadeRank = ev.cascadeStep + 1;
          activeCascadePeak = max(activeCascadePeak, cascadeRank);
          if (ev.cascadeStep == 0) {
            flowStreak = flowTimer > 0.0 ? min(5, flowStreak + 1) : 1;
            flowTimer = 3.2;
          }
          final nextStats = prevStats.copyWith(
            totalGemsCleared: prevStats.totalGemsCleared + ev.gemsCleared,
            totalSpecialsForged:
                prevStats.totalSpecialsForged + ev.specialsForged,
            totalQuadsFormed: prevStats.totalQuadsFormed + ev.quadsFormed,
            maxCascade: max(prevStats.maxCascade, cascadeRank),
          );
          final nextMissions = metaState.missions.map((m) {
            switch (m.type) {
              case MissionType.clearGems:
                return m.copyWith(progress: m.progress + ev.gemsCleared);
              case MissionType.triggerSpecials:
                return m.copyWith(
                  progress: m.progress + ev.specialsTriggered,
                );
              case MissionType.reachCascade3:
                if (cascadeRank >= 3 && m.progress < m.target) {
                  return m.copyWith(progress: m.target);
                }
                return m;
              case MissionType.formQuadsOrLines:
                return m.copyWith(progress: m.progress + ev.quadsFormed);
              case MissionType.earnPoints:
                return m;
            }
          }).toList();
          final flowBonus = flowStreak >= 3 ? 2 : 0;
          final chargeGain = (ev.cascadeStep >= 2
                  ? 12
                  : (ev.cascadeStep == 1 ? 8 : 3)) +
              flowBonus;
          var nextCharge = metaState.spinCharge + chargeGain;
          var nextBonusSpins = metaState.pendingBonusSpins;
          if (nextCharge >= 100) {
            nextBonusSpins += nextCharge ~/ 100;
            nextCharge %= 100;
            _enqueueBanner(
              ActiveBanner(
                text: 'LUCKY SPIN READY! ✦',
                color: const Color(0xFFEA80FC),
              ),
            );
            overlayChanged = true;
          }
          final nextColorClears = Map<GemColor, int>.from(metaState.colorClears);
          for (final entry in ev.colorCounts.entries) {
            nextColorClears[entry.key] =
                (nextColorClears[entry.key] ?? 0) + entry.value;
          }
          final xpGain = ev.gemsCleared * 2;
          runGemsCleared += ev.gemsCleared;
          runSpecialsTriggered += ev.specialsTriggered;
          runShardsEarned += ev.goldenShards;
          runXpEarned += xpGain;
          metaState = metaState.copyWith(
            shards: metaState.shards + ev.goldenShards,
            xp: metaState.xp + xpGain,
            spinCharge: nextCharge,
            pendingBonusSpins: nextBonusSpins,
            stats: nextStats,
            missions: nextMissions,
            colorClears: nextColorClears,
          );
          _telemetryDirty = true;
        case SoundEffectEvent():
          if (ev.col != null) {
            _audio.playSoundSpatial(
              ev.type,
              cascadeStep: ev.cascadeStep,
              col: ev.col,
            );
          } else {
            _audio.playSound(ev.type, cascadeStep: ev.cascadeStep);
          }
          final hPat = switch (ev.type) {
            SoundEffectType.powerBlaster ||
            SoundEffectType.seekerLaunch =>
              GleamHapticPattern.matchPop,
            SoundEffectType.crossNova ||
            SoundEffectType.superNova ||
            SoundEffectType.prismaticZap ||
            SoundEffectType.overdriveSurge =>
              GleamHapticPattern.megaBoomWave,
            SoundEffectType.chainUnlock ||
            SoundEffectType.mirrorDeflect ||
            SoundEffectType.magmaHatch =>
              GleamHapticPattern.hammerBuild,
            SoundEffectType.stageClear => GleamHapticPattern.stageClear,
            SoundEffectType.iceCrack ||
            SoundEffectType.bossRoar =>
              GleamHapticPattern.invalidBuzz,
            _ => null,
          };
          if (hPat != null) {
            _triggerHaptic(() {}, pattern: hPat);
          }
      }
    }
    return overlayChanged;
  }

  void _enqueueBanner(ActiveBanner banner) {
    if (activeBanner == null) {
      activeBanner = banner;
      return;
    }
    if (activeBanner!.text == banner.text && _bannerQueue.isEmpty) {
      activeBanner!.age = 0.0;
      return;
    }
    if (_bannerQueue.length < 3) {
      _bannerQueue.add(banner);
    }
  }

  void _enqueuePriorityBanner(ActiveBanner banner) {
    _bannerQueue.clear();
    activeBanner = banner;
  }

  void _applyNeighborRecoil(
    GridCoord center, {
    double strengthCells = 0.14,
    int radius = 1,
  }) {
    for (var dr = -radius; dr <= radius; dr++) {
      for (var dc = -radius; dc <= radius; dc++) {
        if (dr == 0 && dc == 0) continue;
        final manhattan = dr.abs() + dc.abs();
        if (manhattan > radius + 1) continue;
        final pos = GridCoord(center.row + dr, center.col + dc);
        if (!pos.isValid || engine.grid[pos.row][pos.col] == null) continue;
        final dir = Offset(dc.toDouble(), dr.toDouble());
        final dist = max(1.0, dir.distance);
        final impulse = (dir / dist) * (strengthCells / (dist * dist));
        final existing = recoilImpulses[pos];
        if (existing != null) {
          existing.offsetCells += impulse;
        } else {
          recoilImpulses[pos] = RecoilImpulse(offsetCells: impulse);
        }
      }
    }
  }

  void _spawnPoolBurst(
    GridCoord coord,
    Color color, {
    required bool isSpecial,
  }) {
    final cx = coord.col + 0.5;
    final cy = coord.row + 0.5;
    final vfx = activeVfx;
    final primarySprite = switch (vfx) {
      VfxThemeId.crystalShards => ParticleSpriteKind.flare,
      VfxThemeId.stardustNova => ParticleSpriteKind.starBurst,
      VfxThemeId.royalConfetti => ParticleSpriteKind.star,
      VfxThemeId.arcaneRunes => ParticleSpriteKind.magic,
    };
    final count = isSpecial ? 7 : 3;
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * 2 * pi;
      final speed = (isSpecial ? 2.4 : 1.5) + _rng.nextDouble() * 2.8;
      particlePool.spawn(
        xCells: cx,
        yCells: cy,
        vxCells: cos(angle) * speed,
        vyCells: sin(angle) * speed - 1.2,
        sizeCellFrac: isSpecial
            ? (0.28 + _rng.nextDouble() * 0.20)
            : (0.20 + _rng.nextDouble() * 0.14),
        rotationRad: _rng.nextDouble() * pi,
        vRotRad: (_rng.nextDouble() - 0.5) * 10.0,
        tint: i.isEven ? Color.lerp(color, Colors.white, 0.35)! : color,
        lifeSec: 0.38 + _rng.nextDouble() * 0.24,
        gravityCells: vfx == VfxThemeId.royalConfetti ? 6.8 : 9.0,
        spriteKind: i == 0 && isSpecial
            ? ParticleSpriteKind.spark
            : primarySprite,
        isAdditive: vfx != VfxThemeId.royalConfetti,
      );
    }
  }

  void _spawnShards(GridCoord coord, Color color, {int count = 7}) {
    final maxShards = isLowFxActive ? 32 : 70;
    if (shards.length >= maxShards) {
      final dropCount = min(shards.length, count);
      shards.removeRange(0, dropCount);
    }
    final cx = coord.col + 0.5;
    final cy = coord.row + 0.5;
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * 2 * pi;
      final speed = 1.8 + _rng.nextDouble() * 3.4;
      shards.add(CrystalShardParticle(
        xCells: cx,
        yCells: cy,
        vxCells: cos(angle) * speed,
        vyCells: sin(angle) * speed - 1.4,
        sizeCellFrac: 0.09 + _rng.nextDouble() * 0.08,
        rotation: _rng.nextDouble() * pi,
        vRot: (_rng.nextDouble() - 0.5) * 14.0,
        color: color,
        maxLife: 0.45 + _rng.nextDouble() * 0.25,
      ));
    }
  }

  void _spawnLandingDust(int col, int row) {
    final maxShards = isLowFxActive ? 32 : 70;
    if (shards.length >= maxShards) return;
    final cx = col + 0.5;
    final cy = row + 0.92;
    final dustCount = isLowFxActive ? 2 : 3;
    for (var i = 0; i < dustCount; i++) {
      final dir = (i == 0 ? -1.0 : (i == 1 ? 1.0 : 0.0));
      shards.add(CrystalShardParticle(
        xCells: cx + dir * 0.12,
        yCells: cy,
        vxCells: dir * 0.9,
        vyCells: -(0.4 + _rng.nextDouble() * 0.35),
        sizeCellFrac: 0.05,
        rotation: 0,
        vRot: 4.0,
        color: Colors.white70,
        maxLife: 0.22,
      ));
    }
  }

  bool _tickEffects(double dt) {
    var overlayChanged = false;
    final hadRipples = activeShaderRipples.isNotEmpty;
    const gravityCells = 12.0;
    for (final s in shards) {
      s.life += dt;
      s.vyCells += gravityCells * dt;
      s.xCells += s.vxCells * dt;
      s.yCells += s.vyCells * dt;
      s.rotation += s.vRot * dt;
    }
    shards.removeWhere((s) => !s.isAlive);
    particlePool.tick(dt);

    for (final r in activeShaderRipples) {
      r.age += dt;
    }
    activeShaderRipples.removeWhere((r) => !r.isAlive);
    if (hadRipples != activeShaderRipples.isNotEmpty) {
      overlayChanged = true;
    }

    for (final w in forgeWisps) {
      w.age += dt;
    }
    forgeWisps.removeWhere((w) => !w.isAlive);

    for (final sf in seekerFlights) {
      sf.age += dt;
    }
    seekerFlights.removeWhere((sf) => !sf.isAlive);

    for (final w in shockwaves) {
      w.age += dt;
    }
    shockwaves.removeWhere((w) => !w.isAlive);

    for (final b in beams) {
      b.age += dt;
    }
    beams.removeWhere((b) => !b.isAlive);

    for (final l in lightnings) {
      l.age += dt;
    }
    lightnings.removeWhere((l) => !l.isAlive);

    for (final p in popups) {
      p.age += dt;
    }
    popups.removeWhere((p) => !p.isAlive);

    if (activeBanner != null) {
      activeBanner!.age += dt;
      if (_bannerQueue.isNotEmpty &&
          activeBanner!.age >= ActiveBanner.minQueueHold) {
        activeBanner = _bannerQueue.removeAt(0);
        overlayChanged = true;
      } else if (activeBanner!.age >= ActiveBanner.duration) {
        activeBanner =
            _bannerQueue.isNotEmpty ? _bannerQueue.removeAt(0) : null;
        overlayChanged = true;
      }
    } else if (_bannerQueue.isNotEmpty) {
      activeBanner = _bannerQueue.removeAt(0);
      overlayChanged = true;
    }

    if (activeTooltip != null) {
      activeTooltip!.age += dt;
      if (activeTooltip!.age >= ActiveTooltip.duration) {
        activeTooltip = null;
        overlayChanged = true;
      }
    }

    if (fateCoinOverlay != null) {
      fateCoinOverlay!.age += dt;
      if (fateCoinOverlay!.age >= FateCoinOverlayState.duration) {
        fateCoinOverlay = null;
        overlayChanged = true;
      }
    }

    return overlayChanged;
  }

  void _commitMetaTelemetry({int stagesDelta = 0, bool forceSave = false}) {
    final scoreDelta = max(0, engine.score - _runScoreCommitted);
    if (scoreDelta == 0 && stagesDelta == 0 && !_telemetryDirty && !forceSave) {
      return;
    }
    _runScoreCommitted += scoreDelta;
    _telemetryDirty = false;

    final nextMissions = metaState.missions.map((m) {
      if (m.type == MissionType.earnPoints && scoreDelta > 0) {
        return m.copyWith(progress: m.progress + scoreDelta);
      }
      return m;
    }).toList();

    final xpGain = (scoreDelta ~/ 40);
    metaState = metaState.copyWith(
      xp: metaState.xp + xpGain,
      stats: metaState.stats.copyWith(
        totalScore: metaState.stats.totalScore + scoreDelta,
        stagesCleared: metaState.stats.stagesCleared + stagesDelta,
      ),
      missions: nextMissions,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
  }

  Future<bool> buyBooster(BoosterType type) async {
    if (metaState.shards < type.shardCost) return false;
    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    nextBoosters[type] = (nextBoosters[type] ?? 0) + 1;
    metaState = metaState.copyWith(
      shards: metaState.shards - type.shardCost,
      boosters: nextBoosters,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(HapticFeedback.selectionClick);
    _markDirty(hud: true);
    return true;
  }

  Future<bool> buySkin(GemSkinId skin) async {
    if (metaState.unlockedSkins.contains(skin)) {
      equipSkin(skin);
      return true;
    }
    if (metaState.shards < skin.shardCost) return false;
    metaState = metaState.copyWith(
      shards: metaState.shards - skin.shardCost,
      unlockedSkins: {...metaState.unlockedSkins, skin},
      equippedSkin: skin,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipSkin(GemSkinId skin) {
    if (!metaState.unlockedSkins.contains(skin)) return;
    metaState = metaState.copyWith(equippedSkin: skin);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true);
  }

  Future<bool> buyTheme(BoardThemeId theme) async {
    if (metaState.unlockedThemes.contains(theme)) {
      equipTheme(theme);
      return true;
    }
    if (metaState.shards < theme.shardCost) return false;
    trialTheme = null;
    metaState = metaState.copyWith(
      shards: metaState.shards - theme.shardCost,
      unlockedThemes: {...metaState.unlockedThemes, theme},
      equippedTheme: theme,
    );
    await _metaRepository.saveMetaState(metaState);
    unawaited(_syncAudioConfig());
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipTheme(BoardThemeId theme) {
    if (!metaState.unlockedThemes.contains(theme)) return;
    trialTheme = null;
    metaState = metaState.copyWith(equippedTheme: theme);
    unawaited(_metaRepository.saveMetaState(metaState));
    unawaited(_syncAudioConfig());
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyPawn(PawnSkinId pawn) async {
    if (metaState.unlockedPawns.contains(pawn)) {
      equipPawn(pawn);
      return true;
    }
    if (metaState.shards < pawn.shardCost) return false;
    trialPawn = null;
    metaState = metaState.copyWith(
      shards: metaState.shards - pawn.shardCost,
      unlockedPawns: {...metaState.unlockedPawns, pawn},
      equippedPawn: pawn,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipPawn(PawnSkinId pawn) {
    if (!metaState.unlockedPawns.contains(pawn)) return;
    trialPawn = null;
    metaState = metaState.copyWith(equippedPawn: pawn);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyDiceSkin(DiceSkinId skin) async {
    if (metaState.unlockedDiceSkins.contains(skin)) {
      equipDiceSkin(skin);
      return true;
    }
    if (metaState.shards < skin.shardCost) return false;
    trialDiceSkin = null;
    metaState = metaState.copyWith(
      shards: metaState.shards - skin.shardCost,
      unlockedDiceSkins: {...metaState.unlockedDiceSkins, skin},
      equippedDiceSkin: skin,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.diceClatter,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipDiceSkin(DiceSkinId skin) {
    if (!metaState.unlockedDiceSkins.contains(skin)) return;
    trialDiceSkin = null;
    metaState = metaState.copyWith(equippedDiceSkin: skin);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyVfxTheme(VfxThemeId vfx) async {
    if (metaState.unlockedVfxThemes.contains(vfx)) {
      equipVfxTheme(vfx);
      return true;
    }
    if (metaState.shards < vfx.shardCost) return false;
    trialVfxTheme = null;
    metaState = metaState.copyWith(
      shards: metaState.shards - vfx.shardCost,
      unlockedVfxThemes: {...metaState.unlockedVfxThemes, vfx},
      equippedVfxTheme: vfx,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.matchPop,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipVfxTheme(VfxThemeId vfx) {
    if (!metaState.unlockedVfxThemes.contains(vfx)) return;
    trialVfxTheme = null;
    metaState = metaState.copyWith(equippedVfxTheme: vfx);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyAvatar(AvatarId avatar) async {
    if (metaState.unlockedAvatars.contains(avatar)) {
      equipAvatar(avatar);
      return true;
    }
    if (metaState.shards < avatar.shardCost) return false;
    metaState = metaState.copyWith(
      shards: metaState.shards - avatar.shardCost,
      unlockedAvatars: {...metaState.unlockedAvatars, avatar},
      equippedAvatar: avatar,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipAvatar(AvatarId avatar) {
    if (!metaState.unlockedAvatars.contains(avatar)) return;
    metaState = metaState.copyWith(equippedAvatar: avatar);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyTitle(PlayerTitleId title) async {
    if (metaState.unlockedTitles.contains(title)) {
      equipTitle(title);
      return true;
    }
    if (metaState.shards < title.shardCost) return false;
    metaState = metaState.copyWith(
      shards: metaState.shards - title.shardCost,
      unlockedTitles: {...metaState.unlockedTitles, title},
      equippedTitle: title,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipTitle(PlayerTitleId title) {
    if (!metaState.unlockedTitles.contains(title)) return;
    metaState = metaState.copyWith(equippedTitle: title);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
  }

  Future<bool> buyBackdrop(SanctuaryBackdropId backdrop) async {
    if (metaState.unlockedBackdrops.contains(backdrop)) {
      equipBackdrop(backdrop);
      return true;
    }
    if (metaState.shards < backdrop.shardCost) return false;
    trialBackdrop = null;
    metaState = metaState.copyWith(
      shards: metaState.shards - backdrop.shardCost,
      unlockedBackdrops: {...metaState.unlockedBackdrops, backdrop},
      equippedBackdrop: backdrop,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void equipBackdrop(SanctuaryBackdropId backdrop) {
    if (!metaState.unlockedBackdrops.contains(backdrop)) return;
    trialBackdrop = null;
    metaState = metaState.copyWith(equippedBackdrop: backdrop);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
  }

  bool redrawHandCard(int slotIndex) {
    if (!engine.redrawHandCard(slotIndex)) return false;
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true);
    return true;
  }

  bool bankCurrentHandEarly() {
    if (!engine.bankCurrentHandEarly()) return false;
    final evs = engine.drainPendingEvents();
    if (evs.isNotEmpty) _processEvents(evs);
    _audio.playSound(SoundEffectType.coinBurst);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.coinTick,
    );
    _commitMetaTelemetry();
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool purifyCursedRank() {
    if (!engine.purifyCursedRank()) return false;
    final evs = engine.drainPendingEvents();
    if (evs.isNotEmpty) _processEvents(evs);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<bool> rescueCampaignStreakWithShards() async {
    if (lostStreakCount <= 0 || metaState.shards < streakRescueShardCost) {
      return false;
    }
    final rescued = lostStreakCount.clamp(1, 3);
    lostStreakCount = 0;
    metaState = metaState.copyWith(
      shards: metaState.shards - streakRescueShardCost,
      prismStreak: rescued,
    );
    await _metaRepository.saveMetaState(metaState);
    if (_disposed) return true;
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<int> claimDailyStreak([DateTime? now]) async {
    if (!metaState.canClaimDailyReward(now)) return 0;
    final today = MetaState.todayKey(now);
    final yesterday = MetaState.todayKey(
      (now ?? DateTime.now()).toUtc().subtract(const Duration(days: 1)),
    );
    var nextFreezes = metaState.streakFreezeCount;
    int nextStreak;
    if (metaState.lastClaimDateKey == yesterday) {
      nextStreak = (metaState.currentStreak % 7) + 1;
    } else if (metaState.currentStreak > 0 && nextFreezes > 0) {
      nextFreezes--;
      nextStreak = (metaState.currentStreak % 7) + 1;
    } else {
      nextStreak = 1;
    }
    final reward = MetaState.dailyStreakShards[
        (nextStreak - 1).clamp(0, MetaState.dailyStreakShards.length - 1)];

    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    if (nextStreak == 3) {
      nextBoosters[BoosterType.hammer] =
          (nextBoosters[BoosterType.hammer] ?? 0) + 1;
    } else if (nextStreak == 7) {
      nextBoosters[BoosterType.novaWand] =
          (nextBoosters[BoosterType.novaWand] ?? 0) + 1;
      nextFreezes++;
    }

    metaState = metaState.copyWith(
      shards: metaState.shards + reward,
      currentStreak: nextStreak,
      lastClaimDateKey: today,
      streakFreezeCount: nextFreezes,
      boosters: nextBoosters,
      xp: metaState.xp + 25,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true);
    return reward;
  }

  Future<int> claimMission(String missionId) async {
    var reward = 0;
    final updated = metaState.missions.map((m) {
      if (m.id == missionId && m.isComplete && !m.claimed) {
        reward = m.rewardShards;
        return m.copyWith(claimed: true);
      }
      return m;
    }).toList();
    if (reward == 0) return 0;

    metaState = metaState.copyWith(
      shards: metaState.shards + reward,
      xp: metaState.xp + 40,
      missions: updated,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true);
    return reward;
  }

  Future<int> claimAchievement(String achievementId) async {
    if (metaState.claimedAchievements.contains(achievementId)) return 0;
    AchievementDef? def;
    for (final a in AchievementDef.catalog) {
      if (a.id == achievementId) {
        def = a;
        break;
      }
    }
    if (def == null || def.statSelector(metaState.stats) < def.targetValue) {
      return 0;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + def.rewardShards,
      xp: metaState.xp + 60,
      claimedAchievements: {...metaState.claimedAchievements, achievementId},
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true);
    return def.rewardShards;
  }

  Future<int> claimSeasonTier(int levelRequired) async {
    if (metaState.claimedSeasonTiers.contains(levelRequired) ||
        metaState.level < levelRequired) {
      return 0;
    }
    SeasonRewardTier? tier;
    for (final t in SeasonRewardTier.catalog) {
      if (t.levelRequired == levelRequired) {
        tier = t;
        break;
      }
    }
    if (tier == null) return 0;

    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    if (tier.boosterReward != null) {
      nextBoosters[tier.boosterReward!] =
          (nextBoosters[tier.boosterReward!] ?? 0) + 1;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + tier.rewardShards,
      boosters: nextBoosters,
      pendingBonusSpins: metaState.pendingBonusSpins + tier.bonusSpinReward,
      streakFreezeCount: metaState.streakFreezeCount + tier.streakFreezeReward,
      claimedSeasonTiers: {...metaState.claimedSeasonTiers, levelRequired},
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true);
    return tier.rewardShards;
  }

  bool claimCampaignStarChest(int threshold) {
    if (threshold != 15 && threshold != 30 && threshold != 45) {
      return false;
    }
    if (metaState.claimedCampaignStarChests.contains(threshold) ||
        metaState.totalCampaignStars < threshold) {
      return false;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + 25,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + 4,
      ),
      claimedCampaignStarChests: {
        ...metaState.claimedCampaignStarChests,
        threshold,
      },
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true);
    return true;
  }

  Future<int> claimColorMastery(GemColor color, int tierIndex) async {
    if (tierIndex < 0 || tierIndex >= ColorMasteryCatalog.targets.length) {
      return 0;
    }
    final key = ColorMasteryCatalog.milestoneKey(color, tierIndex);
    if (metaState.claimedColorMilestones.contains(key)) return 0;
    final target = ColorMasteryCatalog.targets[tierIndex];
    if (metaState.colorClearCount(color) < target) return 0;

    final reward = ColorMasteryCatalog.rewards[tierIndex];
    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    if (tierIndex == 1) {
      nextBoosters[BoosterType.shuffle] =
          (nextBoosters[BoosterType.shuffle] ?? 0) + 1;
    } else if (tierIndex == 2) {
      nextBoosters[BoosterType.novaWand] =
          (nextBoosters[BoosterType.novaWand] ?? 0) + 1;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + reward,
      xp: metaState.xp + 35,
      boosters: nextBoosters,
      claimedColorMilestones: {...metaState.claimedColorMilestones, key},
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true);
    return reward;
  }

  ({String label, int rewardShards, BoosterType? booster})? spinLuckyWheelSync([
    DateTime? now,
  ]) {
    if (!metaState.canFreeSpin(now)) return null;
    final res = _rollWheelSlice();
    final useBonusSpin = metaState.pendingBonusSpins > 0;
    _applyWheelReward(
      res,
      dateKey: useBonusSpin
          ? metaState.lastFreeSpinDateKey
          : MetaState.todayKey(now),
      consumeBonusSpin: useBonusSpin,
    );
    return res;
  }

  Future<({String label, int rewardShards, BoosterType? booster})?>
      spinLuckyWheel({bool useAd = false, DateTime? now}) async {
    if (!useAd) {
      if (!metaState.canFreeSpin(now)) return null;
      final res = _rollWheelSlice();
      final useBonusSpin = metaState.pendingBonusSpins > 0;
      _applyWheelReward(
        res,
        dateKey: useBonusSpin
            ? metaState.lastFreeSpinDateKey
            : MetaState.todayKey(now),
        consumeBonusSpin: useBonusSpin,
      );
      await _metaRepository.saveMetaState(metaState);
      return res;
    }
    final granted = await _adService.showRewardedAd(
      RewardPlacement.wheelBonusSpin,
      vipAdFree: metaState.vipAdFree,
    );
    if (_disposed || !granted) return null;
    final res = _rollWheelSlice();
    _applyWheelReward(res, dateKey: metaState.lastFreeSpinDateKey);
    await _metaRepository.saveMetaState(metaState);
    if (_disposed) return res;
    return res;
  }

  ({String label, int rewardShards, BoosterType? booster}) _rollWheelSlice() {
    const slices = [
      (label: '+20 Shards', rewardShards: 20, booster: null),
      (label: '+35 Shards', rewardShards: 35, booster: null),
      (label: '+60 Shards', rewardShards: 60, booster: null),
      (label: '+1 Hammer', rewardShards: 10, booster: BoosterType.hammer),
      (label: '+1 Shuffle', rewardShards: 10, booster: BoosterType.shuffle),
      (label: '+1 Nova Wand', rewardShards: 15, booster: BoosterType.novaWand),
      (label: 'JACKPOT +100 ✦', rewardShards: 100, booster: null),
    ];
    return slices[_rng.nextInt(slices.length)];
  }

  void _applyWheelReward(
    ({String label, int rewardShards, BoosterType? booster}) res, {
    required String dateKey,
    bool consumeBonusSpin = false,
  }) {
    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    if (res.booster != null) {
      nextBoosters[res.booster!] = (nextBoosters[res.booster!] ?? 0) + 1;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + res.rewardShards,
      boosters: nextBoosters,
      lastFreeSpinDateKey: dateKey,
      pendingBonusSpins: consumeBonusSpin
          ? max(0, metaState.pendingBonusSpins - 1)
          : metaState.pendingBonusSpins,
      xp: metaState.xp + 20,
    );
    _audio.playSound(SoundEffectType.prismaticZap);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true);
  }

  Future<bool> activateSkinTrial(GemSkinId skin) async {
    final ok = await _adService.showRewardedAd(
      RewardPlacement.vaultFreeShards,
      vipAdFree: metaState.vipAdFree,
    );
    if (_disposed || !ok) return false;
    trialSkin = skin;
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<bool> activateThemeTrial(BoardThemeId theme) async {
    final ok = await _adService.showRewardedAd(
      RewardPlacement.vaultFreeShards,
      vipAdFree: metaState.vipAdFree,
    );
    if (_disposed || !ok) return false;
    trialTheme = theme;
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<void> setFxQuality(String quality) async {
    final normalized =
        (quality == 'high' || quality == 'smooth') ? quality : 'auto';
    settings = settings.copyWith(fxQuality: normalized);
    _adaptiveLowFx = false;
    _slowFrameStreak = 0;
    await _repository.saveSettings(settings);
    if (_disposed) return;
    _markDirty(hud: true, overlay: true);
  }

  Future<void> setSafeMode(bool enabled) async {
    await _crashShield.setSafeMode(enabled);
    if (_disposed) return;
    _audio.safeMode = enabled;
    _haptic.safeMode = enabled;
    unawaited(_syncAudioConfig());
    _markDirty(hud: true, overlay: true);
  }

  Future<PurchaseOutcome> purchaseStoreProduct(StoreProductItem item) async {
    if (item.isStarterBundle && metaState.starterPackPurchased) {
      return const PurchaseOutcome(
        success: false,
        usedSandboxFallback: true,
        message: 'Starter Bundle already unlocked.',
      );
    }
    final outcome = await _billingService.purchase(item);
    if (_disposed) return outcome;
    if (outcome.success && outcome.usedSandboxFallback) {
      _applyPurchasedSku(item.sku);
    }
    return outcome;
  }

  void _applyPurchasedSku(String sku) {
    StoreProductItem? item;
    for (final p in StoreProductItem.catalog) {
      if (p.sku == sku) {
        item = p;
        break;
      }
    }
    if (item == null) return;
    if (item.isStarterBundle && metaState.starterPackPurchased) return;
    if (item.grantsVipAdFree && metaState.vipAdFree) return;
    if (item.grantsRoyalPass && metaState.royalPassOwned) return;

    final nextBoosters = Map<BoosterType, int>.from(metaState.boosters);
    if (item.hammerGrant > 0) {
      nextBoosters[BoosterType.hammer] =
          (nextBoosters[BoosterType.hammer] ?? 0) + item.hammerGrant;
    }
    if (item.shuffleGrant > 0) {
      nextBoosters[BoosterType.shuffle] =
          (nextBoosters[BoosterType.shuffle] ?? 0) + item.shuffleGrant;
    }
    if (item.wandGrant > 0) {
      nextBoosters[BoosterType.novaWand] =
          (nextBoosters[BoosterType.novaWand] ?? 0) + item.wandGrant;
    }

    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (item.packTierGrant > 0) {
      for (var i = 0; i < item.packCountGrant; i++) {
        nextPacks.add(item.packTierGrant);
      }
    }
    final piggyCoinsBonus = item.isPiggyBankBreak ? metaState.piggyBankCoins : 0;
    final piggyShardsBonus = item.isPiggyBankBreak ? metaState.piggyBankShards : 0;

    metaState = metaState.copyWith(
      shards: metaState.shards + item.shardGrant + piggyShardsBonus,
      boosters: nextBoosters,
      vipAdFree: metaState.vipAdFree || item.grantsVipAdFree,
      royalPassOwned: metaState.royalPassOwned || item.grantsRoyalPass,
      starterPackPurchased:
          metaState.starterPackPurchased || item.isStarterBundle,
      xp: metaState.xp + 50,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + item.diceGrant,
        ruinCoins: metaState.expedition.ruinCoins + item.coinGrant + piggyCoinsBonus,
      ),
      pendingStickerPacks: nextPacks,
      stickerAlbum: item.wildStickerGrant > 0
          ? metaState.stickerAlbum.copyWith(
              wildStickers:
                  metaState.stickerAlbum.wildStickers + item.wildStickerGrant,
            )
          : metaState.stickerAlbum,
      piggyBankCoins: item.isPiggyBankBreak ? 0 : metaState.piggyBankCoins,
      piggyBankShards: item.isPiggyBankBreak ? 0 : metaState.piggyBankShards,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
  }

  // --- Ancient Ruins Board (Expedition) & Live-Ops Actions ---

  void setExpeditionMultiplier(int mult) {
    if (!ExpeditionBoardCatalog.allowedMultipliers.contains(mult)) return;
    metaState = metaState.copyWith(
      expedition: metaState.expedition.copyWith(diceMultiplier: mult),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.selectTick,
    );
    _markDirty(hud: true, overlay: true);
  }

  RollOutcome? rollExpeditionDice({int? forceDieA, int? forceDieB}) {
    final res = expeditionController.rollDice(
      metaState.expedition,
      forceDieA: forceDieA,
      forceDieB: forceDieB,
    );
    if (res == null) return null;

    final outcome = res.outcome;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (outcome.stickerPackTier > 0) {
      nextPacks.add(outcome.stickerPackTier);
    }

    metaState = metaState.copyWith(
      shards: metaState.shards + outcome.shardsDelta,
      expedition: res.nextState,
      pendingStickerPacks: nextPacks,
      tournamentPoints:
          metaState.tournamentPoints + max(2, outcome.multiplier * 2),
      prizeDropTokens:
          metaState.prizeDropTokens + (outcome.isDoubles ? 3 : 1),
      xp: metaState.xp + 12,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(
      outcome.isDoubles
          ? SoundEffectType.stageClear
          : SoundEffectType.swapWhoosh,
    );
    _triggerHaptic(
      outcome.isDoubles
          ? HapticFeedback.heavyImpact
          : HapticFeedback.selectionClick,
      pattern: outcome.isDoubles
          ? GleamHapticPattern.stageClear
          : GleamHapticPattern.diceClatter,
    );
    _markDirty(hud: true, overlay: true);
    return outcome;
  }

  LandmarkUpgradeResult upgradeExpeditionLandmark(int index) {
    final rush = metaState.isLandmarkRushActive();
    final res = expeditionController.upgradeLandmark(
      metaState.expedition,
      index,
      rushDiscount: rush,
    );
    if (!res.success) return res;

    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (res.completedWholeBiome) {
      nextPacks.add(3);
    }
    final nextRushUntil = res.completedWholeBiome
        ? DateTime.now().millisecondsSinceEpoch + 15 * 60 * 1000
        : metaState.landmarkRushUntilEpochMs;

    metaState = metaState.copyWith(
      shards: metaState.shards + res.shardsEarned,
      expedition: res.nextState,
      pendingStickerPacks: nextPacks,
      tournamentPoints: metaState.tournamentPoints +
          (res.completedWholeBiome ? 50 : 10),
      prizeDropTokens:
          metaState.prizeDropTokens + (res.completedWholeBiome ? 8 : 3),
      guildStars: metaState.guildStars + (res.completedWholeBiome ? 8 : 3),
      landmarkRushUntilEpochMs: nextRushUntil,
      xp: metaState.xp + (res.completedWholeBiome ? 80 : 18),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(
      res.completedWholeBiome
          ? SoundEffectType.stageClear
          : SoundEffectType.hammerBuild,
    );
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: res.completedWholeBiome
          ? GleamHapticPattern.stageClear
          : GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return res;
  }

  Future<bool> repairDamagedLandmarkWithCoins(int index) async {
    if (index < 0 ||
        index >= 5 ||
        !metaState.expedition.damagedLandmarks.contains(index)) {
      return false;
    }
    const flatCoinRepairCost = 250;
    if (metaState.expedition.ruinCoins < flatCoinRepairCost) return false;
    final nextDamaged = Set<int>.from(metaState.expedition.damagedLandmarks)
      ..remove(index);
    metaState = metaState.copyWith(
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins - flatCoinRepairCost,
        damagedLandmarks: nextDamaged,
        ruinsNetWorth: metaState.expedition.ruinsNetWorth + 15,
      ),
      shards: metaState.shards + 8,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.hammerBuild);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<int> claimRoyalPassTier(int levelRequired) async {
    if (!metaState.royalPassOwned ||
        metaState.claimedRoyalTiers.contains(levelRequired) ||
        metaState.level < levelRequired) {
      return 0;
    }
    SeasonRewardTier? tier;
    for (final t in SeasonRewardTier.catalog) {
      if (t.levelRequired == levelRequired) {
        tier = t;
        break;
      }
    }
    if (tier == null) return 0;
    final bonusShards = tier.rewardShards + 25;
    final bonusCoins = levelRequired * 120;
    final bonusDice = 6 + levelRequired;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (levelRequired >= 5) {
      nextPacks.add(levelRequired >= 12 ? 3 : 2);
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + bonusShards,
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins + bonusCoins,
        dice: metaState.expedition.dice + bonusDice,
      ),
      pendingStickerPacks: nextPacks,
      claimedRoyalTiers: {...metaState.claimedRoyalTiers, levelRequired},
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return bonusShards;
  }

  bool claimPrizeDropStage(int stage) {
    if (stage < metaState.prizeDropClaimedStage) return false;
    PrizeDropMilestone? def;
    for (final p in PrizeDropMilestone.catalog) {
      if (p.stage == stage) {
        def = p;
        break;
      }
    }
    if (def == null || metaState.prizeDropTokens < def.tokensRequired) {
      return false;
    }
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (def.rewardPackTier > 0) {
      nextPacks.add(def.rewardPackTier);
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + def.rewardShards,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + def.rewardDice,
        ruinCoins: metaState.expedition.ruinCoins + def.rewardCoins,
      ),
      pendingStickerPacks: nextPacks,
      prizeDropClaimedStage: max(metaState.prizeDropClaimedStage, stage + 1),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  ({int tokensAdded, int coinsAdded, int shardsAdded})? spinPrizeDropPeg({
    int tokenShardCost = 20,
  }) {
    if (metaState.shards < tokenShardCost) return null;
    final tokensAdded = 8 + _rng.nextInt(9);
    final coinsAdded = 140 + _rng.nextInt(180);
    final shardsAdded = _rng.nextInt(6) == 0 ? 12 : 4;
    metaState = metaState.copyWith(
      shards: metaState.shards - tokenShardCost + shardsAdded,
      prizeDropTokens: metaState.prizeDropTokens + tokensAdded,
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins + coinsAdded,
      ),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.coinBurst);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.coinTick,
    );
    _markDirty(hud: true, overlay: true);
    return (
      tokensAdded: tokensAdded,
      coinsAdded: coinsAdded,
      shardsAdded: shardsAdded,
    );
  }

  Future<bool> breakPiggyBankWithShards({int shardCost = 95}) async {
    if (metaState.shards < shardCost ||
        (metaState.piggyBankCoins <= 0 && metaState.piggyBankShards <= 0)) {
      return false;
    }
    final coinsOut = metaState.piggyBankCoins;
    final shardsOut = metaState.piggyBankShards;
    metaState = metaState.copyWith(
      shards: metaState.shards - shardCost + shardsOut,
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins + coinsOut,
      ),
      piggyBankCoins: 0,
      piggyBankShards: 0,
    );
    await _metaRepository.saveMetaState(metaState);
    _audio.playSound(SoundEffectType.coinBurst);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool buyStickerPackWithCoins(int packTier) {
    final safeTier = packTier.clamp(1, 3);
    final coinCost = safeTier == 1 ? 900 : (safeTier == 2 ? 1800 : 3400);
    if (metaState.expedition.ruinCoins < coinCost) return false;
    metaState = metaState.copyWith(
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins - coinCost,
      ),
      pendingStickerPacks: [...metaState.pendingStickerPacks, safeTier],
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.coinBurst);
    _triggerHaptic(
      HapticFeedback.selectionClick,
      pattern: GleamHapticPattern.coinTick,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  void completeVaultHeist(VaultHeistSession session) {
    if (!session.isComplete) return;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (session.packTierAwarded > 0) {
      nextPacks.add(session.packTierAwarded);
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + session.totalShardsAwarded,
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins + session.totalCoinsAwarded,
        ruinsNetWorth: metaState.expedition.ruinsNetWorth + 20,
      ),
      pendingStickerPacks: nextPacks,
      tournamentPoints: metaState.tournamentPoints + 24 * session.multiplier,
      xp: metaState.xp + 30,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true, overlay: true);
  }

  void completeCursedChest(CursedChestSession session) {
    if (!session.isFinished) return;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (session.bestPackTier > 0) {
      nextPacks.add(session.bestPackTier);
    }
    metaState = metaState.copyWith(
      expedition: metaState.expedition.copyWith(
        ruinCoins: metaState.expedition.ruinCoins + session.bankedCoins,
        dice: metaState.expedition.dice + session.bankedDice,
      ),
      pendingStickerPacks: nextPacks,
      tournamentPoints: metaState.tournamentPoints +
          (session.curseHit ? 4 : 18 * session.multiplier),
      xp: metaState.xp + (session.curseHit ? 8 : 25),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(
      session.curseHit ? SoundEffectType.invalidThud : SoundEffectType.stageClear,
    );
    _markDirty(hud: true, overlay: true);
  }

  // --- Sticker Gacha Album Actions ---

  StickerPackDrop? openNextStickerPack({int? forceTier}) {
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    final int tier;
    if (forceTier != null) {
      tier = forceTier;
    } else {
      if (nextPacks.isEmpty) return null;
      tier = nextPacks.removeAt(0);
    }
    final opened = metaState.stickerAlbum.openPack(tier, rng: _rng);
    metaState = metaState.copyWith(
      stickerAlbum: opened.nextState,
      pendingStickerPacks: nextPacks,
      xp: metaState.xp + 15,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.packTear);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.packTear,
    );
    _markDirty(hud: true, overlay: true);
    return opened.drop;
  }

  bool buyStickerPackWithShards(int packTier) {
    final safeTier = packTier.clamp(1, 3);
    final cost = safeTier == 1 ? 35 : (safeTier == 2 ? 75 : 140);
    if (metaState.shards < cost) return false;
    metaState = metaState.copyWith(
      shards: metaState.shards - cost,
      pendingStickerPacks: [...metaState.pendingStickerPacks, safeTier],
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool claimStickerSetReward(int setIndex) {
    if (setIndex < 0 || setIndex >= StickerCatalog.setCount) return false;
    if (metaState.stickerAlbum.claimedSetRewards.contains(setIndex)) {
      return false;
    }
    if (!metaState.stickerAlbum.isSetComplete(setIndex)) return false;
    final def = StickerCatalog.sets[setIndex];
    metaState = metaState.copyWith(
      shards: metaState.shards + def.rewardShards,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + def.rewardDice,
        ruinCoins: metaState.expedition.ruinCoins + def.rewardCoins,
      ),
      stickerAlbum: metaState.stickerAlbum.copyWith(
        claimedSetRewards: {...metaState.stickerAlbum.claimedSetRewards, setIndex},
      ),
      xp: metaState.xp + 60,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool claimGrandAlbumReward() {
    if (metaState.stickerAlbum.grandAlbumClaimed ||
        !metaState.stickerAlbum.isAlbumComplete) {
      return false;
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + 600,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + 500,
        ruinCoins: metaState.expedition.ruinCoins + 5000,
      ),
      stickerAlbum: metaState.stickerAlbum.copyWith(grandAlbumClaimed: true),
      xp: metaState.xp + 300,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool claimStarVaultChest(int starCost) {
    if (metaState.stickerAlbum.availableStars < starCost) return false;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    var diceGain = 10;
    var shardGain = 25;
    var wildGain = 0;
    if (starCost >= 800) {
      diceGain = 220;
      shardGain = 280;
      wildGain = 2;
      nextPacks.add(3);
      nextPacks.add(3);
    } else if (starCost >= 400) {
      diceGain = 95;
      shardGain = 140;
      wildGain = 1;
      nextPacks.add(3);
    } else if (starCost >= 150) {
      diceGain = 90;
      shardGain = 120;
      wildGain = 1;
      nextPacks.add(3);
    } else if (starCost >= 80) {
      diceGain = 45;
      shardGain = 60;
      nextPacks.add(2);
    } else if (starCost >= 40) {
      diceGain = 28;
      shardGain = 45;
      nextPacks.add(3);
    } else {
      nextPacks.add(1);
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + shardGain,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + diceGain,
      ),
      pendingStickerPacks: nextPacks,
      stickerAlbum: metaState.stickerAlbum.copyWith(
        spentDuplicateStars:
            metaState.stickerAlbum.spentDuplicateStars + starCost,
        wildStickers: metaState.stickerAlbum.wildStickers + wildGain,
      ),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool useWildSticker(String cardId) {
    final updated = metaState.stickerAlbum.applyWildCard(cardId);
    if (identical(updated, metaState.stickerAlbum)) return false;
    metaState = metaState.copyWith(stickerAlbum: updated);
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.prismaticZap);
    _triggerHaptic(
      HapticFeedback.mediumImpact,
      pattern: GleamHapticPattern.matchPop,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool claimGuildChestTier(int tierIndex) {
    if (metaState.claimedGuildTiers.contains(tierIndex)) return false;
    GuildVaultTier? def;
    for (final g in GuildVaultTier.catalog) {
      if (g.tierIndex == tierIndex) {
        def = g;
        break;
      }
    }
    if (def == null || metaState.guildStars < def.starsRequired) return false;
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (tierIndex >= 1) {
      nextPacks.add(tierIndex == 2 ? 3 : 2);
    }
    metaState = metaState.copyWith(
      shards: metaState.shards + def.rewardShards,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + def.rewardDice,
        ruinCoins: metaState.expedition.ruinCoins + def.rewardCoins,
      ),
      pendingStickerPacks: nextPacks,
      claimedGuildTiers: {...metaState.claimedGuildTiers, tierIndex},
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: GleamHapticPattern.stageClear,
    );
    _markDirty(hud: true, overlay: true);
    return true;
  }

  FriendRuinProfile? get nextRevengeTarget {
    if (metaState.friends.isEmpty) return null;
    for (final f in metaState.friends) {
      if (f.shields == 0) return f;
    }
    return metaState.friends.first;
  }

  // --- Social Friends, Raids, Gifting & Partner Actions ---

  FriendRuinProfile? addFriendByCode(String code) {
    final resolved = socialService.resolveFriendCode(code);
    if (resolved == null) return null;
    if (metaState.friends.any((f) => f.friendCode == resolved.friendCode)) {
      return metaState.friends
          .firstWhere((f) => f.friendCode == resolved.friendCode);
    }
    metaState = metaState.copyWith(
      friends: [resolved, ...metaState.friends],
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
    return resolved;
  }

  ShutdownRaidOutcome? executeFriendShutdown({
    required String friendCode,
    required int landmarkIndex,
    bool isRevenge = false,
  }) {
    final idx = metaState.friends.indexWhere((f) => f.friendCode == friendCode);
    if (idx < 0) return null;
    final target = metaState.friends[idx];
    final outcome = socialService.executeShutdownRaid(
      target: target,
      landmarkIndex: landmarkIndex,
      multiplier: metaState.expedition.effectiveMultiplier,
    );
    final nextFriends = List<FriendRuinProfile>.from(metaState.friends);
    nextFriends[idx] = outcome.updatedTarget;
    final revengeCoins =
        isRevenge ? (outcome.coinsWon * 0.25).round() : 0;

    metaState = metaState.copyWith(
      shards: metaState.shards + outcome.shardsWon,
      friends: nextFriends,
      expedition: metaState.expedition.copyWith(
        ruinCoins:
            metaState.expedition.ruinCoins + outcome.coinsWon + revengeCoins,
        ruinsNetWorth:
            metaState.expedition.ruinsNetWorth + (outcome.blockedByShield ? 4 : 18),
      ),
      tournamentPoints: metaState.tournamentPoints + outcome.tournamentPoints,
      guildStars: metaState.guildStars + (isRevenge ? 3 : 2),
      xp: metaState.xp + 20,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(
      outcome.blockedByShield
          ? SoundEffectType.landClink
          : SoundEffectType.powerBlaster,
    );
    _triggerHaptic(
      HapticFeedback.heavyImpact,
      pattern: outcome.blockedByShield
          ? GleamHapticPattern.invalidBuzz
          : GleamHapticPattern.hammerBuild,
    );
    _markDirty(hud: true, overlay: true);
    return outcome;
  }

  bool giftDuplicateToFriend(String friendCode, String cardId) {
    final giftRes = socialService.giftDuplicateSticker(
      album: metaState.stickerAlbum,
      cardId: cardId,
    );
    if (giftRes == null) return false;
    metaState = metaState.copyWith(
      stickerAlbum: giftRes.nextAlbum,
      shards: metaState.shards + giftRes.karmaShards,
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + giftRes.karmaDice,
      ),
      tournamentPoints: metaState.tournamentPoints + 12,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool contributeToPartnerMonument(int diceCost) {
    final cost = diceCost.clamp(1, 20);
    if (metaState.expedition.dice < cost) return false;
    final gain = cost * 35;
    final partnerAssist = socialService.rollPartnerAssist();
    metaState = metaState.copyWith(
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice - cost,
      ),
      partnerMonument: metaState.partnerMonument.copyWith(
        playerContribution: metaState.partnerMonument.playerContribution + gain,
        partnerContribution:
            metaState.partnerMonument.partnerContribution + partnerAssist,
      ),
      tournamentPoints: metaState.tournamentPoints + cost * 3,
      xp: metaState.xp + 15,
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.selectTick);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  bool claimPartnerMilestone(int idx) {
    if (!metaState.partnerMonument.canClaimMilestone(idx)) return false;
    const diceRewards = [10, 20, 35, 60];
    const shardRewards = [25, 45, 70, 120];
    final nextPacks = List<int>.from(metaState.pendingStickerPacks);
    if (idx >= 2) nextPacks.add(3);
    metaState = metaState.copyWith(
      shards: metaState.shards + shardRewards[idx],
      expedition: metaState.expedition.copyWith(
        dice: metaState.expedition.dice + diceRewards[idx],
      ),
      pendingStickerPacks: nextPacks,
      stickerAlbum: idx == 3
          ? metaState.stickerAlbum.copyWith(
              wildStickers: metaState.stickerAlbum.wildStickers + 1,
            )
          : metaState.stickerAlbum,
      partnerMonument: metaState.partnerMonument.copyWith(
        claimedMilestones: {
          ...metaState.partnerMonument.claimedMilestones,
          idx,
        },
      ),
    );
    unawaited(_metaRepository.saveMetaState(metaState));
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<void> restorePurchases() async {
    await _billingService.restorePurchases();
  }

  Future<int> claimVaultFreeShards() async {
    final earned = await _adService.showRewardedAd(
      RewardPlacement.vaultFreeShards,
      vipAdFree: metaState.vipAdFree,
    );
    if (_disposed || !earned) return 0;
    const bonus = 25;
    metaState = metaState.copyWith(
      shards: metaState.shards + bonus,
      xp: metaState.xp + 15,
    );
    await _metaRepository.saveMetaState(metaState);
    if (_disposed) return bonus;
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.mediumImpact);
    _markDirty(hud: true);
    return bonus;
  }

  Future<bool> continueWithSecondWind({required bool useAd}) async {
    if (!engine.isGameOver) return false;
    if (useAd) {
      final earned = await _adService.showRewardedAd(
        RewardPlacement.secondWindContinue,
        vipAdFree: metaState.vipAdFree,
      );
      if (_disposed || !earned) return false;
    } else {
      if (metaState.shards < secondWindShardCost) return false;
      metaState = metaState.copyWith(
        shards: metaState.shards - secondWindShardCost,
      );
      await _metaRepository.saveMetaState(metaState);
      if (_disposed) return false;
    }

    if (!engine.applySecondWindContinue()) return false;
    _inputQueue.clear();
    _clearDragState();
    selectedCell = null;
    isPaused = false;
    _lastHudClockSecond = -1;
    _enqueueBanner(
      ActiveBanner(
        text: 'SECOND WIND!',
        color: const Color(0xFF00E676),
      ),
    );
    _audio.playSound(SoundEffectType.stageClear);
    _triggerHaptic(HapticFeedback.heavyImpact);
    _markDirty(hud: true, overlay: true);
    return true;
  }

  Future<bool> openPlayGamesLeaderboards() =>
      _playGamesService.showLeaderboards();

  Future<bool> openPlayGamesAchievements() =>
      _playGamesService.showAchievements();

  void _markDirty({required bool hud, bool overlay = false}) {
    if (_disposed) return;
    boardRepaintNotifier.value++;
    if (overlay) {
      overlayNotifier.value++;
    }
    if (hud) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_crashShield.setKeepScreenOn(false));
    if (_timingsAttached) {
      _timingsAttached = false;
      try {
        WidgetsBinding.instance.removeTimingsCallback(_onFrameTimings);
      } catch (_) {}
    }
    _billingService.dispose();
    _adService.dispose();
    boardRepaintNotifier.dispose();
    cameraShakeNotifier.dispose();
    cameraZoomNotifier.dispose();
    overlayNotifier.dispose();
    super.dispose();
  }
}
