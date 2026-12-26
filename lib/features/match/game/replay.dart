import 'dart:math' as math;
import 'dart:ui';

import 'athlete_pose.dart';

/// Everything needed to draw one player at one instant.
class PlayerFrame {
  const PlayerFrame({
    required this.x,
    required this.height,
    required this.turn,
    required this.isCharged,
    required this.pose,
    this.spin = 0,
  });

  final double x;
  final double height;

  /// 1 faces the opponent and -1 faces away, for trick turns.
  final double turn;

  /// Radians turned on the spot, for the 3D picture.
  final double spin;
  final bool isCharged;
  final AthletePose pose;

  PlayerFrame copy() => PlayerFrame(
    x: x,
    height: height,
    turn: turn,
    isCharged: isCharged,
    pose: pose.copy(),
    spin: spin,
  );

  static PlayerFrame lerp(PlayerFrame a, PlayerFrame b, double t) =>
      PlayerFrame(
        x: lerpDouble(a.x, b.x, t)!,
        height: lerpDouble(a.height, b.height, t)!,
        turn: lerpDouble(a.turn, b.turn, t)!,
        isCharged: a.isCharged,
        pose: AthletePose.lerp(a.pose, b.pose, t),
        spin: _lerpAngle(a.spin, b.spin, t),
      );
}

/// Goes the short way round, because angles jump after a full turn.
double _lerpAngle(double a, double b, double t) {
  const full = math.pi * 2;
  final gap = (b - a + math.pi) % full - math.pi;
  return a + gap * t;
}

/// Everything needed to draw the shuttle at one instant.
class ShuttleFrame {
  const ShuttleFrame({
    required this.position,
    required this.speed,
    required this.angle,
    required this.roll,
    required this.heat,
    required this.isTrick,
    required this.trail,
  });

  final Offset position;
  final double speed;
  final double angle;
  final double roll;
  final int heat;
  final bool isTrick;
  final List<Offset> trail;

  ShuttleFrame copy() => ShuttleFrame(
    position: position,
    speed: speed,
    angle: angle,
    roll: roll,
    heat: heat,
    isTrick: isTrick,
    trail: List.of(trail),
  );

  static ShuttleFrame lerp(ShuttleFrame a, ShuttleFrame b, double t) =>
      ShuttleFrame(
        position: Offset.lerp(a.position, b.position, t)!,
        speed: lerpDouble(a.speed, b.speed, t)!,
        angle: _lerpAngle(a.angle, b.angle, t),
        roll: lerpDouble(a.roll, b.roll, t)!,
        heat: a.heat,
        isTrick: a.isTrick,
        trail: a.trail,
      );
}

class ReplayFrame {
  const ReplayFrame(this.time, this.left, this.right, this.shuttle);

  final double time;
  final PlayerFrame left;
  final PlayerFrame right;
  final ShuttleFrame shuttle;

  /// The picture at [time], somewhere between [a] and [b].
  static ReplayFrame between(ReplayFrame a, ReplayFrame b, double time) {
    final gap = b.time - a.time;
    final t = gap <= 0 ? 1.0 : ((time - a.time) / gap).clamp(0.0, 1.0);
    return ReplayFrame(
      time,
      PlayerFrame.lerp(a.left, b.left, t),
      PlayerFrame.lerp(a.right, b.right, t),
      ShuttleFrame.lerp(a.shuttle, b.shuttle, t),
    );
  }
}

/// Remembers the last seconds of play and shows them again in slow motion.
class Replay {
  static const double _memory = 2.6;
  static const double _longest = 1.7;
  static const double _beforeHit = 0.4;
  static const double _afterPoint = 0.25;
  static const double _rate = 0.45;

  final List<ReplayFrame> _frames = [];
  double _clock = 0;
  double _lastHit = 0;
  double _pointAt = 0;
  double _position = 0;
  double _end = 0;
  double _shownFor = 0;
  bool isPlaying = false;

  /// Taps still coming from the rally should not skip it by accident.
  bool get canSkip => _shownFor > 0.6;

  void record(
    PlayerFrame left,
    PlayerFrame right,
    ShuttleFrame shuttle,
    double dt,
  ) {
    _clock += dt;
    _frames.add(ReplayFrame(_clock, left.copy(), right.copy(), shuttle.copy()));
    _frames.removeWhere((f) => f.time < _clock - _memory);
  }

  void markHit() => _lastHit = _clock;
  void markPoint() => _pointAt = _clock;

  void start() {
    if (_frames.isEmpty) return;
    _end = math.min(_pointAt + _afterPoint, _clock);
    _position = math.max(
      _frames.first.time,
      math.max(_lastHit - _beforeHit, _end - _longest),
    );
    _shownFor = 0;
    isPlaying = true;
  }

  /// The next picture, or null when the replay is over.
  ReplayFrame? advance(double dt) {
    _shownFor += dt;
    _position += dt * _rate;
    if (_position >= _end) {
      stop();
      return null;
    }
    // Slow motion needs more pictures than were recorded, so blend them.
    final next = _frames.indexWhere((f) => f.time >= _position);
    if (next < 0) return _frames.last;
    if (next == 0) return _frames.first;
    return ReplayFrame.between(_frames[next - 1], _frames[next], _position);
  }

  void stop() {
    isPlaying = false;
    _frames.clear();
  }
}
