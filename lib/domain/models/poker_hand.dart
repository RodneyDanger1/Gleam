import 'package:flutter/foundation.dart';
import 'gem_type.dart';

enum PokerRank {
  highCard,
  onePair,
  twoPair,
  threeOfAKind,
  fullHouse,
  fourOfAKind,
  flush,
  fiveOfAKind,
}

extension PokerRankMeta on PokerRank {
  String get label {
    switch (this) {
      case PokerRank.highCard:
        return 'Scattered';
      case PokerRank.onePair:
        return 'Pair';
      case PokerRank.twoPair:
        return 'Two Pair';
      case PokerRank.threeOfAKind:
        return 'Three of a Kind';
      case PokerRank.fullHouse:
        return 'Full House';
      case PokerRank.fourOfAKind:
        return 'Four of a Kind';
      case PokerRank.flush:
        return 'Prism Spectrum';
      case PokerRank.fiveOfAKind:
        return 'Five of a Kind';
    }
  }

  int get bonusPoints {
    switch (this) {
      case PokerRank.highCard:
        return 150;
      case PokerRank.onePair:
        return 350;
      case PokerRank.twoPair:
        return 700;
      case PokerRank.threeOfAKind:
        return 1100;
      case PokerRank.fullHouse:
        return 2200;
      case PokerRank.fourOfAKind:
        return 3500;
      case PokerRank.flush:
        return 4200; // All 5 distinct colors
      case PokerRank.fiveOfAKind:
        return 7500;
    }
  }
}

@immutable
class HandEvaluation {
  const HandEvaluation({
    required this.rank,
    required this.points,
    required this.wasCursed,
    required this.curseDismissed,
    required this.skullAdded,
  });

  final PokerRank rank;
  final int points;
  final bool wasCursed;
  final bool curseDismissed;
  final bool skullAdded;
}

PokerRank evaluateCrystalHand(List<GemColor> cards) {
  if (cards.length < 5) return PokerRank.highCard;
  final counts = <GemColor, int>{};
  for (final c in cards.take(5)) {
    counts[c] = (counts[c] ?? 0) + 1;
  }
  final freqs = counts.values.toList()..sort((a, b) => b.compareTo(a));

  if (freqs[0] == 5) return PokerRank.fiveOfAKind;
  if (freqs[0] == 4) return PokerRank.fourOfAKind;
  if (freqs[0] == 3 && freqs.length > 1 && freqs[1] == 2) {
    return PokerRank.fullHouse;
  }
  if (counts.length == 5) return PokerRank.flush; // 5 distinct prism colors
  if (freqs[0] == 3) return PokerRank.threeOfAKind;
  if (freqs[0] == 2 && freqs.length > 1 && freqs[1] == 2) {
    return PokerRank.twoPair;
  }
  if (freqs[0] == 2) return PokerRank.onePair;
  return PokerRank.highCard;
}

/// Evaluates a 3-to-5 card hand so players can tactically bank early pairs/sets.
PokerRank evaluatePartialCrystalHand(List<GemColor> cards) {
  if (cards.length >= 5) return evaluateCrystalHand(cards);
  if (cards.length < 2) return PokerRank.highCard;
  final counts = <GemColor, int>{};
  for (final c in cards) {
    counts[c] = (counts[c] ?? 0) + 1;
  }
  final freqs = counts.values.toList()..sort((a, b) => b.compareTo(a));
  if (freqs[0] >= 4) return PokerRank.fourOfAKind;
  if (freqs[0] == 3) return PokerRank.threeOfAKind;
  if (freqs[0] == 2 && freqs.length > 1 && freqs[1] == 2) {
    return PokerRank.twoPair;
  }
  if (freqs[0] == 2) return PokerRank.onePair;
  return PokerRank.highCard;
}

