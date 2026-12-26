/// Court geometry in metres. The net stands at x = 0 and y points up.
abstract final class Court {
  static const double halfLength = 5.5;
  static const double netHeight = 1.6;
  static const double playerMinX = 0.5;
  static const double playerMaxX = 6.3;
  static const double homeX = 3.0;
  static const double serveX = 2.4;

  /// Shots peak below this. The camera pulls back to show the highest ones.
  static const double ceiling = 5.2;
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

/// The four buttons.
enum ShotType { clear, drop, smash, trick }

/// What a button turns into, depending on where the shuttle is met.
enum Stroke {
  clear('Clear'),
  lift('Lift'),
  drop('Drop'),
  netShot('Net shot'),
  block('Block'),
  drive('Drive'),
  smash('Smash'),
  trick('Trick');

  const Stroke(this.label);
  final String label;

  static const double smashHeight = Court.netHeight + 0.45;
  static const double _netZone = 2;
  static const double _fastShuttle = 11;

  /// [depth] is the distance to the net and [incoming] the shuttle's speed.
  static Stroke of(
    ShotType shot, {
    required double depth,
    required double height,
    double incoming = 0,
  }) => switch (shot) {
    ShotType.clear => height < 1.5 ? lift : clear,
    ShotType.drop when incoming > _fastShuttle && height < smashHeight => block,
    ShotType.drop => depth < _netZone ? netShot : drop,
    ShotType.smash => height >= smashHeight ? smash : drive,
    ShotType.trick => trick,
  };
}
