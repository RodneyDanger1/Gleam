import 'dart:math';
import 'dart:ui' show Color;

import '../algorithms/adaptive_spawner.dart';
import '../algorithms/move_advisor.dart';
import '../algorithms/pacing_director.dart';
import '../models/game_events.dart';
import '../models/game_mode.dart';
import '../models/gem_type.dart';
import '../models/gravity_drop.dart';
import '../models/grid_coord.dart';
import '../models/meta_progression.dart' show BoosterType;
import '../models/poker_hand.dart';
import 'board_generator.dart';
import 'campaign_blueprint.dart';
import 'match_detector.dart';

export '../models/gravity_drop.dart';

class DetonationWave {
  const DetonationWave({
    required this.clearedCells,
    required this.spawnedSpecials,
    required this.events,
    required this.pointsAwarded,
    required this.cascadeStep,
    this.tileSnapshots = const {},
    this.hitStopMs = 45,
  });

  final Set<GridCoord> clearedCells;
  final Map<GridCoord, Tile> spawnedSpecials;
  final List<GameEvent> events;
  final int pointsAwarded;
  final int cascadeStep;
  final Map<GridCoord, Tile> tileSnapshots;
  final int hitStopMs;
}

enum GameOverReason {
  noMoreMoves,
  timeUp,
  iceFrozen,
  cursedSkulls,
  outOfMoves,
  campaignCleared,
}

class GameEngine {
  GameEngine({Random? random})
      : _random = random ?? Random(),
        _generator = BoardGenerator(random: random) {
    startNewGame(GameMode.classic);
  }

  final Random _random;
  final BoardGenerator _generator;

  late List<List<Tile?>> grid;
  GameMode mode = GameMode.classic;

  int score = 0;
  int stage = 1;
  int stageProgress = 0;
  int get stageTarget => isCampaignStage ? campaignGoalScore : 2500 * stage;
  int cascadeStep = 0; // 0 = initial swap (1x), 1 = 2x, etc.

  bool isCampaignStage = false;
  int campaignLevel = 1;
  int activeColorCount = 7;
  int movesRemaining = 0;
  int campaignGoalScore = 1600;
  String campaignStageTitle = 'Prismatic Awakening';
  CampaignObjectiveKind campaignObjectiveKind = CampaignObjectiveKind.scoreOnly;
  GemColor? campaignTargetColorA;
  int campaignColorCountA = 0;
  int campaignClearGoalA = 0;
  GemColor? campaignTargetColorB;
  int campaignColorCountB = 0;
  int campaignClearGoalB = 0;
  int campaignObstacleTarget = 0;
  int campaignObstaclesCleared = 0;
  bool isCampaignBoss = false;
  int bossMaxHp = 0;
  int bossHp = 0;
  int bossHazardCountdown = 3;
  String bossName = '';
  bool _mossClearedThisTurn = false;
  bool _playerMoveCommittedThisTurn = false;

  int droughtTurns = 0;
  bool _turnHadSpecialOrCascade = false;

  /// Instant Objective Completion: tactical objective stages win the instant
  /// all required targets/blockers/Guardian HP clear (launching Gleam Rush!).
  bool get isCampaignObjectiveMet {
    if (!isCampaignStage) return false;
    switch (campaignObjectiveKind) {
      case CampaignObjectiveKind.scoreOnly:
        return stageProgress >= stageTarget;
      case CampaignObjectiveKind.magmaBoss:
        if (bossMaxHp > 0) return bossHp <= 0;
        return (campaignObstacleTarget <= 0 ||
                campaignObstaclesCleared >= campaignObstacleTarget) &&
            (campaignClearGoalA <= 0 ||
                campaignColorCountA >= campaignClearGoalA);
      case CampaignObjectiveKind.colorQuota:
        return (campaignClearGoalA <= 0 ||
                campaignColorCountA >= campaignClearGoalA) &&
            (campaignClearGoalB <= 0 ||
                campaignColorCountB >= campaignClearGoalB);
      case CampaignObjectiveKind.chainRescue:
      case CampaignObjectiveKind.relicExcavation:
      case CampaignObjectiveKind.mirrorMaze:
        return campaignObstacleTarget > 0
            ? campaignObstaclesCleared >= campaignObstacleTarget
            : stageProgress >= stageTarget;
    }
  }

  bool isGameOver = false;
  GameOverReason? gameOverReason;
  bool stageJustCompleted = false;

  // Blitz / Speed Mode
  double remainingSeconds = 60.0;
  int reserveBonusSeconds = 0;
  bool inLastHurrah = false;
  int speedMultiplier = 1;
  double timeSinceLastMatch = 99.0;
  double inputPenaltyLockRemaining = 0.0;

  // Excavation Mode
  int depthMeters = 0;
  int excavationLevel = 1;
  static const int depthLineRow = 6; // Clearing all obstacles in rows 0..6 scrolls up!

  // Ice-Column Defense Mode
  final List<double> iceProgress = List<double>.filled(8, 0.0);
  final List<int> iceHeight = List<int>.filled(8, 0); // 0..8 rows from bottom
  double iceWarningCountdown = -1.0; // >=0 when any col reaches top
  double _iceTickAccumulator = 0.0;

  // Card-Match / Royal Hand Mode
  final List<GemColor> currentHand = [];
  PokerRank? cursedRank;
  int skulls = 0;
  int handsCompleted = 0;
  HandEvaluation? lastHandEvaluation;
  bool handRedrawUsed = false;
  int cursePurifiesRemaining = 1;

  // Prismatic Resonance Overdrive & Fever Surge & Daily Challenge state
  double resonanceCharge = 0.0; // 0..100
  int overdriveTurnsRemaining = 0;
  double overdriveSecondsRemaining = 0.0;
  bool get supportsResonanceOverdrive =>
      isCampaignStage ||
      mode == GameMode.blitz ||
      mode == GameMode.excavation ||
      mode == GameMode.iceDefense;
  bool get isOverdriveActive =>
      overdriveTurnsRemaining > 0 || overdriveSecondsRemaining > 0;

  double feverCharge = 0.0;
  double feverActiveRemaining = 0.0;
  int validMovesCached = 6;
  bool isDailyChallenge = false;
  String dailyChallengeKey = '';
  int _cascadeRefillCounter = 0;
  bool _pendingGoldenSurgeSpawn = false;

  // Discovery tooltip tracking (in-session / persisted by repository)
  final Set<SpecialType> discoveredSpecials = {};

  // Non-wave domain events (e.g. DepthScrollEvent, IceCrackEvent) queued for M3 consumption
  final List<GameEvent> _pendingEvents = [];
  List<GravityDrop> lastScrollDrops = const [];

  List<GameEvent> drainPendingEvents() {
    if (_pendingEvents.isEmpty) return const [];
    final drained = List<GameEvent>.from(_pendingEvents);
    _pendingEvents.clear();
    return drained;
  }

  void startNewGame(
    GameMode newMode, {
    List<BoosterType> preRunBoosters = const [],
  }) {
    mode = newMode;
    isDailyChallenge = false;
    dailyChallengeKey = '';
    isCampaignStage = false;
    _resetCommonState(newMode);

    if (newMode == GameMode.excavation) {
      grid = _generator.generateExcavationBoard(depthLevel: excavationLevel);
    } else {
      grid = _generator.generatePlayableGemBoard();
    }
    _applyPreRunBoosters(preRunBoosters);
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
  }

  void startCampaignLevel(
    int level, {
    int prismStreak = 0,
    List<BoosterType> preRunBoosters = const [],
  }) {
    final safeLevel = max(1, level);
    final bp = CampaignStageBlueprint.forLevel(safeLevel);
    mode = GameMode.classic;
    isDailyChallenge = false;
    dailyChallengeKey = '';
    isCampaignStage = true;
    campaignLevel = safeLevel;
    activeColorCount = bp.colorCount.clamp(4, 7);
    _resetCommonState(GameMode.classic);
    final streakCount = prismStreak.clamp(0, 3);
    campaignGoalScore = bp.goalScore;
    movesRemaining = bp.maxMoves + streakCount; // Sunfire Streak grants +1/+2/+3 moves!
    campaignStageTitle = bp.title;
    campaignObjectiveKind = bp.objectiveKind;
    campaignTargetColorA = bp.targetColorA;
    campaignClearGoalA = bp.targetGoalA;
    campaignTargetColorB = bp.targetColorB;
    campaignClearGoalB = bp.targetGoalB;
    campaignObstacleTarget = bp.obstacleGoal;
    isCampaignBoss = bp.isBoss;
    bossMaxHp = bp.bossMaxHp;
    bossHp = bp.bossMaxHp;
    bossHazardCountdown = 3;
    bossName = bp.bossName;

    final palette = BoardGenerator.paletteForCount(activeColorCount);
    List<List<Tile?>>? template;
    if (bp.placements.isNotEmpty) {
      template = List<List<Tile?>>.generate(
        8,
        (_) => List<Tile?>.filled(8, null),
      );
      var sealIdx = 0;
      for (final entry in bp.placements.entries) {
        final c = entry.key;
        if (!c.isValid) continue;
        template[c.row][c.col] = switch (entry.value) {
          CellKind.chainLock => Tile(
              id: _generator.allocateId(),
              kind: CellKind.chainLock,
              color: palette[_random.nextInt(palette.length)],
              hp: 1,
            ),
          CellKind.dirt => Tile(
              id: _generator.allocateId(),
              kind: CellKind.dirt,
              color: GemColor.topaz,
              hp: 1,
            ),
          CellKind.stone => Tile(
              id: _generator.allocateId(),
              kind: CellKind.stone,
              color: GemColor.sapphire,
              hp: 2,
            ),
          CellKind.relic => Tile(
              id: _generator.allocateId(),
              kind: CellKind.relic,
              color: GemColor.citrine,
              hp: 1,
            ),
          CellKind.mirrorPrism => Tile(
              id: _generator.allocateId(),
              kind: CellKind.mirrorPrism,
              color: GemColor.diamond,
              hp: 1,
            ),
          CellKind.magmaCore => Tile(
              id: _generator.allocateId(),
              kind: CellKind.magmaCore,
              color: GemColor.ruby,
              hp: 2,
            ),
          CellKind.spreadingMoss => Tile(
              id: _generator.allocateId(),
              kind: CellKind.spreadingMoss,
              color: GemColor.emerald,
              hp: 1,
            ),
          CellKind.colorSeal => Tile(
              id: _generator.allocateId(),
              kind: CellKind.colorSeal,
              color: bp.targetColorA ??
                  palette[(safeLevel + sealIdx++) % palette.length],
              hp: 5,
            ),
          _ => null,
        };
      }
    }

    final preservedSpecials = <GridCoord, Tile>{};
    if (streakCount > 0) {
      // Sunfire Win-Streak Ladder: Streak 1 = Blaster, Streak 2 = +Seeker, Streak 3 = +CrossNova!
      const specials = [
        SpecialType.powerBlaster,
        SpecialType.prismSeeker,
        SpecialType.crossNova,
      ];
      const spots = [
        GridCoord(2, 2),
        GridCoord(5, 5),
        GridCoord(3, 4),
      ];
      for (var i = 0; i < streakCount; i++) {
        final pos = spots[i];
        preservedSpecials[pos] = Tile(
          id: _generator.allocateId(),
          kind: CellKind.gem,
          color: palette[_random.nextInt(palette.length)],
          special: specials[i],
        );
      }
      if (streakCount >= 3) {
        resonanceCharge = 40.0;
      }
    }

    grid = _generator.generatePlayableGemBoard(
      templateObstacles: template,
      preservedSpecials: preservedSpecials.isNotEmpty ? preservedSpecials : null,
      colorCount: activeColorCount,
    );
    _applyPreRunBoosters(preRunBoosters);
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
  }

  void _applyPreRunBoosters(List<BoosterType> preRunBoosters) {
    if (preRunBoosters.isEmpty) return;
    const preferredSpots = [
      GridCoord(1, 1),
      GridCoord(6, 6),
      GridCoord(1, 6),
      GridCoord(6, 1),
      GridCoord(4, 3),
    ];
    final reserved = <GridCoord>{
      const GridCoord(2, 2),
      const GridCoord(5, 5),
      const GridCoord(3, 4),
    };

    GridCoord? pickCleanSpot(int idxHint) {
      if (idxHint < preferredSpots.length) {
        final c = preferredSpots[idxHint];
        final t = grid[c.row][c.col];
        if (t != null && t.isSwappable && !t.isSpecial && !reserved.contains(c)) {
          return c;
        }
      }
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final p = GridCoord(r, c);
          if (reserved.contains(p)) continue;
          final t = grid[r][c];
          if (t != null && t.isSwappable && !t.isSpecial) {
            return p;
          }
        }
      }
      return null;
    }

    for (var i = 0; i < preRunBoosters.length; i++) {
      final b = preRunBoosters[i];
      if (b == BoosterType.shuffle) {
        if (isCampaignStage) {
          movesRemaining += 2;
        } else if (mode == GameMode.blitz || mode == GameMode.excavation) {
          remainingSeconds += 8.0;
        }
      }
      final spot = pickCleanSpot(i);
      if (spot == null) continue;
      final t = grid[spot.row][spot.col];
      if (t == null) continue;
      final special = switch (b) {
        BoosterType.hammer => SpecialType.powerBlaster,
        BoosterType.novaWand => SpecialType.crossNova,
        BoosterType.shuffle => SpecialType.prismaticOrb,
      };
      grid[spot.row][spot.col] = t.copyWith(special: special);
      reserved.add(spot);
    }
  }

  void startDailyChallenge([DateTime? nowUtc]) {
    final dt = (nowUtc ?? DateTime.now()).toUtc();
    final key =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    final seed = dt.year * 10000 + dt.month * 100 + dt.day;
    mode = GameMode.classic;
    isDailyChallenge = true;
    dailyChallengeKey = key;
    isCampaignStage = false;
    activeColorCount = 7;
    _resetCommonState(GameMode.classic);
    final seededGen = BoardGenerator(random: Random(seed));
    grid = seededGen.generatePlayableGemBoard();
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
  }

  void _resetCommonState(GameMode newMode) {
    score = 0;
    stage = 1;
    stageProgress = 0;
    cascadeStep = 0;
    droughtTurns = 0;
    _turnHadSpecialOrCascade = false;
    _mossClearedThisTurn = false;
    _playerMoveCommittedThisTurn = false;
    campaignColorCountA = 0;
    campaignColorCountB = 0;
    campaignObstaclesCleared = 0;
    if (!isCampaignStage) {
      activeColorCount = 7;
      campaignStageTitle = 'Endless Arcade';
      campaignObjectiveKind = CampaignObjectiveKind.scoreOnly;
      campaignTargetColorA = null;
      campaignClearGoalA = 0;
      campaignTargetColorB = null;
      campaignClearGoalB = 0;
      campaignObstacleTarget = 0;
      isCampaignBoss = false;
      bossMaxHp = 0;
      bossHp = 0;
      bossHazardCountdown = 3;
      bossName = '';
    }
    resonanceCharge = 0.0;
    overdriveTurnsRemaining = 0;
    overdriveSecondsRemaining = 0.0;
    feverCharge = 0.0;
    feverActiveRemaining = 0.0;
    _cascadeRefillCounter = 0;
    _pendingGoldenSurgeSpawn = false;
    isGameOver = false;
    gameOverReason = null;
    stageJustCompleted = false;
    _pendingEvents.clear();
    lastScrollDrops = const [];

    // Blitz reset
    remainingSeconds = newMode == GameMode.blitz
        ? 60.0
        : (newMode == GameMode.excavation ? 90.0 : 0.0);
    reserveBonusSeconds = 0;
    inLastHurrah = false;
    speedMultiplier = 1;
    timeSinceLastMatch = 99.0;
    inputPenaltyLockRemaining = 0.0;

    // Excavation reset
    depthMeters = 0;
    excavationLevel = 1;

    // Ice reset
    for (var i = 0; i < 8; i++) {
      iceProgress[i] = 0.0;
      iceHeight[i] = 0;
    }
    iceWarningCountdown = -1.0;
    _iceTickAccumulator = 0.0;

    // Card-match reset
    currentHand.clear();
    skulls = 0;
    handsCompleted = 0;
    lastHandEvaluation = null;
    handRedrawUsed = false;
    cursePurifiesRemaining = 1;
    cursedRank = newMode == GameMode.cardMatch ? PokerRank.onePair : null;
  }

  /// Checks if a swap between [a] and [b] is valid according to GDD rules.
  bool canSwap(GridCoord a, GridCoord b) {
    if (isGameOver) return false;
    if (inputPenaltyLockRemaining > 0) return false;
    return MatchDetector.isLegalSwap(grid, a, b);
  }

  /// Swaps [a] and [b] in place on the grid. Call only after [canSwap] or for invalid anim.
  void performRawSwap(GridCoord a, GridCoord b) {
    if (!a.isValid || !b.isValid) return;
    final temp = grid[a.row][a.col];
    grid[a.row][a.col] = grid[b.row][b.col];
    grid[b.row][b.col] = temp;
  }

  /// Registers an invalid swap penalty in Blitz mode.
  void registerInvalidSwap() {
    if (mode == GameMode.blitz) {
      speedMultiplier = 1;
      timeSinceLastMatch = 99.0;
      inputPenaltyLockRemaining = 0.25;
    }
  }

  void _recordBlitzMatch() {
    if (mode == GameMode.blitz) {
      if (timeSinceLastMatch <= 1.65) {
        speedMultiplier = min(10, speedMultiplier + 1);
      } else {
        speedMultiplier = 1;
      }
      timeSinceLastMatch = 0.0;
    }
  }

  /// Resolves a player-initiated valid swap (including Special-to-Special and Prismatic Orb).
  /// Returns a list of staggered [DetonationWave]s (wave 0 = initial match/combo, wave 1+ = 100ms chained blasts).
  List<DetonationWave> resolveSwap(
    GridCoord a,
    GridCoord b, {
    int cascadeStepOverride = 0,
  }) {
    if (!a.isValid || !b.isValid) return const [];
    final tileA = grid[a.row][a.col];
    final tileB = grid[b.row][b.col];
    if (tileA == null ||
        tileB == null ||
        !tileA.isSwappable ||
        !tileB.isSwappable) {
      return const [];
    }

    // 1. Check Special-to-Special or Prismatic Orb swap
    if ((tileA.isSpecial && tileB.isSpecial) ||
        tileA.isPrismatic ||
        tileB.isPrismatic) {
      cascadeStep = cascadeStepOverride;
      _turnHadSpecialOrCascade = true;
      _playerMoveCommittedThisTurn = true;
      _mossClearedThisTurn = false;
      droughtTurns = 0;
      if (isCampaignStage && movesRemaining > 0) {
        movesRemaining--;
      }
      _recordBlitzMatch();
      return _resolveSpecialSwap(a, b, tileA, tileB);
    }

    // 2. Standard match detection after swap
    final clusters = MatchDetector.findMatches(grid, preferredCoords: [a, b]);
    if (clusters.isEmpty) return const [];

    _playerMoveCommittedThisTurn = true;
    _mossClearedThisTurn = false;
    if (isCampaignStage && movesRemaining > 0) {
      movesRemaining--;
    }
    cascadeStep = cascadeStepOverride;
    _recordBlitzMatch();
    _turnHadSpecialOrCascade = cascadeStepOverride > 0 ||
        clusters.any((c) => c.spawnSpecial != SpecialType.none);

    final events = <GameEvent>[];
    // Card-Match mode: record color of every matched cluster in hand
    if (mode == GameMode.cardMatch) {
      for (final cluster in clusters) {
        if (isGameOver) break;
        _addCardToHand(cluster.color, events);
      }
    }

    return _resolveClustersIntoWaves(
      clusters,
      initialEvents: events,
      stepOverride: cascadeStepOverride,
    );
  }

  /// Resolves cascading matches created after gravity settles.
  List<DetonationWave> resolveCascadeMatches({
    int? stepOverride,
    Set<int> excludedCols = const {},
  }) {
    final clusters = MatchDetector.findMatches(
      grid,
      excludedCols: excludedCols,
    );
    if (clusters.isEmpty) {
      if (excludedCols.isEmpty || !mode.allowsConcurrentInput) {
        cascadeStep = 0;
      }
      return const [];
    }
    final nextStep = stepOverride ?? (cascadeStep + 1);
    cascadeStep = nextStep;
    _turnHadSpecialOrCascade = true;
    droughtTurns = 0;
    return _resolveClustersIntoWaves(clusters, stepOverride: nextStep);
  }

  List<DetonationWave> _resolveSpecialSwap(
    GridCoord a,
    GridCoord b,
    Tile tileA,
    Tile tileB,
  ) {
    final waves = <DetonationWave>[];
    final baseCleared = <GridCoord>{};
    final damagedObstacles = <GridCoord>{};
    final waveEvents = <GameEvent>[];
    var totalPts = 0;

    final int levelScale = _levelPointMultiplier;
    final int blitzScale = mode == GameMode.blitz ? speedMultiplier : 1;

    // Helper to record clearing a cell (ensuring at most 1 damage per obstacle per wave)
    void markCell(GridCoord pos, int ptsPerTile) {
      if (!pos.isValid) return;
      final t = grid[pos.row][pos.col];
      if (t == null) return;
      if (t.isObstacle) {
        if (damagedObstacles.add(pos)) {
          totalPts += _damageObstacle(pos, waveEvents);
        }
        return;
      }
      if (baseCleared.add(pos)) {
        final scaled = ptsPerTile * levelScale * blitzScale;
        totalPts += scaled;
        _collectTimeExtension(t, pos, waveEvents);
        waveEvents.add(TileShatterEvent(
          coord: pos,
          color: t.color.primaryColor,
          isSpecial: t.isSpecial,
        ));
      }
    }

    // Case A: Prismatic + Prismatic -> All 64 tiles cataclysm!
    if (tileA.isPrismatic && tileB.isPrismatic) {
      waveEvents.add(ShockwaveEvent(
        center: b,
        radiusCells: 8.0,
        color: const Color(0xFFFFFFFF),
        shakeIntensity: 5.0,
      ));
      waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
      if (mode == GameMode.cardMatch) {
        _addCardToHand(tileB.color, waveEvents);
      }
      waveEvents.add(const CascadeBannerEvent(
        text: 'PRISM CATACLYSM!',
        cascadeStep: 3,
      ));
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          markCell(GridCoord(r, c), 45);
        }
      }
      waveEvents.add(ScorePopupEvent(
        coord: b,
        points: totalPts,
        color: const Color(0xFFFFEA00),
        isBig: true,
      ));
      waves.add(DetonationWave(
        clearedCells: Set<GridCoord>.from(baseCleared),
        spawnedSpecials: const {},
        events: waveEvents,
        pointsAwarded: totalPts,
        cascadeStep: cascadeStep,
        tileSnapshots: _snapshotCells(baseCleared),
        hitStopMs: 100,
      ));
      _applyClearToGrid(baseCleared, const {}, events: waveEvents);
      _awardPoints(totalPts);
      _updateIceDefenseOnCleared(baseCleared, waveEvents);
      return waves;
    }
    // Case B: Prismatic + PowerBlaster / CrossNova / SuperNova
    else if ((tileA.isPrismatic && tileB.isSpecial) ||
        (tileB.isPrismatic && tileA.isSpecial)) {
      final orbPos = tileA.isPrismatic ? a : b;
      final specialPos = tileA.isPrismatic ? b : a;
      final orbTile = tileA.isPrismatic ? tileA : tileB;
      final specialTile = tileA.isPrismatic ? tileB : tileA;
      final targetColor = specialTile.color;

      baseCleared.add(orbPos);
      baseCleared.add(specialPos);

      _collectTimeExtension(orbTile, orbPos, waveEvents);
      waveEvents.add(TileShatterEvent(
        coord: orbPos,
        color: orbTile.color.primaryColor,
        isSpecial: true,
      ));
      _collectTimeExtension(specialTile, specialPos, waveEvents);
      waveEvents.add(TileShatterEvent(
        coord: specialPos,
        color: specialTile.color.primaryColor,
        isSpecial: true,
      ));

      final targets = <GridCoord>[];
      final convertedDescriptors = <({GridCoord coord, Tile tile})>[];
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final coord = GridCoord(r, c);
          if (coord == orbPos || coord == specialPos) continue;
          final t = grid[r][c];
          if (t != null && t.isGem && !t.isPrismatic && t.color == targetColor) {
            targets.add(coord);
            convertedDescriptors.add((
              coord: coord,
              tile: t.copyWith(special: specialTile.special),
            ));
          }
        }
      }

      waveEvents.add(LightningArcEvent(
        origin: orbPos,
        targets: targets,
        color: targetColor.primaryColor,
      ));
      waveEvents.add(const SoundEffectEvent(SoundEffectType.prismaticZap));
      if (mode == GameMode.cardMatch) {
        _addCardToHand(targetColor, waveEvents);
      }
      waveEvents.add(const CascadeBannerEvent(
        text: 'PRISMATIC STORM!',
        cascadeStep: 2,
      ));

      final wave0Pts = 250 * levelScale * blitzScale;
      waveEvents.add(ScorePopupEvent(
        coord: specialPos,
        points: wave0Pts,
        color: targetColor.highlightColor,
        isBig: true,
      ));

      // Apply wave 0 (lightning dispatch) then detonate converted specials in staggered waves!
      final wave0Snapshots = _snapshotCells(baseCleared);
      waves.add(DetonationWave(
        clearedCells: Set<GridCoord>.from(baseCleared),
        spawnedSpecials: const {},
        events: waveEvents,
        pointsAwarded: wave0Pts,
        cascadeStep: cascadeStep,
        tileSnapshots: wave0Snapshots,
        hitStopMs: 95,
      ));
      _applyClearToGrid(baseCleared, const {}, events: waveEvents);
      _awardPoints(wave0Pts);
      _updateIceDefenseOnCleared(baseCleared, waveEvents);

      // Staggered firework detonations of all converted specials (2 per 100ms wave)
      if (convertedDescriptors.isNotEmpty) {
        final chainWaves = _expandSpecialDescriptorChain(
          convertedDescriptors,
          alreadyCleared: <GridCoord>{...baseCleared},
          maxPerWave: 2,
        );
        waves.addAll(chainWaves);
      }
      return waves;
    }
    // Case C: Prismatic + Standard Gem -> zap all gems of that color
    else if (tileA.isPrismatic || tileB.isPrismatic) {
      final orbPos = tileA.isPrismatic ? a : b;
      final gemPos = tileA.isPrismatic ? b : a;
      final orbTile = tileA.isPrismatic ? tileA : tileB;
      final targetTile = tileA.isPrismatic ? tileB : tileA;
      final targetColor = targetTile.color;

      baseCleared.add(orbPos);
      _collectTimeExtension(orbTile, orbPos, waveEvents);
      waveEvents.add(TileShatterEvent(
        coord: orbPos,
        color: orbTile.color.primaryColor,
        isSpecial: true,
      ));

      final targets = <GridCoord>[];
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final t = grid[r][c];
          if (t != null && t.isGem && !t.isPrismatic && t.color == targetColor) {
            targets.add(GridCoord(r, c));
          }
        }
      }
      waveEvents.add(LightningArcEvent(
        origin: orbPos,
        targets: targets,
        color: targetColor.primaryColor,
      ));
      waveEvents.add(SoundEffectEvent(
        SoundEffectType.prismaticZap,
        col: orbPos.col,
      ));

      if (mode == GameMode.cardMatch) {
        _addCardToHand(targetColor, waveEvents);
      }

      final secondaryDescriptors = <({GridCoord coord, Tile tile})>[];
      for (final pos in targets) {
        final t = grid[pos.row][pos.col];
        if (t != null && t.isSpecial) {
          secondaryDescriptors.add((coord: pos, tile: t));
        }
        markCell(pos, 40);
      }

      if ((mode == GameMode.excavation || isCampaignStage) &&
          targets.isNotEmpty) {
        totalPts += _damageAdjacentObstacles(
          targets.toSet(),
          waveEvents,
          damagedObstacles: damagedObstacles,
        );
      }

      waveEvents.add(ScorePopupEvent(
        coord: gemPos,
        points: totalPts,
        color: targetColor.highlightColor,
        isBig: true,
      ));

      final wave0Snapshots = _snapshotCells(baseCleared);
      waves.add(DetonationWave(
        clearedCells: Set<GridCoord>.from(baseCleared),
        spawnedSpecials: const {},
        events: waveEvents,
        pointsAwarded: totalPts,
        cascadeStep: cascadeStep,
        tileSnapshots: wave0Snapshots,
        hitStopMs: 85,
      ));
      _applyClearToGrid(baseCleared, const {}, events: waveEvents);
      _awardPoints(totalPts);
      _updateIceDefenseOnCleared(baseCleared, waveEvents);

      if (secondaryDescriptors.isNotEmpty) {
        waves.addAll(_expandSpecialDescriptorChain(
          secondaryDescriptors,
          alreadyCleared: <GridCoord>{...baseCleared},
        ));
      }
      return waves;
    }
    // Case D: Two non-prismatic special tiles swapped together!
    else {
      final center = b;
      final sA = tileA.special;
      final sB = tileB.special;
      final isSuperA = sA == SpecialType.superNova;
      final isSuperB = sB == SpecialType.superNova;
      final isCrossA = sA == SpecialType.crossNova;
      final isCrossB = sB == SpecialType.crossNova;
      final isSeekerA = sA == SpecialType.prismSeeker;
      final isSeekerB = sB == SpecialType.prismSeeker;

      if (mode == GameMode.cardMatch) {
        _addCardToHand(tileB.color, waveEvents);
      }

      final affected = <GridCoord>{a, b};
      final int ptsPerTile;
      final int waveHitStopMs;

      if (isSeekerA && isSeekerB) {
        // PrismSeeker + PrismSeeker -> Triple Homing Seeker Swarm!
        ptsPerTile = 32;
        waveHitStopMs = 85;
        final targets = _pickBestSeekerTargets(3, {a, b});
        waveEvents.add(const SoundEffectEvent(SoundEffectType.seekerLaunch));
        waveEvents.add(const CascadeBannerEvent(
          text: 'SEEKER SWARM!',
          cascadeStep: 2,
          accentColor: Color(0xFF40E0FF),
        ));
        for (final target in targets) {
          waveEvents.add(SeekerFlightEvent(
            origin: center,
            target: target,
            color: tileB.color.highlightColor,
          ));
          affected.add(target);
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              if (dr.abs() + dc.abs() <= 1) {
                final adj = GridCoord(target.row + dr, target.col + dc);
                if (adj.isValid) affected.add(adj);
              }
            }
          }
        }
      } else if (isSeekerA || isSeekerB) {
        // PrismSeeker + Blaster / CrossNova / SuperNova -> delivers full payload onto #1 priority target!
        final payload = isSeekerA ? sB : sA;
        final targetList = _pickBestSeekerTargets(1, {a, b});
        final strikeCenter = targetList.isNotEmpty ? targetList.first : center;
        waveEvents.add(const SoundEffectEvent(SoundEffectType.seekerLaunch));
        waveEvents.add(SeekerFlightEvent(
          origin: center,
          target: strikeCenter,
          color: tileB.color.highlightColor,
        ));
        if (payload == SpecialType.superNova) {
          ptsPerTile = 40;
          waveHitStopMs = 95;
          waveEvents.add(CrossBeamEvent(
            center: strikeCenter,
            rowSpan: 3,
            colSpan: 3,
            color: tileB.color.highlightColor,
          ));
          waveEvents.add(const CascadeBannerEvent(
            text: 'HOMING SUPERNOVA!',
            cascadeStep: 3,
          ));
          for (var dr = -1; dr <= 1; dr++) {
            final r = strikeCenter.row + dr;
            if (r >= 0 && r < 8) {
              for (var c = 0; c < 8; c++) {
                affected.add(GridCoord(r, c));
              }
            }
          }
          for (var dc = -1; dc <= 1; dc++) {
            final c = strikeCenter.col + dc;
            if (c >= 0 && c < 8) {
              for (var r = 0; r < 8; r++) {
                affected.add(GridCoord(r, c));
              }
            }
          }
        } else if (payload == SpecialType.crossNova) {
          ptsPerTile = 32;
          waveHitStopMs = 85;
          waveEvents.add(CrossBeamEvent(
            center: strikeCenter,
            rowSpan: 1,
            colSpan: 1,
            color: tileB.color.highlightColor,
          ));
          waveEvents.add(const CascadeBannerEvent(
            text: 'HOMING NOVA!',
            cascadeStep: 2,
          ));
          for (var i = 0; i < 8; i++) {
            affected.add(GridCoord(strikeCenter.row, i));
            affected.add(GridCoord(i, strikeCenter.col));
          }
        } else {
          ptsPerTile = 28;
          waveHitStopMs = 80;
          waveEvents.add(ShockwaveEvent(
            center: strikeCenter,
            radiusCells: 2.5,
            color: tileB.color.primaryColor,
            shakeIntensity: 3.5,
          ));
          waveEvents.add(const CascadeBannerEvent(
            text: 'SEEKER STRIKE!',
            cascadeStep: 2,
          ));
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              final p = GridCoord(strikeCenter.row + dr, strikeCenter.col + dc);
              if (p.isValid) affected.add(p);
            }
          }
        }
      } else if (isSuperA && isSuperB) {
        // SuperNova + SuperNova -> Full 8x8 board clear!
        ptsPerTile = 45;
        waveHitStopMs = 100;
        waveEvents.add(CrossBeamEvent(
          center: center,
          rowSpan: 5,
          colSpan: 5,
          color: tileB.color.highlightColor,
        ));
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 8.0,
          color: tileB.color.primaryColor,
          shakeIntensity: 5.5,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
        waveEvents.add(const CascadeBannerEvent(
          text: 'COSMIC SUPERNOVA!',
          cascadeStep: 3,
        ));
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            affected.add(GridCoord(r, c));
          }
        }
      } else if ((isSuperA || isSuperB) && (isCrossA || isCrossB)) {
        // SuperNova + CrossNova -> 5 full rows + 5 full columns + Diagonal X-Shards!
        ptsPerTile = 42;
        waveHitStopMs = 100;
        waveEvents.add(CrossBeamEvent(
          center: center,
          rowSpan: 5,
          colSpan: 5,
          color: tileB.color.highlightColor,
        ));
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 6.4,
          color: tileB.color.primaryColor,
          shakeIntensity: 5.0,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
        waveEvents.add(const CascadeBannerEvent(
          text: 'MEGA NOVA!',
          cascadeStep: 3,
        ));
        for (var dr = -2; dr <= 2; dr++) {
          final r = center.row + dr;
          if (r >= 0 && r < 8) {
            for (var c = 0; c < 8; c++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var dc = -2; dc <= 2; dc++) {
          final c = center.col + dc;
          if (c >= 0 && c < 8) {
            for (var r = 0; r < 8; r++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var step = -7; step <= 7; step++) {
          final d1 = GridCoord(center.row + step, center.col + step);
          final d2 = GridCoord(center.row + step, center.col - step);
          if (d1.isValid) affected.add(d1);
          if (d2.isValid) affected.add(d2);
        }
      } else if (isSuperA || isSuperB) {
        // SuperNova + PowerBlaster -> 5-row + 5-col Solar Tremor Shockwave (55 cells)!
        ptsPerTile = 40;
        waveHitStopMs = 100;
        waveEvents.add(CrossBeamEvent(
          center: center,
          rowSpan: 5,
          colSpan: 5,
          color: const Color(0xFFFFAB40),
        ));
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 5.8,
          color: const Color(0xFFFFAB40),
          shakeIntensity: 4.9,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
        waveEvents.add(const CascadeBannerEvent(
          text: 'SOLAR TREMOR!',
          cascadeStep: 3,
          accentColor: Color(0xFFFFAB40),
        ));
        for (var dr = -2; dr <= 2; dr++) {
          final r = center.row + dr;
          if (r >= 0 && r < 8) {
            for (var c = 0; c < 8; c++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var dc = -2; dc <= 2; dc++) {
          final c = center.col + dc;
          if (c >= 0 && c < 8) {
            for (var r = 0; r < 8; r++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
      } else if (isCrossA && isCrossB) {
        // CrossNova + CrossNova -> 3 full rows + 3 full columns + 5x5 core!
        ptsPerTile = 35;
        waveHitStopMs = 95;
        waveEvents.add(CrossBeamEvent(
          center: center,
          rowSpan: 3,
          colSpan: 3,
          color: tileB.color.highlightColor,
        ));
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 4.5,
          color: tileB.color.primaryColor,
          shakeIntensity: 4.2,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
        waveEvents.add(const CascadeBannerEvent(
          text: 'DOUBLE NOVA!',
          cascadeStep: 2,
        ));
        for (var dr = -1; dr <= 1; dr++) {
          final r = center.row + dr;
          if (r >= 0 && r < 8) {
            for (var c = 0; c < 8; c++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var dc = -1; dc <= 1; dc++) {
          final c = center.col + dc;
          if (c >= 0 && c < 8) {
            for (var r = 0; r < 8; r++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var dr = -2; dr <= 2; dr++) {
          for (var dc = -2; dc <= 2; dc++) {
            final p = GridCoord(center.row + dr, center.col + dc);
            if (p.isValid) affected.add(p);
          }
        }
      } else if (isCrossA || isCrossB) {
        // CrossNova + PowerBlaster -> 3 full rows + 3 full columns!
        ptsPerTile = 30;
        waveHitStopMs = 95;
        waveEvents.add(CrossBeamEvent(
          center: center,
          rowSpan: 3,
          colSpan: 3,
          color: tileB.color.highlightColor,
        ));
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 3.5,
          color: tileB.color.primaryColor,
          shakeIntensity: 3.8,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.crossNova));
        waveEvents.add(const CascadeBannerEvent(
          text: 'HYPER CROSS!',
          cascadeStep: 2,
        ));
        for (var dr = -1; dr <= 1; dr++) {
          final r = center.row + dr;
          if (r >= 0 && r < 8) {
            for (var c = 0; c < 8; c++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
        for (var dc = -1; dc <= 1; dc++) {
          final c = center.col + dc;
          if (c >= 0 && c < 8) {
            for (var r = 0; r < 8; r++) {
              affected.add(GridCoord(r, c));
            }
          }
        }
      } else {
        // Power-Blaster + Power-Blaster -> 5x5 Shockwave!
        ptsPerTile = 25;
        waveHitStopMs = 85;
        waveEvents.add(ShockwaveEvent(
          center: center,
          radiusCells: 3.5,
          color: tileB.color.primaryColor,
          shakeIntensity: 4.0,
        ));
        waveEvents.add(const SoundEffectEvent(SoundEffectType.powerBlaster));
        waveEvents.add(const CascadeBannerEvent(
          text: 'SUPER BLAST!',
          cascadeStep: 1,
        ));
        for (var dr = -2; dr <= 2; dr++) {
          for (var dc = -2; dc <= 2; dc++) {
            final p = GridCoord(center.row + dr, center.col + dc);
            if (p.isValid) affected.add(p);
          }
        }
      }

      final triggeredSecondary = <({GridCoord coord, Tile tile})>[];
      for (final p in affected) {
        if (!p.isValid) continue;
        final t = grid[p.row][p.col];
        if (t != null && t.isSpecial && p != a && p != b) {
          triggeredSecondary.add((coord: p, tile: t));
        }
        markCell(p, ptsPerTile);
      }

      waveEvents.add(ScorePopupEvent(
        coord: center,
        points: totalPts,
        color: const Color(0xFFFFD54F),
        isBig: true,
      ));

      waves.add(DetonationWave(
        clearedCells: Set<GridCoord>.from(baseCleared),
        spawnedSpecials: const {},
        events: waveEvents,
        pointsAwarded: totalPts,
        cascadeStep: cascadeStep,
        tileSnapshots: _snapshotCells(baseCleared),
        hitStopMs: waveHitStopMs,
      ));
      _applyClearToGrid(baseCleared, const {}, events: waveEvents);
      _awardPoints(totalPts);
      _updateIceDefenseOnCleared(baseCleared, waveEvents);

      if (triggeredSecondary.isNotEmpty) {
        waves.addAll(_expandSpecialDescriptorChain(
          triggeredSecondary,
          alreadyCleared: <GridCoord>{...baseCleared},
        ));
      }
      return waves;
    }
  }

  List<DetonationWave> _resolveClustersIntoWaves(
    List<MatchCluster> clusters, {
    List<GameEvent> initialEvents = const [],
    int? stepOverride,
  }) {
    final activeStep = stepOverride ?? cascadeStep;
    final waves = <DetonationWave>[];
    final waveEvents = <GameEvent>[...initialEvents];
    final clearedCells = <GridCoord>{};
    final spawnedSpecials = <GridCoord, Tile>{};
    final triggeredSpecials = <GridCoord>[];

    final int cascadeMultiplier = activeStep + 1;
    final int levelScale = _levelPointMultiplier;
    final int blitzScale = mode == GameMode.blitz ? speedMultiplier : 1;

    var wavePoints = 0;

    // Sound for match chime (escalating pitch with cascadeStep)
    waveEvents.add(SoundEffectEvent(
      SoundEffectType.matchChime,
      cascadeStep: activeStep,
    ));

    if (activeStep >= 1) {
      waveEvents.add(CascadeBannerEvent(
        text: _cascadeBannerText(activeStep),
        cascadeStep: activeStep,
      ));
    }

    var maxFormation = MatchFormation.basic3;
    var quadsFormed = 0;
    var specialsForged = 0;
    var goldenShardsEarned = 0;
    if (activeStep >= 1) {
      _cascadeRefillCounter++;
      if (_cascadeRefillCounter % 4 == 0) {
        _pendingGoldenSurgeSpawn = true;
      }
    }
    for (final cluster in clusters) {
      if (cluster.formation.index > maxFormation.index) {
        maxFormation = cluster.formation;
      }
      if (cluster.formation == MatchFormation.line4 ||
          cluster.formation == MatchFormation.quad2x2) {
        quadsFormed++;
      }
      var hasGoldenSurge = false;
      for (final cell in cluster.cells) {
        final t = grid[cell.row][cell.col];
        if (t != null) {
          if (t.isGoldenSurge) hasGoldenSurge = true;
          if (t.isSpecial) {
            triggeredSpecials.add(cell);
          }
          _collectTimeExtension(t, cell, waveEvents);
          waveEvents.add(TileShatterEvent(
            coord: cell,
            color: t.color.primaryColor,
            isSpecial: t.isSpecial || t.isGoldenSurge,
          ));
        }
        clearedCells.add(cell);
      }

      var clusterPts =
          cluster.basePoints * cascadeMultiplier * levelScale * blitzScale;
      if (hasGoldenSurge) {
        clusterPts *= 2;
        goldenShardsEarned += 2;
        waveEvents.add(const CascadeBannerEvent(
          text: '2× GOLDEN SURGE! +2 ✦',
          cascadeStep: 2,
          accentColor: Color(0xFFFFD54F),
        ));
      }
      wavePoints += clusterPts;

      final anchor = cluster.spawnCoord ?? cluster.cells.first;
      waveEvents.add(ScorePopupEvent(
        coord: anchor,
        points: clusterPts,
        color: hasGoldenSurge
            ? const Color(0xFFFFD54F)
            : cluster.color.highlightColor,
        isBig: hasGoldenSurge || cluster.basePoints >= 150 || activeStep >= 2,
      ));

      if (cluster.spawnSpecial != SpecialType.none &&
          cluster.spawnCoord != null) {
        specialsForged++;
        final spawnPos = cluster.spawnCoord!;
        final spawnedTile = Tile(
          id: _generator.allocateId(),
          kind: CellKind.gem,
          color: cluster.color,
          special: cluster.spawnSpecial,
        );
        spawnedSpecials[spawnPos] = spawnedTile;

        // Progressive discovery tooltip for first-time special spawns
        if (!discoveredSpecials.contains(cluster.spawnSpecial)) {
          discoveredSpecials.add(cluster.spawnSpecial);
          waveEvents.add(DiscoveryTooltipEvent(
            specialType: cluster.spawnSpecial,
            coord: spawnPos,
            message: _discoveryMessage(cluster.spawnSpecial),
          ));
        }
      }
    }

    // Charge Prism Fever Surge (emits bonus shards without perturbing deterministic score math)
    if (feverActiveRemaining <= 0) {
      feverCharge =
          (feverCharge + 0.14 * clusters.length + activeStep * 0.08).clamp(0.0, 1.0);
      if (feverCharge >= 1.0) {
        feverCharge = 0.0;
        feverActiveRemaining = 6.0;
        waveEvents.add(const FeverSurgeEvent(bonusShards: 12));
        waveEvents.add(const CascadeBannerEvent(
          text: 'FEVER SURGE! +12 ✦',
          cascadeStep: 3,
          accentColor: Color(0xFFFFEA00),
        ));
      }
    }

    final wasOverdriveActive = isOverdriveActive;
    // Charge Prismatic Resonance Overdrive in Campaign, Blitz, Excavation, & IceDefense
    _chargeResonance(
      11.0 * clusters.length + specialsForged * 16.0 + activeStep * 10.0,
      events: waveEvents,
    );

    // Excavation & Campaign: matching adjacent to obstacles damages them!
    final mirrorCleared = <GridCoord>{};
    final mirrorTriggered = <({GridCoord coord, Tile tile})>[];
    if (mode == GameMode.excavation || isCampaignStage) {
      wavePoints += _damageAdjacentObstacles(
        clearedCells,
        waveEvents,
        mirrorClearedOut: mirrorCleared,
        mirrorTriggeredOut: mirrorTriggered,
      );
      clearedCells.addAll(mirrorCleared);
    }

    // Active Overdrive Bonus Strike: launches a free chromatic beam onto #1 priority target!
    if (wasOverdriveActive && supportsResonanceOverdrive && activeStep == 0) {
      final strikeCandidates = _pickBestSeekerTargets(
        1,
        {...clearedCells, ...spawnedSpecials.keys},
      );
      if (strikeCandidates.isNotEmpty) {
        final strikePos = strikeCandidates.first;
        final strikeTile = grid[strikePos.row][strikePos.col];
        final originPos = clusters.first.spawnCoord ?? clusters.first.cells.first;
        if (strikeTile != null) {
          waveEvents.add(SeekerFlightEvent(
            origin: originPos,
            target: strikePos,
            color: const Color(0xFF40E0FF),
          ));
          waveEvents.add(ResonanceOverdriveEvent(
            activated: false,
            strikeOrigin: originPos,
            strikeTarget: strikePos,
          ));
          _dealBossDamage(15);
          if (strikeTile.isObstacle) {
            wavePoints += _damageObstacle(
              strikePos,
              waveEvents,
              mirrorClearedOut: mirrorCleared,
              mirrorTriggeredOut: mirrorTriggered,
            );
            clearedCells.addAll(mirrorCleared);
          } else {
            if (strikeTile.isSpecial && !triggeredSpecials.contains(strikePos)) {
              triggeredSpecials.add(strikePos);
            }
            _collectTimeExtension(strikeTile, strikePos, waveEvents);
            waveEvents.add(TileShatterEvent(
              coord: strikePos,
              color: strikeTile.color.primaryColor,
              isSpecial: true,
            ));
            clearedCells.add(strikePos);
            wavePoints += 40 * levelScale * blitzScale;
          }
        }
      }
    }

    // Ice defense: matching inside iced columns shatters frost!
    _updateIceDefenseOnCleared(clearedCells, waveEvents);

    // Snapshot specials before clearing the grid so chain expansion knows their types
    final triggeredDescriptors = <({GridCoord coord, Tile tile})>[];
    var hasHighTierTrigger = false;
    var hasMidTierTrigger = false;
    for (final coord in triggeredSpecials) {
      final t = grid[coord.row][coord.col];
      if (t != null && t.isSpecial) {
        triggeredDescriptors.add((coord: coord, tile: t));
        if (t.special == SpecialType.superNova ||
            t.special == SpecialType.prismaticOrb) {
          hasHighTierTrigger = true;
        } else if (t.special == SpecialType.powerBlaster ||
            t.special == SpecialType.crossNova) {
          hasMidTierTrigger = true;
        }
      }
    }
    for (final mItem in mirrorTriggered) {
      if (!triggeredDescriptors.any((e) => e.coord == mItem.coord)) {
        triggeredDescriptors.add(mItem);
        if (mItem.tile.special == SpecialType.superNova ||
            mItem.tile.special == SpecialType.prismaticOrb) {
          hasHighTierTrigger = true;
        } else if (mItem.tile.special == SpecialType.powerBlaster ||
            mItem.tile.special == SpecialType.crossNova) {
          hasMidTierTrigger = true;
        }
      }
    }

    final colorCounts = <GemColor, int>{};
    for (final coord in clearedCells) {
      final t = grid[coord.row][coord.col];
      if (t != null && t.isGem && !t.isPrismatic) {
        colorCounts[t.color] = (colorCounts[t.color] ?? 0) + 1;
      }
    }

    waveEvents.add(TurnTelemetryEvent(
      gemsCleared: clearedCells.length,
      specialsTriggered: triggeredDescriptors.length,
      specialsForged: specialsForged,
      quadsFormed: quadsFormed,
      cascadeStep: activeStep,
      goldenShards: goldenShardsEarned,
      colorCounts: colorCounts,
    ));

    final int wave0HitStopMs;
    if (maxFormation == MatchFormation.straight6Plus || hasHighTierTrigger) {
      wave0HitStopMs = 95;
    } else if (maxFormation == MatchFormation.straight5) {
      wave0HitStopMs = 85;
    } else if (maxFormation == MatchFormation.line4 ||
        maxFormation == MatchFormation.quad2x2 ||
        maxFormation == MatchFormation.crossLT ||
        hasMidTierTrigger) {
      wave0HitStopMs = 65;
    } else {
      wave0HitStopMs = 45;
    }

    final wave0Snapshots = _snapshotCells(clearedCells);
    _applyClearToGrid(clearedCells, spawnedSpecials, events: waveEvents);
    _awardPoints(wavePoints);

    waves.add(DetonationWave(
      clearedCells: clearedCells,
      spawnedSpecials: spawnedSpecials,
      events: waveEvents,
      pointsAwarded: wavePoints,
      cascadeStep: activeStep,
      tileSnapshots: wave0Snapshots,
      hitStopMs: wave0HitStopMs,
    ));

    if (triggeredDescriptors.isNotEmpty) {
      waves.addAll(_expandSpecialDescriptorChain(
        triggeredDescriptors,
        alreadyCleared: <GridCoord>{...clearedCells},
        stepOverride: activeStep,
      ));
    }

    return waves;
  }

  List<DetonationWave> _expandSpecialDescriptorChain(
    List<({GridCoord coord, Tile tile})> initialQueue, {
    required Set<GridCoord> alreadyCleared,
    int? maxPerWave,
    int? stepOverride,
  }) {
    final activeStep = stepOverride ?? cascadeStep;
    final waves = <DetonationWave>[];
    var queue = initialQueue;
    final visitedSpecials = <GridCoord>{};
    final scheduledCoords = <GridCoord>{
      for (final item in initialQueue) item.coord,
    };

    final int cascadeMultiplier = activeStep + 1;
    final int levelScale = _levelPointMultiplier;
    final int blitzScale = mode == GameMode.blitz ? speedMultiplier : 1;

    // Process wave by wave so each blast tier staggers by 100ms in UI!
    while (queue.isNotEmpty) {
      final batch = (maxPerWave != null && queue.length > maxPerWave)
          ? queue.sublist(0, maxPerWave)
          : queue;
      final remaining = (maxPerWave != null && queue.length > maxPerWave)
          ? queue.sublist(maxPerWave)
          : <({GridCoord coord, Tile tile})>[];

      final nextQueue = <({GridCoord coord, Tile tile})>[...remaining];
      final waveCleared = <GridCoord>{};
      final damagedObstacles = <GridCoord>{};
      final convertedSnapshots = <GridCoord, Tile>{};
      final waveEvents = <GameEvent>[];
      var wavePoints = 0;
      var waveHitStopMs = 45;

      for (final item in batch) {
        if (!visitedSpecials.add(item.coord)) continue;
        final pos = item.coord;
        final spec = item.tile;
        final affected = <GridCoord>{};

        switch (spec.special) {
          case SpecialType.powerBlaster:
            waveHitStopMs = max(waveHitStopMs, 65);
            waveEvents.add(ShockwaveEvent(
              center: pos,
              radiusCells: 2.2,
              color: spec.color.primaryColor,
              shakeIntensity: 3.0,
            ));
            waveEvents.add(const SoundEffectEvent(SoundEffectType.powerBlaster));
            for (var dr = -1; dr <= 1; dr++) {
              for (var dc = -1; dc <= 1; dc++) {
                final target = GridCoord(pos.row + dr, pos.col + dc);
                if (target.isValid) affected.add(target);
              }
            }
            break;

          case SpecialType.crossNova:
            waveHitStopMs = max(waveHitStopMs, 65);
            waveEvents.add(CrossBeamEvent(
              center: pos,
              rowSpan: 1,
              colSpan: 1,
              color: spec.color.highlightColor,
            ));
            waveEvents.add(ShockwaveEvent(
              center: pos,
              radiusCells: 1.6,
              color: spec.color.primaryColor,
              shakeIntensity: 2.5,
            ));
            waveEvents.add(const SoundEffectEvent(SoundEffectType.crossNova));
            for (var c = 0; c < 8; c++) {
              affected.add(GridCoord(pos.row, c));
            }
            for (var r = 0; r < 8; r++) {
              affected.add(GridCoord(r, pos.col));
            }
            break;

          case SpecialType.superNova:
            waveHitStopMs = max(waveHitStopMs, 90);
            waveEvents.add(CrossBeamEvent(
              center: pos,
              rowSpan: 3,
              colSpan: 3,
              color: spec.color.highlightColor,
            ));
            waveEvents.add(ShockwaveEvent(
              center: pos,
              radiusCells: 4.0,
              color: spec.color.primaryColor,
              shakeIntensity: 4.5,
            ));
            waveEvents.add(const SoundEffectEvent(SoundEffectType.superNova));
            for (var dr = -1; dr <= 1; dr++) {
              final r = pos.row + dr;
              if (r >= 0 && r < 8) {
                for (var c = 0; c < 8; c++) {
                  affected.add(GridCoord(r, c));
                }
              }
            }
            for (var dc = -1; dc <= 1; dc++) {
              final c = pos.col + dc;
              if (c >= 0 && c < 8) {
                for (var r = 0; r < 8; r++) {
                  affected.add(GridCoord(r, c));
                }
              }
            }
            break;

          case SpecialType.prismaticOrb:
            waveHitStopMs = max(waveHitStopMs, 90);
            // GDD 8.2: Struck by explosion -> selects a random color present on the board!
            final presentColors = <GemColor>{};
            for (var r = 0; r < 8; r++) {
              for (var c = 0; c < 8; c++) {
                final t = grid[r][c];
                if (t != null && t.isGem && !t.isPrismatic) {
                  presentColors.add(t.color);
                }
              }
            }
            if (presentColors.isNotEmpty) {
              final list = presentColors.toList();
              final chosen = list[_random.nextInt(list.length)];
              final zapTargets = <GridCoord>[];
              for (var r = 0; r < 8; r++) {
                for (var c = 0; c < 8; c++) {
                  final t = grid[r][c];
                  if (t != null &&
                      t.isGem &&
                      !t.isPrismatic &&
                      t.color == chosen) {
                    final coord = GridCoord(r, c);
                    affected.add(coord);
                    zapTargets.add(coord);
                  }
                }
              }
              waveEvents.add(LightningArcEvent(
                origin: pos,
                targets: zapTargets,
                color: chosen.primaryColor,
              ));
              waveEvents
                  .add(const SoundEffectEvent(SoundEffectType.prismaticZap));
            }
            break;

          case SpecialType.prismSeeker:
            waveHitStopMs = max(waveHitStopMs, 65);
            waveEvents.add(const SoundEffectEvent(SoundEffectType.seekerLaunch));
            // Clear cross neighbors at takeoff + home onto #1 priority board target!
            const launchNeighbors = [
              GridCoord(-1, 0),
              GridCoord(1, 0),
              GridCoord(0, -1),
              GridCoord(0, 1),
            ];
            for (final d in launchNeighbors) {
              final nb = GridCoord(pos.row + d.row, pos.col + d.col);
              if (nb.isValid) affected.add(nb);
            }
            final seekerTargets = _pickBestSeekerTargets(
              1,
              {pos, ...visitedSpecials, ...alreadyCleared},
            );
            if (seekerTargets.isNotEmpty) {
              final lockTarget = seekerTargets.first;
              affected.add(lockTarget);
              waveEvents.add(SeekerFlightEvent(
                origin: pos,
                target: lockTarget,
                color: spec.color.highlightColor,
              ));
            }
            _dealBossDamage(25);
            _chargeResonance(16.0, events: waveEvents);
            break;

          case SpecialType.none:
            break;
        }

        if (spec.special != SpecialType.none &&
            spec.special != SpecialType.prismSeeker) {
          _dealBossDamage(spec.special == SpecialType.superNova ? 35 : 20);
          _chargeResonance(14.0, events: waveEvents);
        }

        final perTile = switch (spec.special) {
          SpecialType.powerBlaster => 20,
          SpecialType.prismSeeker => 30,
          SpecialType.crossNova => 30,
          SpecialType.prismaticOrb => 40,
          SpecialType.superNova => 35,
          SpecialType.none => 20,
        };

        var blastPts = 0;

        // Ensure the detonating special itself is cleared and snapshotted if not already cleared
        // (e.g. converted specials from Prismatic + Special).
        if (!alreadyCleared.contains(pos) && waveCleared.add(pos)) {
          convertedSnapshots[pos] = spec;
          _collectTimeExtension(spec, pos, waveEvents);
          waveEvents.add(TileShatterEvent(
            coord: pos,
            color: spec.color.primaryColor,
            isSpecial: true,
          ));
          blastPts += perTile * cascadeMultiplier * levelScale * blitzScale;
        }

        for (final target in affected) {
          if (target == pos) continue;
          if (!visitedSpecials.contains(target) &&
              scheduledCoords.contains(target)) {
            continue;
          }
          final t = grid[target.row][target.col];
          if (t == null) continue;
          if (t.isObstacle) {
            if (damagedObstacles.add(target)) {
              blastPts += _damageObstacle(
                target,
                waveEvents,
                mirrorClearedOut: waveCleared,
                mirrorTriggeredOut: nextQueue,
              );
            }
            continue;
          }
          if (!alreadyCleared.contains(target) && waveCleared.add(target)) {
            if (t.isSpecial && !visitedSpecials.contains(target)) {
              if (scheduledCoords.add(target)) {
                nextQueue.add((coord: target, tile: t));
              }
            }
            _collectTimeExtension(t, target, waveEvents);
            waveEvents.add(TileShatterEvent(
              coord: target,
              color: t.color.primaryColor,
              isSpecial: t.isSpecial,
            ));
            final pts = perTile * cascadeMultiplier * levelScale * blitzScale;
            blastPts += pts;
          }
        }
        if (blastPts > 0) {
          wavePoints += blastPts;
          waveEvents.add(ScorePopupEvent(
            coord: pos,
            points: blastPts,
            color: spec.color.highlightColor,
            isBig: true,
          ));
        }
      }

      if (waveCleared.isEmpty && waveEvents.isEmpty) break;

      final waveSnapshots = _snapshotCells(waveCleared);
      waveSnapshots.addAll(convertedSnapshots);
      alreadyCleared.addAll(waveCleared);
      _applyClearToGrid(waveCleared, const {}, events: waveEvents);
      _awardPoints(wavePoints);
      _updateIceDefenseOnCleared(waveCleared, waveEvents);

      waves.add(DetonationWave(
        clearedCells: waveCleared,
        spawnedSpecials: const {},
        events: waveEvents,
        pointsAwarded: wavePoints,
        cascadeStep: activeStep,
        tileSnapshots: waveSnapshots,
        hitStopMs: waveHitStopMs,
      ));

      queue = nextQueue;
    }

    return waves;
  }

  Map<GridCoord, Tile> _snapshotCells(Iterable<GridCoord> coords) {
    final map = <GridCoord, Tile>{};
    for (final c in coords) {
      final t = grid[c.row][c.col];
      if (t != null) map[c] = t;
    }
    return map;
  }

  void _applyClearToGrid(
    Set<GridCoord> clearedCells,
    Map<GridCoord, Tile> spawnedSpecials, {
    List<GameEvent>? events,
  }) {
    final clearedByColor = <GemColor, int>{};
    for (final c in clearedCells) {
      final t = grid[c.row][c.col];
      if (t != null) {
        if (t.hasFrostShell) {
          _chargeResonance(15.0, events: events);
        }
        if (t.isGem && !t.isPrismatic) {
          clearedByColor[t.color] = (clearedByColor[t.color] ?? 0) + 1;
          if (isCampaignStage) {
            if (campaignTargetColorA != null && t.color == campaignTargetColorA) {
              campaignColorCountA++;
              _dealBossDamage(6);
            } else {
              _dealBossDamage(3);
            }
            if (campaignTargetColorB != null && t.color == campaignTargetColorB) {
              campaignColorCountB++;
            }
          }
        }
        if (t.isChainLocked && !spawnedSpecials.containsKey(c)) {
          grid[c.row][c.col] = t.copyWith(kind: CellKind.gem, hasFrostShell: false);
          campaignObstaclesCleared++;
          _dealBossDamage(12);
          events?.add(SoundEffectEvent(
            SoundEffectType.chainUnlock,
            col: c.col,
          ));
          events?.add(TileShatterEvent(
            coord: c,
            color: const Color(0xFFB0BEC5),
            isSpecial: true,
          ));
          continue;
        }
      }
      grid[c.row][c.col] = null;
    }
    for (final entry in spawnedSpecials.entries) {
      final prev = grid[entry.key.row][entry.key.col];
      if (prev != null && prev.isChainLocked) {
        campaignObstaclesCleared++;
        _dealBossDamage(12);
        events?.add(SoundEffectEvent(
          SoundEffectType.chainUnlock,
          col: entry.key.col,
        ));
      }
      grid[entry.key.row][entry.key.col] = entry.value;
    }
    if (clearedByColor.isNotEmpty) {
      _progressColorSeals(clearedByColor, events);
    }
  }

  /// Drops surviving tiles vertically within each column and spawns new tiles from above row 0.
  /// Returns [GravityDrop] metadata so the UI animates smooth falling + 40ms micro-bounce.
  List<GravityDrop> applyGravityAndRefill({
    Set<int>? onlyColumns,
    Set<int> excludedCols = const {},
  }) {
    final drops = <GravityDrop>[];
    final writeRows = <int, int>{};

    // Phase 1: Drop surviving tiles in all active columns before spawning new tiles
    for (var c = 0; c < 8; c++) {
      if (excludedCols.contains(c)) continue;
      if (onlyColumns != null && !onlyColumns.contains(c)) continue;

      // Pure vertical gravity (GDD 2.1): surviving tiles above lowest gap drop straight down!
      var writeRow = 7;
      final isRelicChuteStage = isCampaignStage &&
          campaignObjectiveKind == CampaignObjectiveKind.relicExcavation;
      for (var r = 7; r >= 0; r--) {
        final t = grid[r][c];
        if (t != null) {
          // Physical Relic Chute: when a suspended Relic drops onto row 7, extract it cleanly!
          if (isRelicChuteStage && t.kind == CellKind.relic && writeRow == 7) {
            grid[r][c] = null;
            campaignObstaclesCleared++;
            final chutePts = 600 * _levelPointMultiplier;
            _awardPoints(chutePts);
            _chargeResonance(20.0, events: _pendingEvents);
            _pendingEvents.add(SoundEffectEvent(SoundEffectType.coinBurst, col: c));
            _pendingEvents.add(ScorePopupEvent(
              coord: GridCoord(7, c),
              points: chutePts,
              color: const Color(0xFFFFD54F),
              isBig: true,
            ));
            _pendingEvents.add(TileShatterEvent(
              coord: GridCoord(7, c),
              color: const Color(0xFFFFCA28),
              isSpecial: true,
            ));
            continue;
          }
          if (r != writeRow) {
            grid[writeRow][c] = t;
            grid[r][c] = null;
            drops.add(GravityDrop(
              tileId: t.id,
              col: c,
              fromRow: r.toDouble(),
              toRow: writeRow,
            ));
          }
          writeRow--;
        }
      }
      writeRows[c] = writeRow;
    }

    if (writeRows.values.every((w) => w < 0)) {
      return drops;
    }

    // Compute valid move count once after Phase 1 settles
    final validMovesCount = BoardGenerator.findAllValidMoves(grid).length;

    // Check if Golden Surge crystal can spawn during this cascade refill
    var boardHasGoldenSurge = false;
    if (_pendingGoldenSurgeSpawn) {
      for (var r = 0; r < 8 && !boardHasGoldenSurge; r++) {
        for (var c = 0; c < 8; c++) {
          if (grid[r][c]?.isGoldenSurge == true) {
            boardHasGoldenSurge = true;
            break;
          }
        }
      }
      if (boardHasGoldenSurge) {
        _pendingGoldenSurgeSpawn = false;
      }
    }

    final clutchAssistActive = !isDailyChallenge &&
        ((isCampaignStage && movesRemaining > 0 && movesRemaining <= 3) ||
            (mode == GameMode.iceDefense && iceWarningCountdown > 0));

    // Phase 2: Spawn new tiles above row 0 using AdaptiveSpawnerAlgorithm
    for (final entry in writeRows.entries) {
      final c = entry.key;
      final writeRow = entry.value;
      var spawnOffset = 1;
      for (var r = writeRow; r >= 0; r--) {
        final bonus = _maybeTimeExtensionBonus();
        final spawnGolden =
            _pendingGoldenSurgeSpawn && bonus == 0 && !boardHasGoldenSurge;
        if (spawnGolden) {
          _pendingGoldenSurgeSpawn = false;
          boardHasGoldenSurge = true;
        }
        final balancedColor = AdaptiveSpawnerAlgorithm.pickBalancedColor(
          grid,
          targetRow: r,
          col: c,
          random: _random,
          preventInstantMatch: mode == GameMode.classic && cascadeStep == 0,
          validMovesCount: validMovesCount,
          droughtTurns: droughtTurns,
          speedMultiplier: speedMultiplier,
          colorCount: activeColorCount,
          clutchAssist: clutchAssistActive,
          priorityObjectiveColor: campaignTargetColorA,
        );
        final newTile = _generator.spawnRandomGem(
          color: balancedColor,
          bonusSeconds: bonus,
          isGoldenSurge: spawnGolden,
          colorCount: activeColorCount,
        );
        grid[r][c] = newTile;
        drops.add(GravityDrop(
          tileId: newTile.id,
          col: c,
          fromRow: -spawnOffset.toDouble(),
          toRow: r,
        ));
        spawnOffset++;
      }
    }

    return drops;
  }

  int _maybeTimeExtensionBonus() {
    if (mode != GameMode.blitz) return 0;
    var existing = 0;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if ((grid[r][c]?.bonusSeconds ?? 0) > 0) existing++;
      }
    }
    return PacingDirectorAlgorithm.blitzTimeExtensionRoll(
      remainingSeconds: remainingSeconds,
      existingTimeGemsOnBoard: existing,
      random: _random,
    );
  }

  void _collectTimeExtension(Tile t, GridCoord pos, List<GameEvent> events) {
    if (mode == GameMode.blitz && t.bonusSeconds > 0) {
      reserveBonusSeconds += t.bonusSeconds;
      events.add(CascadeBannerEvent(
        text: '+${t.bonusSeconds}s TIME!',
        cascadeStep: 1,
        accentColor: const Color(0xFF40C4FF),
      ));
    }
  }

  int _damageAdjacentObstacles(
    Set<GridCoord> clearedGems,
    List<GameEvent> events, {
    Set<GridCoord>? damagedObstacles,
    Set<GridCoord>? mirrorClearedOut,
    List<({GridCoord coord, Tile tile})>? mirrorTriggeredOut,
  }) {
    final damaged = damagedObstacles ?? <GridCoord>{};
    var obstaclePts = 0;
    const dirs = [
      GridCoord(-1, 0),
      GridCoord(1, 0),
      GridCoord(0, -1),
      GridCoord(0, 1),
    ];
    for (final g in clearedGems) {
      for (final d in dirs) {
        final adj = GridCoord(g.row + d.row, g.col + d.col);
        if (adj.isValid && damaged.add(adj)) {
          final t = grid[adj.row][adj.col];
          if (t != null && t.isObstacle) {
            obstaclePts += _damageObstacle(
              adj,
              events,
              mirrorClearedOut: mirrorClearedOut,
              mirrorTriggeredOut: mirrorTriggeredOut,
            );
          }
        }
      }
    }
    return obstaclePts;
  }

  int _damageObstacle(
    GridCoord pos,
    List<GameEvent> events, {
    Set<GridCoord>? mirrorClearedOut,
    List<({GridCoord coord, Tile tile})>? mirrorTriggeredOut,
  }) {
    final t = grid[pos.row][pos.col];
    if (t == null || !t.isObstacle) return 0;

    if (t.hp > 1) {
      grid[pos.row][pos.col] = t.copyWith(hp: t.hp - 1);
      _dealBossDamage(8);
      events.add(SoundEffectEvent(SoundEffectType.digEarth, col: pos.col));
      events.add(TileShatterEvent(
        coord: pos,
        color: t.isMagmaCore
            ? const Color(0xFFFF7043)
            : (t.isColorSeal ? t.color.highlightColor : const Color(0xFF8D6E63)),
        isSpecial: t.isMagmaCore || t.isColorSeal,
      ));
      return 0;
    }

    if (t.kind == CellKind.magmaCore) {
      campaignObstaclesCleared++;
      _dealBossDamage(30);
      _chargeResonance(18.0, events: events);
      final palette = BoardGenerator.paletteForCount(activeColorCount);
      final hatchedColor = palette[_random.nextInt(palette.length)];
      grid[pos.row][pos.col] = Tile(
        id: _generator.allocateId(),
        kind: CellKind.gem,
        color: hatchedColor,
        special: SpecialType.powerBlaster,
      );
      final pts = 350 * _levelPointMultiplier;
      events.add(SoundEffectEvent(SoundEffectType.magmaHatch, col: pos.col));
      events.add(ScorePopupEvent(
        coord: pos,
        points: pts,
        color: const Color(0xFFFFAB40),
        isBig: true,
      ));
      events.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFFFF6D00),
        isSpecial: true,
      ));
      return pts;
    }

    if (t.kind == CellKind.spreadingMoss) {
      grid[pos.row][pos.col] = null;
      _mossClearedThisTurn = true;
      campaignObstaclesCleared++;
      _dealBossDamage(16);
      _chargeResonance(12.0, events: events);
      final mossPts = 160 * _levelPointMultiplier;
      events.add(SoundEffectEvent(SoundEffectType.digEarth, col: pos.col));
      events.add(ScorePopupEvent(
        coord: pos,
        points: mossPts,
        color: const Color(0xFF69F0AE),
      ));
      events.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFF00E676),
        isSpecial: true,
      ));
      return mossPts;
    }

    if (t.kind == CellKind.colorSeal) {
      grid[pos.row][pos.col] = null;
      campaignObstaclesCleared++;
      _dealBossDamage(25);
      _chargeResonance(18.0, events: events);
      final sealPts = 320 * _levelPointMultiplier;
      events.add(SoundEffectEvent(SoundEffectType.chainUnlock, col: pos.col));
      events.add(ShockwaveEvent(
        center: pos,
        radiusCells: 1.8,
        color: t.color.highlightColor,
        shakeIntensity: 2.5,
      ));
      events.add(ScorePopupEvent(
        coord: pos,
        points: sealPts,
        color: t.color.highlightColor,
        isBig: true,
      ));
      events.add(TileShatterEvent(
        coord: pos,
        color: t.color.primaryColor,
        isSpecial: true,
      ));
      return sealPts;
    }

    if (t.kind == CellKind.mirrorPrism) {
      grid[pos.row][pos.col] = null;
      campaignObstaclesCleared++;
      _dealBossDamage(22);
      _chargeResonance(18.0, events: events);
      var pts = 220 * _levelPointMultiplier;
      events.add(SoundEffectEvent(SoundEffectType.mirrorDeflect, col: pos.col));
      events.add(CrossBeamEvent(
        center: pos,
        rowSpan: 1,
        colSpan: 1,
        color: const Color(0xFF80DEEA),
      ));
      events.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFFE0F7FA),
        isSpecial: true,
      ));
      const rays = [
        GridCoord(-1, 0),
        GridCoord(1, 0),
        GridCoord(0, -1),
        GridCoord(0, 1),
      ];
      for (final d in rays) {
        for (var step = 1; step <= 3; step++) {
          final rayPos = GridCoord(pos.row + d.row * step, pos.col + d.col * step);
          if (!rayPos.isValid) break;
          final cell = grid[rayPos.row][rayPos.col];
          if (cell == null) continue;
          if (cell.isObstacle) break;
          if (cell.isSpecial && mirrorTriggeredOut != null) {
            mirrorTriggeredOut.add((coord: rayPos, tile: cell));
          }
          if (mirrorClearedOut != null) {
            mirrorClearedOut.add(rayPos);
          } else {
            if (isCampaignStage && cell.isGem && !cell.isPrismatic) {
              if (campaignTargetColorA != null &&
                  cell.color == campaignTargetColorA) {
                campaignColorCountA++;
              }
              if (campaignTargetColorB != null &&
                  cell.color == campaignTargetColorB) {
                campaignColorCountB++;
              }
            }
            if (cell.isChainLocked) {
              grid[rayPos.row][rayPos.col] = cell.copyWith(kind: CellKind.gem);
              campaignObstaclesCleared++;
            } else {
              grid[rayPos.row][rayPos.col] = null;
            }
          }
          events.add(TileShatterEvent(
            coord: rayPos,
            color: cell.color.primaryColor,
            isSpecial: cell.isSpecial,
          ));
          pts += 25 * _levelPointMultiplier;
        }
      }
      events.add(ScorePopupEvent(
        coord: pos,
        points: pts,
        color: const Color(0xFF80DEEA),
        isBig: true,
      ));
      return pts;
    }

    grid[pos.row][pos.col] = null;
    campaignObstaclesCleared++;
    _dealBossDamage(12);
    events.add(SoundEffectEvent(SoundEffectType.digEarth, col: pos.col));
    if (t.kind == CellKind.relic) {
      final relicPts = 500 * _levelPointMultiplier;
      remainingSeconds += 5.0;
      _chargeResonance(20.0, events: events);
      events.add(ScorePopupEvent(
        coord: pos,
        points: relicPts,
        color: const Color(0xFFFFD54F),
        isBig: true,
      ));
      events.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFFFFCA28),
        isSpecial: true,
      ));
      return relicPts;
    } else {
      const dirtPts = 75;
      events.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFF6D4C41),
        isSpecial: false,
      ));
      return dirtPts;
    }
  }

  /// Excavation check: if all obstacles down through [depthLineRow] (rows 0..6) are cleared,
  /// scroll board upward by 3 rows, revealing deeper stone/relics at the bottom & adding +30s!
  bool checkExcavationDepthScroll() {
    if (mode != GameMode.excavation) return false;
    for (var r = 0; r <= depthLineRow; r++) {
      for (var c = 0; c < 8; c++) {
        if (grid[r][c]?.isObstacle ?? false) {
          return false;
        }
      }
    }

    // Scroll everything up 3 rows!
    excavationLevel++;
    depthMeters += 100;
    remainingSeconds += 30.0;
    stage = excavationLevel;

    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 8; c++) {
        grid[r][c] = grid[r + 3][c];
      }
    }
    for (var r = 5; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        grid[r][c] = _generator.spawnExcavationCell(excavationLevel);
      }
    }
    // Ensure board remains playable with no pre-existing matches before building drop metadata.
    _stabilizeBoardAfterScroll();

    final scrollDrops = <GravityDrop>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final t = grid[r][c];
        if (t != null) {
          scrollDrops.add(GravityDrop(
            tileId: t.id,
            col: c,
            fromRow: (r + 3).toDouble(),
            toRow: r,
          ));
        }
      }
    }
    final immutableDrops = List<GravityDrop>.unmodifiable(scrollDrops);
    lastScrollDrops = immutableDrops;
    _pendingEvents.add(DepthScrollEvent(
      rowsScrolled: 3,
      depthMeters: depthMeters,
      bonusSeconds: 30,
      scrollDrops: immutableDrops,
    ));
    return true;
  }

  static bool _isMatchableGem(Tile? t) =>
      t != null && t.isGem && !t.isPrismatic;

  Set<GemColor> _forbiddenReplacementColors(int r, int c) {
    final forbidden = <GemColor>{};
    if (c >= 2 &&
        _isMatchableGem(grid[r][c - 1]) &&
        _isMatchableGem(grid[r][c - 2]) &&
        grid[r][c - 1]!.color == grid[r][c - 2]!.color) {
      forbidden.add(grid[r][c - 1]!.color);
    }
    if (c + 2 < 8 &&
        _isMatchableGem(grid[r][c + 1]) &&
        _isMatchableGem(grid[r][c + 2]) &&
        grid[r][c + 1]!.color == grid[r][c + 2]!.color) {
      forbidden.add(grid[r][c + 1]!.color);
    }
    if (c >= 1 &&
        c + 1 < 8 &&
        _isMatchableGem(grid[r][c - 1]) &&
        _isMatchableGem(grid[r][c + 1]) &&
        grid[r][c - 1]!.color == grid[r][c + 1]!.color) {
      forbidden.add(grid[r][c - 1]!.color);
    }
    if (r >= 2 &&
        _isMatchableGem(grid[r - 1][c]) &&
        _isMatchableGem(grid[r - 2][c]) &&
        grid[r - 1][c]!.color == grid[r - 2][c]!.color) {
      forbidden.add(grid[r - 1][c]!.color);
    }
    if (r + 2 < 8 &&
        _isMatchableGem(grid[r + 1][c]) &&
        _isMatchableGem(grid[r + 2][c]) &&
        grid[r + 1][c]!.color == grid[r + 2][c]!.color) {
      forbidden.add(grid[r + 1][c]!.color);
    }
    if (r >= 1 &&
        r + 1 < 8 &&
        _isMatchableGem(grid[r - 1][c]) &&
        _isMatchableGem(grid[r + 1][c]) &&
        grid[r - 1][c]!.color == grid[r + 1][c]!.color) {
      forbidden.add(grid[r - 1][c]!.color);
    }
    const offsets = [
      [-1, -1],
      [-1, 0],
      [0, -1],
      [0, 0],
    ];
    for (final off in offsets) {
      final r0 = r + off[0];
      final c0 = c + off[1];
      if (r0 < 0 || c0 < 0 || r0 + 1 >= 8 || c0 + 1 >= 8) continue;
      GemColor? matchColor;
      var count = 0;
      for (var dr = 0; dr <= 1; dr++) {
        for (var dc = 0; dc <= 1; dc++) {
          final rr = r0 + dr;
          final cc = c0 + dc;
          if (rr == r && cc == c) continue;
          final t = grid[rr][cc];
          if (_isMatchableGem(t)) {
            if (matchColor == null) {
              matchColor = t!.color;
              count = 1;
            } else if (matchColor == t!.color) {
              count++;
            }
          }
        }
      }
      if (count == 3 && matchColor != null) {
        forbidden.add(matchColor);
      }
    }
    return forbidden;
  }

  void _breakInitialMatches() {
    for (var attempt = 0; attempt < 24; attempt++) {
      final matches = MatchDetector.findMatches(grid);
      if (matches.isEmpty) break;
      for (final m in matches) {
        // Prefer replacing a normal gem before touching specials
        GridCoord? target;
        for (final cell in m.cells) {
          final t = grid[cell.row][cell.col];
          if (t != null && t.isGem && !t.isSpecial) {
            target = cell;
            break;
          }
        }
        target ??= m.cells.firstWhere(
          (cell) => _isMatchableGem(grid[cell.row][cell.col]),
          orElse: () => m.cells.first,
        );
        final t = grid[target.row][target.col];
        if (t != null && t.isGem) {
          final forbidden = _forbiddenReplacementColors(target.row, target.col);
          forbidden.add(t.color);
          GemColor? safeColor;
          for (final candidate in GemColor.values) {
            if (!forbidden.contains(candidate)) {
              safeColor = candidate;
              break;
            }
          }
          safeColor ??=
              GemColor.values[(t.color.index + 1) % GemColor.values.length];
          grid[target.row][target.col] = t.copyWith(color: safeColor);
        }
      }
    }
  }

  void _stabilizeBoardAfterScroll() {
    _breakInitialMatches();
    if (BoardGenerator.findAllValidMoves(grid).isEmpty) {
      rescrambleBoard();
    }
  }

  void _updateIceDefenseOnCleared(
    Set<GridCoord> clearedCells,
    List<GameEvent> events,
  ) {
    if (mode != GameMode.iceDefense) return;
    final colsHit = <int>{};
    for (final cell in clearedCells) {
      colsHit.add(cell.col);
    }
    for (final c in colsHit) {
      final prevHeight = iceHeight[c];
      if (prevHeight > 0) {
        final newHeight = max(0, prevHeight - 2);
        iceHeight[c] = newHeight;
        for (var r = 0; r < 8; r++) {
          final cell = grid[r][c];
          if (cell != null && cell.hasFrostShell && (8 - r) > newHeight) {
            grid[r][c] = cell.copyWith(hasFrostShell: false);
          }
        }
        events.add(IceCrackEvent(
          col: c,
          newHeight: newHeight,
          cleared: newHeight == 0,
        ));
      }
      iceProgress[c] = max(0.0, iceProgress[c] - 0.65);
    }
    if (iceHeight.every((h) => h < 8)) {
      iceWarningCountdown = -1.0;
    }
  }

  void _addCardToHand(GemColor color, List<GameEvent> events) {
    currentHand.add(color);
    if (currentHand.length >= 5) {
      final rank = evaluateCrystalHand(currentHand);
      handsCompleted++;
      final wasCursed = cursedRank != null && rank == cursedRank;
      var curseDismissed = false;
      var skullAdded = false;
      var pts = rank.bonusPoints * _levelPointMultiplier;

      if (wasCursed) {
        if (_random.nextDouble() < 0.55) {
          curseDismissed = true;
          pts = (pts * 1.5).round();
          cursedRank = _pickNextCursedRank();
        } else {
          skullAdded = true;
          skulls++;
          if (skulls >= 3) {
            isGameOver = true;
            gameOverReason = GameOverReason.cursedSkulls;
          } else {
            cursedRank = _pickNextCursedRank();
          }
        }
      } else if (handsCompleted % 2 == 0) {
        cursedRank = _pickNextCursedRank();
      }

      _awardPoints(pts);
      final evaluation = HandEvaluation(
        rank: rank,
        points: pts,
        wasCursed: wasCursed,
        curseDismissed: curseDismissed,
        skullAdded: skullAdded,
      );
      lastHandEvaluation = evaluation;

      events.add(HandEvaluatedEvent(
        evaluation: evaluation,
        skullAdded: skullAdded,
        curseDismissed: curseDismissed,
      ));

      events.add(CascadeBannerEvent(
        text: wasCursed
            ? (curseDismissed ? 'CURSE BANISHED!' : 'CURSED SKULL!')
            : '${rank.label.toUpperCase()}!',
        cascadeStep: 2,
        accentColor: skullAdded
            ? const Color(0xFFFF5252)
            : const Color(0xFFFFD54F),
      ));
      currentHand.clear();
      handRedrawUsed = false;
    }
  }

  PokerRank _pickNextCursedRank() {
    return PacingDirectorAlgorithm.pickFairCursedRank(
      skulls: skulls,
      random: _random,
    );
  }

  void _awardPoints(int pts) {
    final effectivePts =
        (supportsResonanceOverdrive && isOverdriveActive) ? pts * 2 : pts;
    score += effectivePts;
    if (mode == GameMode.classic) {
      stageProgress += effectivePts;
      if (!isCampaignStage && stageProgress >= stageTarget) {
        stageJustCompleted = true;
      }
    }
  }

  void _chargeResonance(double amount, {List<GameEvent>? events}) {
    if (!supportsResonanceOverdrive || isGameOver || amount <= 0) return;
    if (isOverdriveActive) return;
    resonanceCharge = (resonanceCharge + amount).clamp(0.0, 100.0);
    if (resonanceCharge >= 100.0) {
      resonanceCharge = 0.0;
      if (mode == GameMode.blitz ||
          mode == GameMode.excavation ||
          mode == GameMode.iceDefense) {
        overdriveSecondsRemaining = 8.0;
      } else {
        overdriveTurnsRemaining = 3;
      }
      final sink = events ?? _pendingEvents;
      sink.add(const ResonanceOverdriveEvent(activated: true));
      sink.add(const SoundEffectEvent(SoundEffectType.overdriveSurge));
      sink.add(const CascadeBannerEvent(
        text: 'PRISM OVERDRIVE 2×!',
        cascadeStep: 3,
        accentColor: Color(0xFF40E0FF),
      ));
    }
  }

  void _dealBossDamage(int dmg) {
    if (!isCampaignStage ||
        !isCampaignBoss ||
        bossMaxHp <= 0 ||
        bossHp <= 0 ||
        dmg <= 0) {
      return;
    }
    final scaled = isOverdriveActive ? (dmg * 1.5).round() : dmg;
    bossHp = max(0, bossHp - scaled);
  }

  void _progressColorSeals(
    Map<GemColor, int> clearedByColor,
    List<GameEvent>? events,
  ) {
    final sink = events ?? _pendingEvents;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final t = grid[r][c];
        if (t != null && t.kind == CellKind.colorSeal) {
          final count = clearedByColor[t.color] ?? 0;
          if (count <= 0) continue;
          final nextHp = t.hp - count;
          final pos = GridCoord(r, c);
          if (nextHp > 0) {
            grid[r][c] = t.copyWith(hp: nextHp);
            sink.add(TileShatterEvent(
              coord: pos,
              color: t.color.highlightColor,
              isSpecial: true,
            ));
          } else {
            grid[r][c] = t.copyWith(hp: 1);
            final pts = _damageObstacle(pos, sink);
            _awardPoints(pts);
          }
        }
      }
    }
  }

  List<GridCoord> _pickBestSeekerTargets(int count, Set<GridCoord> exclude) {
    if (count <= 0) return const [];
    final isRelicChuteStage = isCampaignStage &&
        campaignObjectiveKind == CampaignObjectiveKind.relicExcavation;
    final relicCols = <int, int>{}; // col -> lowest relic row
    if (isRelicChuteStage) {
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          if (grid[r][c]?.kind == CellKind.relic) {
            relicCols[c] = max(relicCols[c] ?? -1, r);
          }
        }
      }
    }

    final scored = <({GridCoord coord, double weight})>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final pos = GridCoord(r, c);
        if (exclude.contains(pos)) continue;
        final t = grid[r][c];
        if (t == null) continue;
        if (isRelicChuteStage && t.kind == CellKind.relic) {
          // On Relic Chute stages, preserve the relic and target blocks underneath it!
          continue;
        }

        var w = 15.0;
        switch (t.kind) {
          case CellKind.magmaCore:
            w = 155.0 + t.hp * 6.0;
            break;
          case CellKind.colorSeal:
            w = 148.0 + (6 - min(5, t.hp)) * 3.0;
            break;
          case CellKind.spreadingMoss:
            w = 142.0;
            break;
          case CellKind.chainLock:
            w = 136.0;
            break;
          case CellKind.mirrorPrism:
            w = 130.0;
            break;
          case CellKind.relic:
            w = 128.0;
            break;
          case CellKind.stone:
          case CellKind.dirt:
            w = 112.0 + t.hp * 6.0;
            if (relicCols.containsKey(c) && r > relicCols[c]!) {
              w += 38.0; // Prioritize digging directly under suspended relics!
            }
            break;
          case CellKind.gem:
            if (relicCols.containsKey(c) && r > relicCols[c]!) {
              w += 75.0;
            }
            if (t.hasFrostShell) {
              w += 85.0;
            }
            if (mode == GameMode.iceDefense && iceHeight[c] > 0) {
              w += 55.0 + iceHeight[c] * 6.0;
            }
            if (isCampaignStage && !t.isPrismatic) {
              if (campaignTargetColorA != null &&
                  campaignColorCountA < campaignClearGoalA &&
                  t.color == campaignTargetColorA) {
                w += 72.0;
              } else if (campaignTargetColorB != null &&
                  campaignColorCountB < campaignClearGoalB &&
                  t.color == campaignTargetColorB) {
                w += 68.0;
              }
            }
            if (t.isGoldenSurge || t.bonusSeconds > 0) {
              w += 62.0;
            }
            if (t.isSpecial) {
              w += 34.0;
            }
            break;
        }
        // Subtle center tie-breaker + deterministic micro-jitter
        w += (7.0 - ((r - 3.5).abs() + (c - 3.5).abs())) * 0.4 +
            _random.nextDouble() * 0.25;
        scored.add((coord: pos, weight: w));
      }
    }
    scored.sort((a, b) => b.weight.compareTo(a.weight));
    return [
      for (var i = 0; i < min(count, scored.length); i++) scored[i].coord,
    ];
  }

  /// Completes stage transition once cascades finish settling.
  void completeStageTransition() {
    if (!stageJustCompleted) return;
    stageJustCompleted = false;
    while (stageProgress >= stageTarget) {
      stageProgress -= stageTarget;
      stage++;
    }
    grid = _generator.generatePlayableGemBoard(colorCount: activeColorCount);
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
  }

  int get _levelPointMultiplier {
    if (isCampaignStage) return max(1, (campaignLevel + 1) ~/ 2);
    if (mode == GameMode.classic) return stage;
    if (mode == GameMode.excavation) return excavationLevel;
    return 1;
  }

  /// Evaluates post-cascade deadlock and updates game-over or auto-rescramble state.
  /// Returns true if the board was automatically scrambled.
  bool checkDeadlockAfterTurn() {
    if (isGameOver) return false;
    cascadeStep = 0;
    droughtTurns = _turnHadSpecialOrCascade ? 0 : (droughtTurns + 1);
    _turnHadSpecialOrCascade = false;

    final committedTurn = _playerMoveCommittedThisTurn;
    _playerMoveCommittedThisTurn = false;

    if (isCampaignStage) {
      if (isCampaignObjectiveMet) {
        _mossClearedThisTurn = false;
        isGameOver = true;
        gameOverReason = GameOverReason.campaignCleared;
        return false;
      }
      if (movesRemaining <= 0) {
        _mossClearedThisTurn = false;
        isGameOver = true;
        gameOverReason = GameOverReason.outOfMoves;
        return false;
      }
    }

    if (committedTurn) {
      if (overdriveTurnsRemaining > 0) {
        overdriveTurnsRemaining--;
      }
      // Spreading Moss: grows by +1 orthogonal cell if zero moss was cleared this turn!
      if (!_mossClearedThisTurn) {
        _growSpreadingMossOneCell();
      }
      _mossClearedThisTurn = false;

      // Ruin Guardian Boss Hazard Cycle: every 3 moves, casts 1-2 crystal seals!
      if (isCampaignStage &&
          isCampaignBoss &&
          bossMaxHp > 0 &&
          bossHp > 0 &&
          movesRemaining > 0) {
        bossHazardCountdown--;
        if (bossHazardCountdown <= 0) {
          bossHazardCountdown = 3;
          _castGuardianBossHazards();
        }
      }
    } else {
      _mossClearedThisTurn = false;
    }

    final moves = BoardGenerator.findAllValidMoves(grid);
    validMovesCached = moves.length;
    if (moves.isNotEmpty) return false;

    if (mode == GameMode.classic && !isCampaignStage) {
      isGameOver = true;
      gameOverReason = GameOverReason.noMoreMoves;
      return false;
    } else {
      rescrambleBoard();
      validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
      return true;
    }
  }

  void _growSpreadingMossOneCell() {
    const dirs = [
      GridCoord(-1, 0),
      GridCoord(1, 0),
      GridCoord(0, -1),
      GridCoord(0, 1),
    ];
    final candidates = <GridCoord>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if (grid[r][c]?.kind == CellKind.spreadingMoss) {
          for (final d in dirs) {
            final nb = GridCoord(r + d.row, c + d.col);
            if (!nb.isValid) continue;
            final nt = grid[nb.row][nb.col];
            if (nt != null &&
                nt.kind == CellKind.gem &&
                !nt.isSpecial &&
                !nt.isGoldenSurge &&
                nt.bonusSeconds == 0) {
              candidates.add(nb);
            }
          }
        }
      }
    }
    if (candidates.isEmpty) return;
    final chosen = candidates[_random.nextInt(candidates.length)];
    grid[chosen.row][chosen.col] = Tile(
      id: _generator.allocateId(),
      kind: CellKind.spreadingMoss,
      color: GemColor.emerald,
      hp: 1,
    );
    _pendingEvents.add(TileShatterEvent(
      coord: chosen,
      color: const Color(0xFF00E676),
      isSpecial: false,
    ));
  }

  void _castGuardianBossHazards() {
    final cleanGems = <GridCoord>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final t = grid[r][c];
        if (t != null &&
            t.kind == CellKind.gem &&
            !t.isSpecial &&
            !t.isGoldenSurge) {
          cleanGems.add(GridCoord(r, c));
        }
      }
    }
    if (cleanGems.isEmpty) return;
    cleanGems.shuffle(_random);
    final castCount = min(campaignLevel >= 10 ? 2 : 1, cleanGems.length);
    final affected = <GridCoord>[];
    for (var i = 0; i < castCount; i++) {
      final pos = cleanGems[i];
      final cur = grid[pos.row][pos.col]!;
      grid[pos.row][pos.col] = cur.copyWith(kind: CellKind.chainLock, hp: 1);
      affected.add(pos);
      _pendingEvents.add(TileShatterEvent(
        coord: pos,
        color: const Color(0xFFFF5252),
        isSpecial: true,
      ));
    }
    final label = bossName.isEmpty ? 'RUIN GUARDIAN' : bossName.toUpperCase();
    _pendingEvents.add(BossHazardEvent(
      bossName: bossName.isEmpty ? 'Ruin Guardian' : bossName,
      targets: affected,
    ));
    _pendingEvents.add(const SoundEffectEvent(SoundEffectType.bossRoar));
    _pendingEvents.add(CascadeBannerEvent(
      text: '$label SEAL!',
      cascadeStep: 2,
      accentColor: const Color(0xFFFF5252),
    ));
  }

  /// Booster 1: Crystal Hammer smashes any gem (activating specials) or damages obstacles / unlocks chainLock.
  List<DetonationWave> applyCrystalHammer(GridCoord target) {
    if (isGameOver || !target.isValid) return const [];
    final t = grid[target.row][target.col];
    if (t == null) return const [];

    final events = <GameEvent>[];
    if (t.isChainLocked) {
      grid[target.row][target.col] = t.copyWith(kind: CellKind.gem);
      campaignObstaclesCleared++;
      _dealBossDamage(12);
      events.add(SoundEffectEvent(SoundEffectType.chainUnlock, col: target.col));
      events.add(TileShatterEvent(
        coord: target,
        color: const Color(0xFFB0BEC5),
        isSpecial: true,
      ));
      return [
        DetonationWave(
          clearedCells: const {},
          spawnedSpecials: const {},
          events: events,
          pointsAwarded: 0,
          cascadeStep: 0,
          tileSnapshots: {target: t},
          hitStopMs: 45,
        ),
      ];
    }

    if (t.isObstacle) {
      final mirrorCleared = <GridCoord>{};
      final mirrorTriggered = <({GridCoord coord, Tile tile})>[];
      final pts = _damageObstacle(
        target,
        events,
        mirrorClearedOut: mirrorCleared,
        mirrorTriggeredOut: mirrorTriggered,
      );
      final cleared = <GridCoord>{
        if (grid[target.row][target.col] == null) target,
        ...mirrorCleared,
      };
      final snaps = <GridCoord, Tile>{target: t, ..._snapshotCells(mirrorCleared)};
      if (mirrorCleared.isNotEmpty) {
        _applyClearToGrid(mirrorCleared, const {}, events: events);
      }
      _awardPoints(pts);
      final waves = <DetonationWave>[
        DetonationWave(
          clearedCells: cleared,
          spawnedSpecials: const {},
          events: events,
          pointsAwarded: pts,
          cascadeStep: 0,
          tileSnapshots: snaps,
          hitStopMs: 55,
        ),
      ];
      if (mirrorTriggered.isNotEmpty) {
        waves.addAll(_expandSpecialDescriptorChain(
          mirrorTriggered,
          alreadyCleared: cleared,
          stepOverride: 0,
        ));
      }
      return waves;
    }

    if (t.isSpecial) {
      return _expandSpecialDescriptorChain(
        [(coord: target, tile: t)],
        alreadyCleared: <GridCoord>{},
        stepOverride: 0,
      );
    }

    final pts = 100 * _levelPointMultiplier;
    _collectTimeExtension(t, target, events);
    events.add(TileShatterEvent(
      coord: target,
      color: t.color.primaryColor,
      isSpecial: false,
    ));
    events.add(ScorePopupEvent(
      coord: target,
      points: pts,
      color: t.color.highlightColor,
      isBig: true,
    ));
    events.add(SoundEffectEvent(SoundEffectType.powerBlaster, col: target.col));
    events.add(TurnTelemetryEvent(
      gemsCleared: 1,
      specialsTriggered: 0,
      specialsForged: 0,
      quadsFormed: 0,
      cascadeStep: 0,
      colorCounts: {t.color: 1},
    ));

    final snap = {target: t};
    _applyClearToGrid({target}, const {}, events: events);
    _awardPoints(pts);
    _updateIceDefenseOnCleared({target}, events);
    if (mode == GameMode.excavation || isCampaignStage) {
      final obPts = _damageAdjacentObstacles({target}, events);
      _awardPoints(obPts);
    }
    return [
      DetonationWave(
        clearedCells: {target},
        spawnedSpecials: const {},
        events: events,
        pointsAwarded: pts,
        cascadeStep: 0,
        tileSnapshots: snap,
        hitStopMs: 45,
      ),
    ];
  }

  /// Booster 2: Nova Wand upgrades any gem into a Power-Blaster (or CrossNova/SuperNova/PrismaticOrb).
  bool applyNovaWand(GridCoord target) {
    if (isGameOver || !target.isValid) return false;
    final t = grid[target.row][target.col];
    if (t == null || !t.isSwappable || t.isPrismatic) return false;
    final upgraded = switch (t.special) {
      SpecialType.none => SpecialType.powerBlaster,
      SpecialType.powerBlaster || SpecialType.prismSeeker => SpecialType.crossNova,
      SpecialType.crossNova => SpecialType.superNova,
      _ => SpecialType.prismaticOrb,
    };
    grid[target.row][target.col] = t.copyWith(special: upgraded);
    return true;
  }

  /// Second-Wind Continue: grants mode-specific revival from Game Over!
  bool applySecondWindContinue() {
    if (!isGameOver) return false;
    final reason = gameOverReason;
    isGameOver = false;
    gameOverReason = null;
    cascadeStep = 0;

    switch (reason) {
      case GameOverReason.noMoreMoves:
        rescrambleBoard();
        break;
      case GameOverReason.timeUp:
        remainingSeconds += 15.0;
        inLastHurrah = mode == GameMode.blitz;
        break;
      case GameOverReason.iceFrozen:
        for (var i = 0; i < 8; i++) {
          iceHeight[i] = max(0, iceHeight[i] - 3);
          iceProgress[i] = 0.0;
        }
        for (var r = 0; r < 8; r++) {
          for (var c = 0; c < 8; c++) {
            final t = grid[r][c];
            if (t != null && t.hasFrostShell && (8 - r) > iceHeight[c]) {
              grid[r][c] = t.copyWith(hasFrostShell: false);
            }
          }
        }
        iceWarningCountdown = -1.0;
        break;
      case GameOverReason.cursedSkulls:
        skulls = max(0, skulls - 1);
        cursedRank = _pickNextCursedRank();
        break;
      case GameOverReason.outOfMoves:
        movesRemaining += 5;
        if (BoardGenerator.findAllValidMoves(grid).isEmpty) {
          rescrambleBoard();
        }
        break;
      case GameOverReason.campaignCleared:
        isGameOver = true;
        gameOverReason = GameOverReason.campaignCleared;
        return false;
      case null:
        break;
    }
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
    return true;
  }

  /// Campaign Victory Bonus Time / Gleam Rush Finale: converts leftover moves into
  /// Power-Blaster, Prism-Seeker, and Cross-Nova tiles on clean cells and detonates them!
  List<DetonationWave> resolveBonusMovesFinale() {
    if (movesRemaining <= 0) return const [];
    final count = min(movesRemaining, 8);
    movesRemaining = 0;
    final candidates = <GridCoord>[];
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final t = grid[r][c];
        if (t != null && t.isSwappable && !t.isSpecial) {
          candidates.add(GridCoord(r, c));
        }
      }
    }
    candidates.shuffle(_random);
    const finaleSpecials = [
      SpecialType.powerBlaster,
      SpecialType.prismSeeker,
      SpecialType.crossNova,
    ];
    final descriptors = <({GridCoord coord, Tile tile})>[];
    for (var i = 0; i < min(count, candidates.length); i++) {
      final pos = candidates[i];
      final cur = grid[pos.row][pos.col]!;
      final special = finaleSpecials[i % finaleSpecials.length];
      final converted = cur.copyWith(special: special);
      grid[pos.row][pos.col] = converted;
      descriptors.add((coord: pos, tile: converted));
    }
    if (descriptors.isEmpty) return const [];
    return _expandSpecialDescriptorChain(
      descriptors,
      alreadyCleared: <GridCoord>{},
      maxPerWave: 2,
      stepOverride: 2,
    );
  }

  /// Card-Match Mode tactile perk: re-rolls one slot in current 5-card hand (max 1 per hand).
  bool redrawHandCard(int slotIndex) {
    if (mode != GameMode.cardMatch ||
        isGameOver ||
        handRedrawUsed ||
        slotIndex < 0 ||
        slotIndex >= currentHand.length) {
      return false;
    }
    final palette = BoardGenerator.paletteForCount(activeColorCount);
    final current = currentHand[slotIndex];
    final alternatives = [
      for (final c in palette)
        if (c != current) c,
    ];
    if (alternatives.isEmpty) return false;
    currentHand[slotIndex] = alternatives[_random.nextInt(alternatives.length)];
    handRedrawUsed = true;
    return true;
  }

  /// Card-Match Mode tactical choice: banks a valid 3-or-4-card pair/set early at 75% payout
  /// so players can lock points or dodge an impending Cursed Skull 5-card hand!
  bool bankCurrentHandEarly() {
    if (mode != GameMode.cardMatch ||
        isGameOver ||
        currentHand.length < 3 ||
        currentHand.length >= 5) {
      return false;
    }
    final partialRank = evaluatePartialCrystalHand(currentHand);
    if (partialRank == PokerRank.highCard) return false;
    handsCompleted++;
    final pts = (partialRank.bonusPoints * _levelPointMultiplier * 0.75).round();
    _awardPoints(pts);
    final evaluation = HandEvaluation(
      rank: partialRank,
      points: pts,
      wasCursed: false,
      curseDismissed: false,
      skullAdded: false,
    );
    lastHandEvaluation = evaluation;
    _pendingEvents.add(HandEvaluatedEvent(
      evaluation: evaluation,
      skullAdded: false,
      curseDismissed: false,
    ));
    _pendingEvents.add(CascadeBannerEvent(
      text: 'BANKED ${partialRank.label.toUpperCase()}!',
      cascadeStep: 1,
      accentColor: const Color(0xFF69F0AE),
    ));
    currentHand.clear();
    handRedrawUsed = false;
    return true;
  }

  /// Card-Match Mode tactical choice: spends 1 Purify charge (or 35% Fever/Resonance)
  /// to reroll the active Cursed Skull rank to a safer rank.
  bool purifyCursedRank() {
    if (mode != GameMode.cardMatch || isGameOver || cursedRank == null) {
      return false;
    }
    if (cursePurifiesRemaining > 0) {
      cursePurifiesRemaining--;
    } else if (feverCharge >= 0.35) {
      feverCharge = max(0.0, feverCharge - 0.35);
    } else {
      return false;
    }
    final prev = cursedRank!;
    const pool = [
      PokerRank.onePair,
      PokerRank.twoPair,
      PokerRank.threeOfAKind,
      PokerRank.fullHouse,
    ];
    final options = [
      for (final r in pool)
        if (r != prev) r,
    ];
    cursedRank = options[_random.nextInt(options.length)];
    _pendingEvents.add(const SoundEffectEvent(SoundEffectType.chainUnlock));
    _pendingEvents.add(const CascadeBannerEvent(
      text: 'CURSE PURIFIED!',
      cascadeStep: 2,
      accentColor: Color(0xFF80DEEA),
    ));
    return true;
  }

  void rescrambleBoard() {
    final preservedSpecials = <GridCoord, Tile>{};
    var hasObstacles = false;
    final obstacles = List<List<Tile?>>.generate(8, (r) {
      return List<Tile?>.generate(8, (c) {
        final t = grid[r][c];
        if (t == null) return null;
        if (t.isObstacle || t.isChainLocked) {
          hasObstacles = true;
          return t;
        }
        if (t.isSpecial) preservedSpecials[GridCoord(r, c)] = t;
        return null;
      });
    });

    for (var attempt = 0; attempt < 24; attempt++) {
      grid = _generator.generatePlayableGemBoard(
        templateObstacles: hasObstacles ? obstacles : null,
        preservedSpecials:
            preservedSpecials.isNotEmpty ? preservedSpecials : null,
        colorCount: activeColorCount,
      );
      if (MatchDetector.findMatches(grid).isNotEmpty) {
        _breakInitialMatches();
      }
      if (MatchDetector.findMatches(grid).isEmpty) {
        final moves = BoardGenerator.findAllValidMoves(grid);
        if (moves.isNotEmpty) {
          validMovesCached = moves.length;
          return;
        }
      }
    }
    validMovesCached = BoardGenerator.findAllValidMoves(grid).length;
  }

  MovePair? getHintMove() {
    final priority = <GemColor>{
      if (isCampaignStage &&
          campaignTargetColorA != null &&
          campaignColorCountA < campaignClearGoalA)
        campaignTargetColorA!,
      if (isCampaignStage &&
          campaignTargetColorB != null &&
          campaignColorCountB < campaignClearGoalB)
        campaignTargetColorB!,
    };
    return MoveAdvisorAlgorithm.pickBestMove(
      grid,
      mode: mode,
      iceHeight: iceHeight,
      currentHand: currentHand,
      priorityColors: priority,
    );
  }

  ({SpecialType createdSpecial, Set<GridCoord> matchedCells}) previewMoveImpact(
    MovePair move,
  ) =>
      MoveAdvisorAlgorithm.previewSwapImpact(grid, move);

  void tickFever(double dt) {
    if (feverActiveRemaining > 0) {
      feverActiveRemaining = max(0.0, feverActiveRemaining - dt);
    }
    if (overdriveSecondsRemaining > 0) {
      overdriveSecondsRemaining = max(0.0, overdriveSecondsRemaining - dt);
    }
  }

  /// Advances real-time timers for Blitz, Excavation, and Ice-Column Defense.
  /// When [deferGameOver] is true, mid-air swaps/cascades finish before ending.
  bool tickRealTime(double dt, {bool deferGameOver = false}) {
    if (isGameOver) return false;
    var changed = false;

    final wasOverdrive = overdriveSecondsRemaining > 0;
    tickFever(dt);
    if (wasOverdrive && overdriveSecondsRemaining <= 0) {
      changed = true;
    }

    if (inputPenaltyLockRemaining > 0) {
      inputPenaltyLockRemaining = max(0.0, inputPenaltyLockRemaining - dt);
    }

    if (mode == GameMode.blitz) {
      timeSinceLastMatch += dt;
      if (timeSinceLastMatch > 1.65 && speedMultiplier > 1) {
        speedMultiplier = 1;
        changed = true;
      }
      remainingSeconds -= dt;
      if (remainingSeconds <= 0) {
        if (!inLastHurrah && reserveBonusSeconds > 0) {
          inLastHurrah = true;
          remainingSeconds = reserveBonusSeconds.toDouble();
          reserveBonusSeconds = 0;
          changed = true;
        } else if (deferGameOver) {
          remainingSeconds = 0.05;
        } else {
          remainingSeconds = 0;
          isGameOver = true;
          gameOverReason = GameOverReason.timeUp;
          changed = true;
        }
      }
    } else if (mode == GameMode.excavation) {
      remainingSeconds -= dt;
      if (remainingSeconds <= 0) {
        if (deferGameOver) {
          remainingSeconds = 0.05;
        } else {
          remainingSeconds = 0;
          isGameOver = true;
          gameOverReason = GameOverReason.timeUp;
          changed = true;
        }
      }
    } else if (mode == GameMode.iceDefense) {
      _iceTickAccumulator += dt;
      final icePlan = PacingDirectorAlgorithm.iceDefenseTick(
        score: score,
        accumulator: _iceTickAccumulator,
        iceHeight: iceHeight,
      );

      for (final col in icePlan.activeCols) {
        if (iceHeight[col] < 8) {
          iceProgress[col] += dt * icePlan.rate;
          if (iceProgress[col] >= 1.0) {
            iceProgress[col] = 0.0;
            final nextHeight = min(8, iceHeight[col] + 1);
            iceHeight[col] = nextHeight;
            final shellRow = 8 - nextHeight;
            if (shellRow >= 0 && shellRow < 8) {
              final cell = grid[shellRow][col];
              if (cell != null && cell.isGem && !cell.hasFrostShell) {
                grid[shellRow][col] = cell.copyWith(hasFrostShell: true);
              }
            }
            _pendingEvents.add(IceCrackEvent(
              col: col,
              newHeight: nextHeight,
              isWarning: nextHeight >= 8,
            ));
            changed = true;
          }
        }
      }

      if (iceHeight.any((h) => h >= 8)) {
        if (iceWarningCountdown < 0) {
          iceWarningCountdown = 6.0;
          final warnCol = iceHeight.indexWhere((h) => h >= 8);
          if (warnCol >= 0) {
            final alreadyEmitted = _pendingEvents.any(
              (e) => e is IceCrackEvent && e.col == warnCol && e.isWarning,
            );
            if (!alreadyEmitted) {
              _pendingEvents.add(IceCrackEvent(
                col: warnCol,
                newHeight: iceHeight[warnCol],
                isWarning: true,
              ));
            }
          }
          changed = true;
        } else {
          iceWarningCountdown -= dt;
          if (iceWarningCountdown <= 0) {
            if (deferGameOver) {
              iceWarningCountdown = 0.05;
            } else {
              iceWarningCountdown = 0;
              isGameOver = true;
              gameOverReason = GameOverReason.iceFrozen;
              changed = true;
            }
          }
        }
      } else {
        iceWarningCountdown = -1.0;
      }
    }

    return changed;
  }

  String _cascadeBannerText(int step) {
    if (mode == GameMode.iceDefense) {
      return 'CHILL COMBO ${step + 1}x!';
    }
    switch (step) {
      case 1:
        return 'GOOD!';
      case 2:
        return 'GREAT!';
      case 3:
        return 'EXCELLENT!';
      case 4:
        return 'SPECTACULAR!';
      default:
        return 'UNSTOPPABLE!';
    }
  }

  String _discoveryMessage(SpecialType special) {
    switch (special) {
      case SpecialType.powerBlaster:
        return 'Power-Blaster! Match or blast it to clear a 3×3 zone.';
      case SpecialType.prismSeeker:
        return 'Prism Seeker! Homes straight onto the top objective or blocker!';
      case SpecialType.crossNova:
        return 'Cross-Nova! Fires row & column beams across the board.';
      case SpecialType.prismaticOrb:
        return 'Prismatic Orb! Swap with any gem to zap that entire color.';
      case SpecialType.superNova:
        return 'Super-Nova! Clears 3 full rows and 3 full columns!';
      case SpecialType.none:
        return '';
    }
  }
}
