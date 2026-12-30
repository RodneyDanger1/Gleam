import 'package:material_ui/material_ui.dart';

enum GemColor {
  ruby,
  topaz,
  citrine,
  emerald,
  sapphire,
  amethyst,
  diamond,
}

enum SpecialType {
  none,
  powerBlaster,
  crossNova,
  prismaticOrb,
  superNova,
  prismSeeker,
}

enum CellKind {
  gem,
  dirt,
  stone,
  relic,
  chainLock,
  mirrorPrism,
  magmaCore,
  spreadingMoss,
  colorSeal,
}

extension GemColorMeta on GemColor {
  String get label {
    switch (this) {
      case GemColor.ruby:
        return 'Ruby';
      case GemColor.topaz:
        return 'Topaz';
      case GemColor.citrine:
        return 'Citrine';
      case GemColor.emerald:
        return 'Emerald';
      case GemColor.sapphire:
        return 'Sapphire';
      case GemColor.amethyst:
        return 'Amethyst';
      case GemColor.diamond:
        return 'Diamond';
    }
  }

  String get shortCode {
    switch (this) {
      case GemColor.ruby:
        return 'R';
      case GemColor.topaz:
        return 'T';
      case GemColor.citrine:
        return 'C';
      case GemColor.emerald:
        return 'E';
      case GemColor.sapphire:
        return 'S';
      case GemColor.amethyst:
        return 'A';
      case GemColor.diamond:
        return 'D';
    }
  }

  Color get primaryColor {
    switch (this) {
      case GemColor.ruby:
        return const Color(0xFFE61E3A);
      case GemColor.topaz:
        return const Color(0xFFF57C00);
      case GemColor.citrine:
        return const Color(0xFFFDD800);
      case GemColor.emerald:
        return const Color(0xFF00C853);
      case GemColor.sapphire:
        return const Color(0xFF1E6BFF);
      case GemColor.amethyst:
        return const Color(0xFFAA00FF);
      case GemColor.diamond:
        return const Color(0xFFDCE7F7);
    }
  }

  Color get darkShade {
    switch (this) {
      case GemColor.ruby:
        return const Color(0xFF7D0417);
      case GemColor.topaz:
        return const Color(0xFF8A3300);
      case GemColor.citrine:
        return const Color(0xFF9C6D00);
      case GemColor.emerald:
        return const Color(0xFF005C24);
      case GemColor.sapphire:
        return const Color(0xFF062985);
      case GemColor.amethyst:
        return const Color(0xFF4B0082);
      case GemColor.diamond:
        return const Color(0xFF7E92B0);
    }
  }

  Color get highlightColor {
    switch (this) {
      case GemColor.ruby:
        return const Color(0xFFFF8A9B);
      case GemColor.topaz:
        return const Color(0xFFFFCC80);
      case GemColor.citrine:
        return const Color(0xFFFFFF99);
      case GemColor.emerald:
        return const Color(0xFF80FFAF);
      case GemColor.sapphire:
        return const Color(0xFF82B8FF);
      case GemColor.amethyst:
        return const Color(0xFFEA80FC);
      case GemColor.diamond:
        return const Color(0xFFFFFFFF);
    }
  }
}

@immutable
class Tile {
  const Tile({
    required this.id,
    required this.kind,
    this.color = GemColor.ruby,
    this.special = SpecialType.none,
    this.bonusSeconds = 0,
    this.hp = 1,
    this.isGoldenSurge = false,
    this.hasFrostShell = false,
  });

  final int id;
  final CellKind kind;
  final GemColor color;
  final SpecialType special;
  final int bonusSeconds; // 5 or 10 for Blitz Time-Extension gems
  final int hp; // dirt(1), stone(2), relic(1), magmaCore(2), colorSeal(4..6)
  final bool isGoldenSurge; // 2x points + Shard drop stamp
  final bool hasFrostShell; // Translucent Ice-Defense / frost rime shell

  bool get isGem => kind == CellKind.gem;
  bool get isChainLocked => kind == CellKind.chainLock;
  bool get isMatchable => kind == CellKind.gem || kind == CellKind.chainLock;
  bool get isSwappable => kind == CellKind.gem;
  bool get isPinned => kind == CellKind.chainLock;
  bool get isMirrorPrism => kind == CellKind.mirrorPrism;
  bool get isMagmaCore => kind == CellKind.magmaCore;
  bool get isSpreadingMoss => kind == CellKind.spreadingMoss;
  bool get isColorSeal => kind == CellKind.colorSeal;
  bool get isObstacle => kind != CellKind.gem && kind != CellKind.chainLock;
  bool get isPrismatic => isGem && special == SpecialType.prismaticOrb;
  bool get isPrismSeeker => isGem && special == SpecialType.prismSeeker;
  bool get isSpecial => isGem && special != SpecialType.none;

  bool matchesColor(Tile other) {
    if (!isMatchable || !other.isMatchable) return false;
    if (isPrismatic || other.isPrismatic) return false;
    return color == other.color;
  }

  Tile copyWith({
    int? id,
    CellKind? kind,
    GemColor? color,
    SpecialType? special,
    int? bonusSeconds,
    int? hp,
    bool? isGoldenSurge,
    bool? hasFrostShell,
  }) {
    return Tile(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      color: color ?? this.color,
      special: special ?? this.special,
      bonusSeconds: bonusSeconds ?? this.bonusSeconds,
      hp: hp ?? this.hp,
      isGoldenSurge: isGoldenSurge ?? this.isGoldenSurge,
      hasFrostShell: hasFrostShell ?? this.hasFrostShell,
    );
  }
}
