import 'dart:math';

import '../models/gem_type.dart';
import '../models/grid_coord.dart';

enum CampaignObjectiveKind {
  scoreOnly,
  colorQuota,
  chainRescue,
  relicExcavation,
  mirrorMaze,
  magmaBoss,
}

class CampaignStageBlueprint {
  const CampaignStageBlueprint({
    required this.level,
    required this.title,
    required this.objectiveKind,
    required this.goalScore,
    required this.maxMoves,
    this.colorCount = 7,
    this.targetColorA,
    this.targetGoalA = 0,
    this.targetColorB,
    this.targetGoalB = 0,
    this.obstacleGoal = 0,
    this.isBoss = false,
    this.bossMaxHp = 0,
    this.bossName = '',
    this.placements = const {},
  });

  final int level;
  final String title;
  final CampaignObjectiveKind objectiveKind;
  final int goalScore;
  final int maxMoves;
  final int colorCount; // 4..7 dynamic palette rhythm!
  final GemColor? targetColorA;
  final int targetGoalA;
  final GemColor? targetColorB;
  final int targetGoalB;
  final int obstacleGoal;
  final bool isBoss;
  final int bossMaxHp;
  final String bossName;
  final Map<GridCoord, CellKind> placements;

  int get twoStarScore => (goalScore * 1.35).round();
  int get threeStarScore => (goalScore * 1.75).round();

  int starsForScore(int score) {
    if (score >= threeStarScore) return 3;
    if (score >= twoStarScore) return 2;
    return 1;
  }

  static int chapterForLevel(int level) => ((max(1, level) - 1) ~/ 10).clamp(0, 3);

  static const List<String> chapterTitles = [
    'Astral Vestibule',
    'Solar Sands',
    'Jade Sanctum',
    'Abyssal Spire',
  ];

  static const List<String> _bossNames = [
    'Astral Warden',
    'Solar Colossus',
    'Jade Serpent Idol',
    'Abyssal Archon',
  ];

  static String chapterTitleForLevel(int level) =>
      chapterTitles[chapterForLevel(level)];

  /// Coordinates reserved for Sunfire Streak bonus special spawns `(2,2),(5,5),(3,4)`.
  static final Set<GridCoord> _streakReserved = {
    const GridCoord(2, 2),
    const GridCoord(5, 5),
    const GridCoord(3, 4),
  };

  static CampaignStageBlueprint forLevel(int level) {
    final safeLevel = max<int>(1, level);
    final goalScore = 1600 + (safeLevel - 1) * 450;
    final int maxMoves = max<int>(14, 24 - min<int>(8, (safeLevel - 1) ~/ 3));

    // Stages 1-2: 4-color hyper-cascade celebration & First Spark onboarding!
    if (safeLevel <= 2) {
      return CampaignStageBlueprint(
        level: safeLevel,
        title: safeLevel == 1 ? 'Prismatic Awakening' : 'Sunfire Spark',
        objectiveKind: CampaignObjectiveKind.scoreOnly,
        goalScore: goalScore,
        maxMoves: maxMoves,
        colorCount: 4,
      );
    }

    // Every 5th stage: Ruin Guardian Boss Encounter!
    if (safeLevel % 5 == 0) {
      final bossColors = safeLevel <= 10 ? 5 : 6;
      final chapter = chapterForLevel(safeLevel);
      final gName = _bossNames[chapter];
      final map = <GridCoord, CellKind>{
        const GridCoord(1, 3): CellKind.magmaCore,
        const GridCoord(1, 4): CellKind.magmaCore,
        const GridCoord(6, 2): CellKind.chainLock,
        const GridCoord(6, 5): CellKind.chainLock,
      };
      if (safeLevel >= 10) {
        map[const GridCoord(4, 1)] = CellKind.spreadingMoss;
        map[const GridCoord(4, 6)] = CellKind.colorSeal;
      }
      _stripReserved(map);
      return CampaignStageBlueprint(
        level: safeLevel,
        title: '$gName • Stage $safeLevel',
        objectiveKind: CampaignObjectiveKind.magmaBoss,
        goalScore: goalScore,
        maxMoves: maxMoves + 3,
        colorCount: bossColors,
        targetColorA: GemColor.values[safeLevel % bossColors],
        targetGoalA: min<int>(26, 12 + safeLevel ~/ 2),
        obstacleGoal: safeLevel >= 10 ? 4 : 2,
        isBoss: true,
        bossMaxHp: 110 + safeLevel * 18,
        bossName: gName,
        placements: map,
      );
    }

    // Dynamic 5- and 6-color pacing rhythm across stage archetypes
    final stageColorCount = safeLevel <= 6
        ? 5
        : (safeLevel % 3 == 0 ? 5 : (safeLevel % 4 == 0 ? 7 : 6));

    final cycle = (safeLevel - 3) % 4;
    switch (cycle) {
      case 0:
        final colorA = GemColor.values[(safeLevel * 2) % stageColorCount];
        final colorB =
            GemColor.values[(safeLevel * 2 + 2) % stageColorCount];
        final seals = <GridCoord, CellKind>{
          if (safeLevel >= 7) const GridCoord(3, 1): CellKind.colorSeal,
          if (safeLevel >= 11) const GridCoord(3, 6): CellKind.colorSeal,
        };
        _stripReserved(seals);
        return CampaignStageBlueprint(
          level: safeLevel,
          title: '${colorA.label} & ${colorB.label} Surge',
          objectiveKind: CampaignObjectiveKind.colorQuota,
          goalScore: goalScore,
          maxMoves: maxMoves,
          colorCount: stageColorCount,
          targetColorA: colorA,
          targetGoalA: min<int>(28, 12 + safeLevel ~/ 2),
          targetColorB: colorB,
          targetGoalB: min<int>(24, 10 + safeLevel ~/ 2),
          placements: seals,
        );
      case 1:
        final chains = <GridCoord, CellKind>{
          const GridCoord(1, 1): CellKind.chainLock,
          const GridCoord(1, 6): CellKind.chainLock,
          const GridCoord(6, 1): CellKind.chainLock,
          const GridCoord(6, 6): CellKind.chainLock,
          if (safeLevel >= 6) const GridCoord(4, 1): CellKind.spreadingMoss,
          if (safeLevel >= 6) const GridCoord(4, 6): CellKind.spreadingMoss,
        };
        _stripReserved(chains);
        return CampaignStageBlueprint(
          level: safeLevel,
          title: safeLevel >= 6 ? 'Overgrown Vault Release' : 'Bound Vault Release',
          objectiveKind: CampaignObjectiveKind.chainRescue,
          goalScore: goalScore,
          maxMoves: maxMoves,
          colorCount: stageColorCount,
          obstacleGoal: chains.length,
          placements: chains,
        );
      case 2:
        // Relics start suspended above earth strata so clearing dirt lets them drop down the extraction chute!
        final relics = <GridCoord, CellKind>{
          const GridCoord(5, 1): CellKind.relic,
          const GridCoord(5, 4): CellKind.relic,
          const GridCoord(5, 6): CellKind.relic,
          const GridCoord(6, 1): CellKind.dirt,
          const GridCoord(6, 3): CellKind.dirt,
          const GridCoord(6, 4): CellKind.dirt,
          const GridCoord(6, 6): CellKind.dirt,
          const GridCoord(7, 0): CellKind.dirt,
          const GridCoord(7, 1): CellKind.dirt,
          const GridCoord(7, 2): CellKind.stone,
          const GridCoord(7, 3): CellKind.dirt,
          const GridCoord(7, 4): CellKind.dirt,
          const GridCoord(7, 5): CellKind.stone,
          const GridCoord(7, 6): CellKind.dirt,
        };
        _stripReserved(relics);
        return CampaignStageBlueprint(
          level: safeLevel,
          title: 'Sunken Relic Chutes',
          objectiveKind: CampaignObjectiveKind.relicExcavation,
          goalScore: goalScore,
          maxMoves: maxMoves + 1,
          colorCount: stageColorCount,
          obstacleGoal: 3,
          placements: relics,
        );
      default:
        final mirrors = <GridCoord, CellKind>{
          const GridCoord(2, 5): CellKind.mirrorPrism,
          const GridCoord(5, 2): CellKind.mirrorPrism,
          const GridCoord(1, 2): CellKind.chainLock,
          const GridCoord(6, 5): CellKind.colorSeal,
        };
        _stripReserved(mirrors);
        return CampaignStageBlueprint(
          level: safeLevel,
          title: 'Refraction Mirror Maze',
          objectiveKind: CampaignObjectiveKind.mirrorMaze,
          goalScore: goalScore,
          maxMoves: maxMoves,
          colorCount: 5, // 5-color board fuels dramatic Cross-Nova mirror chains!
          obstacleGoal: 3,
          placements: mirrors,
        );
    }
  }

  static void _stripReserved(Map<GridCoord, CellKind> map) {
    for (final c in _streakReserved) {
      map.remove(c);
    }
  }
}
