import 'court.dart';

enum PointReason { winner, out, net }

/// Things that happened in the simulation that sound and effects react to.
sealed class MatchEvent {
  const MatchEvent();
}

class SwingEvent extends MatchEvent {
  const SwingEvent(this.side);
  final Side side;
}

class JumpEvent extends MatchEvent {
  const JumpEvent(this.side);
  final Side side;
}

class HitEvent extends MatchEvent {
  const HitEvent({
    required this.side,
    required this.shot,
    required this.x,
    required this.y,
    required this.quality,
    required this.speed,
    required this.isServe,
    required this.isSmash,
    required this.isSuper,
    this.stroke,
  });

  final Side side;
  final ShotType shot;
  final double x;
  final double y;
  final double quality;
  final double speed;
  final bool isServe;
  final bool isSmash;
  final bool isSuper;

  /// Null when the other phone has a version that doesn't tell.
  final Stroke? stroke;

  bool get isPerfect => !isServe && quality >= 0.85;
}

class NetEvent extends MatchEvent {
  const NetEvent(this.y);
  final double y;
}

class PointEvent extends MatchEvent {
  const PointEvent({
    required this.winner,
    required this.reason,
    required this.x,
    required this.rally,
  });

  final Side winner;
  final PointReason reason;
  final double x;
  final int rally;
}

class MatchOverEvent extends MatchEvent {
  const MatchOverEvent();
}
