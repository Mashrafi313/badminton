/// Court geometry in metres. The net stands at x = 0 and y points up.
abstract final class Court {
  static const double halfLength = 5.5;
  static const double netHeight = 1.6;
  static const double playerMinX = 0.5;
  static const double playerMaxX = 6.3;
  static const double homeX = 3.0;
  static const double serveX = 2.4;

  /// Shots peak below this, so the shuttle never leaves the screen.
  static const double ceiling = 4.3;
}

enum Side {
  left,
  right;

  Side get opponent => this == left ? right : left;

  /// Which half of the x axis this side occupies.
  double get sign => this == left ? -1 : 1;

  /// Direction towards the opponent.
  double get facing => -sign;
}

enum ShotType { clear, drop, smash, trick }
