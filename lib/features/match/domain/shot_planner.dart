import 'dart:math' as math;

import 'court.dart';
import 'shuttle.dart';

/// Turns "play a drop from here" into a launch velocity.
class ShotPlanner {
  ShotPlanner(this._random);

  final math.Random _random;

  /// How fast the racket head moves.
  static const double _smashSwing = 19;
  static const double _superSmashSwing = 27;

  /// The share of speed that well hit strings give back.
  static const double _stringBounce = 0.4;

  /// A heavy racket hardly slows down when it meets a five gram shuttle, so
  /// the shuttle leaves with the racket's speed plus what the strings return.
  static double speedOffStrings(
    double swing, {
    double incoming = 0,
    double quality = 1,
  }) {
    // Away from the sweet spot the strings give back less.
    final bounce = _stringBounce * (0.55 + 0.45 * quality);
    return swing + bounce * (swing + incoming);
  }

  static const List<double> _anyAngle = [
    4,
    12,
    20,
    28,
    36,
    44,
    52,
    60,
    68,
    74,
    79,
  ];

  /// [aim] runs from -1 (shorter) to 1 (deeper), [quality] from 0 to 1.
  Shuttle plan({
    required ShotType shot,
    required Side side,
    required double x,
    required double y,
    required double quality,
    double aim = 0,
    double power = 1,
    double control = 1,
    double incoming = 0,
    bool superSmash = false,
  }) {
    final from = Shuttle(x: x, y: y);
    final wobble = (1 - quality) / control;
    double depth(double base, double range, double noise) =>
        base + aim * range + (_random.nextDouble() * 2 - 1) * wobble * noise;

    final stroke = Stroke.of(
      shot,
      depth: x.abs(),
      height: y,
      incoming: incoming,
    );
    final launch = switch (stroke) {
      Stroke.clear ||
      Stroke.lift => _highest(from, side, depth(4.5, 0.55, 2.6)),
      Stroke.trick => _trick(from, side, depth, isDeep: aim >= 0),
      Stroke.drop => _lob(from, side, depth(1.6, 0.6, 0.7), _anyAngle, 0.18),
      // Tumbles just over the tape. The hardest shot to time.
      Stroke.netShot => _lob(from, side, depth(0.8, 0.3, 0.7), _anyAngle, 0.1),
      Stroke.block => _lob(from, side, depth(1.1, 0.4, 0.8), _anyAngle, 0.14),
      Stroke.smash => _smash(
        from,
        side,
        speedOffStrings(
          (superSmash ? _superSmashSwing : _smashSwing) * power,
          incoming: incoming,
          quality: quality,
        ),
        depth(3.9, 0.9, 2.4),
      ),
      Stroke.drive => _drive(from, side, depth(4.3, 0.6, 1.3)),
    };

    // A mistimed stroke loses pace, which is how shots end up in the net.
    final fade = 1 - _random.nextDouble() * wobble * 0.16;
    launch.vx *= fade;
    launch.vy *= fade;
    return launch;
  }

  Shuttle serve(ShotType shot, Side side, double x, double y, double aim) {
    final from = Shuttle(x: x, y: y);
    return switch (shot) {
      ShotType.clear => _highest(from, side, 4.6 + aim * 0.4),
      ShotType.trick => _drive(from, side, 4.7),
      ShotType.drop => _lob(from, side, 2.3 + aim * 0.4, const [
        34,
        42,
        50,
        58,
        66,
      ], 0.15),
      ShotType.smash => _drive(from, side, 4.2 + aim * 0.5),
    };
  }

  Shuttle _drive(Shuttle from, Side side, double depth) =>
      _lob(from, side, depth, const [6, 12, 18, 25, 33, 42, 52, 62, 72], 0.2);

  /// Goes where the opponent isn't. Bad timing costs more than usual.
  Shuttle _trick(
    Shuttle from,
    Side side,
    double Function(double base, double range, double noise) depth, {
    required bool isDeep,
  }) => isDeep
      ? _drive(from, side, depth(4.7, 0, 3.4))
      : _lob(from, side, depth(1.2, 0, 1.5), _anyAngle, 0.1);

  /// The highest arc below the ceiling, to give the hitter time.
  Shuttle _highest(Shuttle from, Side side, double depth) {
    for (double angle = 72; angle >= 12; angle -= 4) {
      final launch = _solveSpeed(from, side, depth, angle);
      final flight = Flight.of(launch);
      if (flight.apex <= Court.ceiling && flight.clearsNet(0.2)) return launch;
    }
    return _drive(from, side, depth);
  }

  /// Uses the flattest listed angle that still clears the net.
  Shuttle _lob(
    Shuttle from,
    Side side,
    double depth,
    List<double> angles,
    double margin,
  ) {
    late Shuttle launch;
    for (final angle in angles) {
      launch = _solveSpeed(from, side, depth, angle);
      if (Flight.of(launch).clearsNet(margin)) break;
    }
    return _belowCeiling(launch);
  }

  /// Softens a shot that would fly too high, so it lands shorter.
  Shuttle _belowCeiling(Shuttle launch) {
    while (Flight.of(launch).apex > Court.ceiling && launch.vy > 0.5) {
      launch.vx *= 0.96;
      launch.vy *= 0.96;
    }
    return launch;
  }

  Shuttle _smash(Shuttle from, Side side, double speed, double depth) {
    Shuttle? best;
    var bestError = double.infinity;
    for (double angle = -48; angle <= 12; angle += 2) {
      final candidate = _launch(from, side, speed, angle);
      final flight = Flight.of(candidate);
      if (!flight.clearsNet(0.12)) continue;
      final error = (flight.landingX * side.facing - depth).abs();
      if (error < bestError) {
        best = candidate;
        bestError = error;
      }
    }
    return best ?? _drive(from, side, depth);
  }

  Shuttle _solveSpeed(Shuttle from, Side side, double depth, double angle) {
    double low = 1;
    double high = 110;
    for (var i = 0; i < 16; i++) {
      final mid = (low + high) / 2;
      final reached =
          Flight.of(_launch(from, side, mid, angle)).landingX * side.facing;
      if (reached < depth) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return _launch(from, side, (low + high) / 2, angle);
  }

  Shuttle _launch(Shuttle from, Side side, double speed, double degrees) {
    final radians = degrees * math.pi / 180;
    return Shuttle(
      x: from.x,
      y: from.y,
      vx: math.cos(radians) * speed * side.facing,
      vy: math.sin(radians) * speed,
    );
  }
}
