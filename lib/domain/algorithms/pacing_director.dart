import 'dart:math';

import '../models/poker_hand.dart';

/// Directs adaptive pacing across Blitz, Ice-Column Defense, and Card-Match modes
/// based on player progress, remaining time, and current board entropy.
class PacingDirectorAlgorithm {
  /// Computes fair Ice-Column pressure rate and selects active charging columns.
  static ({double rate, List<int> activeCols}) iceDefenseTick({
    required int score,
    required double accumulator,
    required List<int> iceHeight,
  }) {
    final pressure = 1.0 + (score / 14000.0).clamp(0.0, 1.85);
    final rate = 0.082 * pressure;

    final slot = (accumulator / 4.5).floor();
    // Pick two non-adjacent columns that aren't already maxed out
    final candidates = <int>[];
    for (var offset = 0; offset < 8; offset++) {
      final col = (slot * 3 + offset) % 8;
      if (iceHeight[col] < 8) {
        candidates.add(col);
      }
    }
    if (candidates.isEmpty) {
      return (rate: rate, activeCols: const []);
    }
    final colA = candidates.first;
    final colB = candidates.firstWhere(
      (c) => (c - colA).abs() >= 2,
      orElse: () => candidates.last,
    );
    return (
      rate: rate,
      activeCols: colA == colB ? [colA] : [colA, colB],
    );
  }

  /// Selects a fair Blitz Time-Extension gem (+5s or +10s) when clock is tight.
  static int blitzTimeExtensionRoll({
    required double remainingSeconds,
    required int existingTimeGemsOnBoard,
    required Random random,
  }) {
    if (existingTimeGemsOnBoard >= 2) return 0;
    // Slightly higher chance when clock is under 25s to reward clutch play
    final urgencyBoost = remainingSeconds < 25.0 ? 1.45 : 1.0;
    final roll = random.nextDouble();
    if (roll < 0.025 * urgencyBoost) return 10;
    if (roll < 0.075 * urgencyBoost) return 5;
    return 0;
  }

  /// Picks a fair Card-Match cursed rank based on current skulls and board variety.
  static PokerRank pickFairCursedRank({
    required int skulls,
    required Random random,
  }) {
    const lowSkulls = [
      PokerRank.onePair,
      PokerRank.twoPair,
      PokerRank.threeOfAKind,
      PokerRank.flush,
    ];
    // At 2 skulls, avoid cursing One Pair (most common accidental hand) to keep tension fair
    const highSkulls = [
      PokerRank.twoPair,
      PokerRank.threeOfAKind,
      PokerRank.fullHouse,
    ];
    final pool = skulls >= 2 ? highSkulls : lowSkulls;
    return pool[random.nextInt(pool.length)];
  }
}
