import 'package:flutter/foundation.dart';

@immutable
class GridCoord {
  const GridCoord(this.row, this.col);

  final int row;
  final int col;

  bool get isValid => row >= 0 && row < 8 && col >= 0 && col < 8;

  bool isAdjacentTo(GridCoord other) {
    final dr = (row - other.row).abs();
    final dc = (col - other.col).abs();
    return (dr == 1 && dc == 0) || (dr == 0 && dc == 1);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridCoord && row == other.row && col == other.col;

  @override
  int get hashCode => row * 31 + col;

  @override
  String toString() => '($row,$col)';
}

@immutable
class MovePair {
  const MovePair(this.a, this.b);

  final GridCoord a;
  final GridCoord b;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovePair &&
          ((a == other.a && b == other.b) || (a == other.b && b == other.a));

  @override
  int get hashCode => a.hashCode ^ b.hashCode;

  @override
  String toString() => 'Move($a <-> $b)';
}
