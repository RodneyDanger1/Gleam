import 'package:material_ui/material_ui.dart';
import 'gem_type.dart';
import 'gravity_drop.dart';
import 'grid_coord.dart';
import 'poker_hand.dart';

// M1: abstract (not sealed) so new event subclasses don't break untouched
// GameViewModel switch; M3 will add cases for the new events.
abstract class GameEvent {
  const GameEvent();
}

class ScorePopupEvent extends GameEvent {
  const ScorePopupEvent({
    required this.coord,
    required this.points,
    required this.color,
    this.isBig = false,
  });

  final GridCoord coord;
  final int points;
  final Color color;
  final bool isBig;
}

class TileShatterEvent extends GameEvent {
  const TileShatterEvent({
    required this.coord,
    required this.color,
    required this.isSpecial,
  });

  final GridCoord coord;
  final Color color;
  final bool isSpecial;
}

class ShockwaveEvent extends GameEvent {
  const ShockwaveEvent({
    required this.center,
    required this.radiusCells,
    required this.color,
    this.shakeIntensity = 3.0,
  });

  final GridCoord center;
  final double radiusCells;
  final Color color;
  final double shakeIntensity;
}

class CrossBeamEvent extends GameEvent {
  const CrossBeamEvent({
    required this.center,
    required this.rowSpan,
    required this.colSpan,
    required this.color,
  });

  final GridCoord center;
  final int rowSpan; // 1 for CrossNova, 3 for SuperNova
  final int colSpan;
  final Color color;
}

class LightningArcEvent extends GameEvent {
  const LightningArcEvent({
    required this.origin,
    required this.targets,
    required this.color,
  });

  final GridCoord origin;
  final List<GridCoord> targets;
  final Color color;
}

class CascadeBannerEvent extends GameEvent {
  const CascadeBannerEvent({
    required this.text,
    required this.cascadeStep,
    this.accentColor = const Color(0xFFFFCA28),
  });

  final String text;
  final int cascadeStep;
  final Color accentColor;
}

class HandEvaluatedEvent extends GameEvent {
  const HandEvaluatedEvent({
    required this.evaluation,
    required this.skullAdded,
    required this.curseDismissed,
  });

  final HandEvaluation evaluation;
  final bool skullAdded;
  final bool curseDismissed;

  bool get wasCursed => evaluation.wasCursed;
}

class DepthScrollEvent extends GameEvent {
  const DepthScrollEvent({
    required this.rowsScrolled,
    required this.depthMeters,
    required this.bonusSeconds,
    this.scrollDrops = const [],
  });

  final int rowsScrolled;
  final int depthMeters;
  final int bonusSeconds;
  final List<GravityDrop> scrollDrops;
}

class IceCrackEvent extends GameEvent {
  const IceCrackEvent({
    required this.col,
    required this.newHeight,
    this.cleared = false,
    this.isWarning = false,
  });

  final int col;
  final int newHeight;
  final bool cleared;
  final bool isWarning;
}

class DiscoveryTooltipEvent extends GameEvent {
  const DiscoveryTooltipEvent({
    required this.specialType,
    required this.coord,
    required this.message,
  });

  final SpecialType specialType;
  final GridCoord coord;
  final String message;
}

class FeverSurgeEvent extends GameEvent {
  const FeverSurgeEvent({required this.bonusShards});

  final int bonusShards;
}

class SeekerFlightEvent extends GameEvent {
  const SeekerFlightEvent({
    required this.origin,
    required this.target,
    required this.color,
  });

  final GridCoord origin;
  final GridCoord target;
  final Color color;
}

class ResonanceOverdriveEvent extends GameEvent {
  const ResonanceOverdriveEvent({
    required this.activated,
    this.strikeOrigin,
    this.strikeTarget,
  });

  final bool activated;
  final GridCoord? strikeOrigin;
  final GridCoord? strikeTarget;
}

class BossHazardEvent extends GameEvent {
  const BossHazardEvent({
    required this.bossName,
    required this.targets,
  });

  final String bossName;
  final List<GridCoord> targets;
}

class TurnTelemetryEvent extends GameEvent {
  const TurnTelemetryEvent({
    required this.gemsCleared,
    required this.specialsTriggered,
    required this.specialsForged,
    required this.quadsFormed,
    required this.cascadeStep,
    this.goldenShards = 0,
    this.colorCounts = const {},
  });

  final int gemsCleared;
  final int specialsTriggered;
  final int specialsForged;
  final int quadsFormed;
  final int cascadeStep;
  final int goldenShards;
  final Map<GemColor, int> colorCounts;
}

class SoundEffectEvent extends GameEvent {
  const SoundEffectEvent(this.type, {this.cascadeStep = 0, this.col});

  final SoundEffectType type;
  final int cascadeStep;
  final int? col;
}

enum SoundEffectType {
  selectTick,
  swapWhoosh,
  invalidThud,
  matchChime,
  landClink,
  powerBlaster,
  crossNova,
  prismaticZap,
  superNova,
  stageClear,
  iceCrack,
  digEarth,
  gameOver,
  diceRattle,
  pawnHop,
  hammerBuild,
  coinBurst,
  packTear,
  chainUnlock,
  mirrorDeflect,
  magmaHatch,
  seekerLaunch,
  overdriveSurge,
  bossRoar,
}
