import 'dart:math' as math;

import 'court.dart';

/// A shuttlecock pulled down by gravity and slowed by air drag, which grows
/// with the square of its speed.
class Shuttle {
  Shuttle({this.x = 0, this.y = 1, this.vx = 0, this.vy = 0});

  static const double gravity = 9.81;

  /// The fastest a feather shuttle can fall. Here drag balances gravity.
  static const double terminalSpeed = 6.8;
  static const double drag = gravity / (terminalSpeed * terminalSpeed);

  static const double groundY = 0.06;
  static const double corkRadius = 0.03;
  static const double _bounciness = 0.35;
  static const double _floorGrip = 0.6;
  static const double _smallestBounce = 0.5;

  double x;
  double y;
  double vx;
  double vy;

  double get speed => math.sqrt(vx * vx + vy * vy);
  bool get isOnFloor => y <= groundY;

  /// Uses the velocity halfway through the step, so that the flight is the
  /// same at any frame rate.
  void step(double dt) {
    final half = dt / 2;
    final slowing = drag * speed;
    final midX = vx - vx * slowing * half;
    final midY = vy - (gravity + vy * slowing) * half;
    final midSlowing = drag * math.sqrt(midX * midX + midY * midY);
    x += midX * dt;
    y += midY * dt;
    vx -= midX * midSlowing * dt;
    vy -= (gravity + midY * midSlowing) * dt;
  }

  /// Flies, bounces and slides to a stop once the point is over.
  void settle(double dt) {
    if (!isOnFloor || vy > 0) step(dt);
    if (!isOnFloor) return;
    y = groundY;
    if (vy < -_smallestBounce) {
      // The floor pushes up, and its grip takes off speed to match.
      final push = -vy * (1 + _bounciness);
      vy *= -_bounciness;
      _slow(_floorGrip * push);
    } else {
      vy = 0;
      _slow(_floorGrip * gravity * dt);
    }
  }

  void _slow(double amount) => vx = vx.sign * math.max(0, vx.abs() - amount);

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
    var landingX = s.x;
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
      landingX = s.isOnFloor ? whereItLanded(previousX, previousY, s) : s.x;
    }
    return Flight(
      landingX: landingX,
      time: time,
      apex: apex,
      heightAtNet: heightAtNet,
    );
  }

  static const double _dt = 1 / 60;

  /// The exact spot between two steps at which the floor was reached.
  static double whereItLanded(double previousX, double previousY, Shuttle s) {
    final fall = previousY - s.y;
    if (fall <= 0) return s.x;
    final t = ((previousY - Shuttle.groundY) / fall).clamp(0.0, 1.0);
    return previousX + (s.x - previousX) * t;
  }

  final double landingX;
  final double time;

  /// Highest point of the flight.
  final double apex;

  /// Height when crossing the net, or null if it never crossed.
  final double? heightAtNet;

  bool clearsNet(double margin) =>
      (heightAtNet ?? 0) > Court.netHeight + margin;
}
