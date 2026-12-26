import 'court.dart';

/// Rally scoring: first to [target], two clear, or first to [cap].
class Score {
  Score({required this.target}) : cap = target + (target >= 21 ? 9 : 4);

  final int target;
  final int cap;
  int left = 0;
  int right = 0;

  int of(Side side) => side == Side.left ? left : right;

  void award(Side side) {
    if (side == Side.left) {
      left++;
    } else {
      right++;
    }
  }

  Side get leader => left >= right ? Side.left : Side.right;

  bool get isOver {
    final top = of(leader);
    final lead = (left - right).abs();
    return top >= cap || (top >= target && lead >= 2);
  }

  /// True when [side] would win by taking the next point.
  bool isMatchPoint(Side side) {
    final next = of(side) + 1;
    return next >= cap || (next >= target && next - of(side.opponent) >= 2);
  }
}
