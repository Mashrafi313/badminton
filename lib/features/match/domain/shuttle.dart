import 'dart:math' as math;

import 'court.dart';

/// A shuttlecock slowed by quadratic air drag.
class Shuttle {
  Shuttle({this.x = 0, this.y = 1, this.vx = 0, this.vy = 0});

  static const double gravity = 8.2;
  static const double drag = 0.15;
  static const double groundY = 0.06;

  double x;
  double y;
  double vx;
  double vy;

  double get speed => math.sqrt(vx * vx + vy * vy);

  void step(double dt) {
    final resistance = drag * speed;
    vx -= vx * resistance * dt;
    vy -= (gravity + vy * resistance) * dt;
    x += vx * dt;
    y += vy * dt;
  }

  Shuttle copy() => Shuttle(x: x, y: y, vx: vx, vy: vy);
}

/// Outcome of flying a shuttle to the ground with nobody touching it.
class Flight {
  const Flight({
    required this.landingX,
    required this.time,
    required this.apex,
    this.heightAtNet,
  });

  factory Flight.of(Shuttle start) {
    final s = start.copy();
    double time = 0;
    double? heightAtNet;
    var apex = s.y;
    while (s.y > Shuttle.groundY && time < 8) {
      final previousX = s.x;
      final previousY = s.y;
      s.step(_dt);
      time += _dt;
      apex = math.max(apex, s.y);
      if (previousX * s.x <= 0 && previousX != s.x) {
        final t = previousX / (previousX - s.x);
        heightAtNet = previousY + (s.y - previousY) * t;
      }
    }
    return Flight(
      landingX: s.x,
      time: time,
      apex: apex,
      heightAtNet: heightAtNet,
    );
  }

  static const double _dt = 1 / 90;

  final double landingX;
  final double time;

  /// Highest point of the flight.
  final double apex;

  /// Height when crossing the net, or null if it never crossed.
  final double? heightAtNet;

  bool clearsNet(double margin) =>
      (heightAtNet ?? 0) > Court.netHeight + margin;
}
