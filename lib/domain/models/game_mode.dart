enum GameMode {
  classic,
  blitz,
  zen,
  excavation,
  iceDefense,
  cardMatch,
}

extension GameModeInfo on GameMode {
  String get title {
    switch (this) {
      case GameMode.classic:
        return 'Classic Progressive';
      case GameMode.blitz:
        return 'Blitz Speed';
      case GameMode.zen:
        return 'Endless Zen';
      case GameMode.excavation:
        return 'Crystal Excavation';
      case GameMode.iceDefense:
        return 'Ice-Column Defense';
      case GameMode.cardMatch:
        return 'Royal Hand';
    }
  }

  String get shortTitle {
    switch (this) {
      case GameMode.classic:
        return 'CLASSIC';
      case GameMode.blitz:
        return 'BLITZ';
      case GameMode.zen:
        return 'ZEN';
      case GameMode.excavation:
        return 'MINING';
      case GameMode.iceDefense:
        return 'FROST';
      case GameMode.cardMatch:
        return 'CARDS';
    }
  }

  String get subtitle {
    switch (this) {
      case GameMode.classic:
        return 'Untimed strategic progression. Fill the stage tube before moves run out.';
      case GameMode.blitz:
        return '60s adrenaline sprint with speed flames, +5/+10s gems & concurrent swaps.';
      case GameMode.zen:
        return 'Stress-free endless play with auto-refresh and optional breathing ambiance.';
      case GameMode.excavation:
        return 'Dig through earth, rock & buried gold relics to clear the glowing Depth Line.';
      case GameMode.iceDefense:
        return 'Shatter rising frost columns before ice encases the board to the top row!';
      case GameMode.cardMatch:
        return 'Build 5-card poker hands from crystal matches while dodging cursed ranks.';
    }
  }

  bool get isTimed {
    return this == GameMode.blitz || this == GameMode.excavation;
  }

  bool get allowsConcurrentInput => this == GameMode.blitz;
}
