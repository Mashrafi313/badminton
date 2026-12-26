import 'dart:math' as math;

import 'court.dart';
import 'shuttle.dart';

/// What a shuttle ran into on its way across.
enum NetContact { none, tape, mesh, under }

/// The net: a firm tape along the top and soft mesh hanging below it.
abstract final class Net {
  static const double depth = 0.76;
  static const double bottom = Court.netHeight - depth;

  static const double _tapeRadius = 0.02;
  static const double _tapeBounce = 0.3;
  static const double _tapeGrip = 0.3;
  static const double _restingSpeed = 0.1;
  static const double _meshBounce = 0.08;
  static const double _meshSlip = 0.3;

  /// Bounces [s] off whatever it met in the last [dt] seconds, in which it came
  /// from the previous point.
  static NetContact collide(
    Shuttle s,
    double previousX,
    double previousY,
    double dt,
  ) {
    final moveX = s.x - previousX;
    final moveY = s.y - previousY;
    final length = moveX * moveX + moveY * moveY;
    if (length == 0) return NetContact.none;

    const tapeY = Court.netHeight - _tapeRadius;
    const touching = _tapeRadius + Shuttle.corkRadius;
    final nearest =
        ((-previousX * moveX + (tapeY - previousY) * moveY) / length).clamp(
          0.0,
          1.0,
        );
    final gapX = previousX + moveX * nearest;
    final gapY = previousY + moveY * nearest - tapeY;
    if (gapX * gapX + gapY * gapY < touching * touching) {
      final (x, y, time) = _whereItTouched(
        previousX,
        previousY - tapeY,
        moveX,
        moveY,
        touching,
      );
      if (!_hitTape(s, x, y)) return NetContact.none;
      // Carries on with its new speed for the rest of the time.
      s
        ..x = x + s.vx * dt * (1 - time)
        ..y = y + tapeY + s.vy * dt * (1 - time);
      return NetContact.tape;
    }

    if (previousX * s.x > 0 || previousX == s.x) return NetContact.none;
    final height = previousY - moveY * previousX / moveX;
    if (height > Court.netHeight) return NetContact.none;
    if (height < bottom) return NetContact.under;
    s
      ..x = previousX.sign * Shuttle.corkRadius
      ..y = height
      ..vx *= -_meshBounce
      ..vy *= _meshSlip;
    return NetContact.mesh;
  }

  /// The first point on the path that is [reach] from the tape, measured from
  /// the tape itself, and the part of the path before it.
  static (double, double, double) _whereItTouched(
    double x,
    double y,
    double moveX,
    double moveY,
    double reach,
  ) {
    final a = moveX * moveX + moveY * moveY;
    final b = x * moveX + y * moveY;
    final c = x * x + y * y - reach * reach;
    final root = b * b - a * c;
    final t = root <= 0 ? 0.0 : ((-b - math.sqrt(root)) / a).clamp(0.0, 1.0);
    return (x + moveX * t, y + moveY * t, t);
  }

  /// Splits the speed into straight at the tape and along it. The first part
  /// bounces and the second only rubs. False when already moving away.
  static bool _hitTape(Shuttle s, double x, double y) {
    final distance = math.max(1e-6, math.sqrt(x * x + y * y));
    final outX = x / distance;
    final outY = y / distance;
    final straight = s.vx * outX + s.vy * outY;
    if (straight >= 0) return false;
    final alongX = s.vx - straight * outX;
    final alongY = s.vy - straight * outY;
    // Rubbing grows with how hard the two hit. Lying on the tape it just rolls.
    final along = math.sqrt(alongX * alongX + alongY * alongY);
    final press = math.max(0.0, -straight - _restingSpeed);
    final rubbed = _tapeGrip * (1 + _tapeBounce) * press;
    final kept = along == 0 ? 0.0 : math.max(0.0, 1 - rubbed / along);
    s
      ..vx = alongX * kept - straight * _tapeBounce * outX
      ..vy = alongY * kept - straight * _tapeBounce * outY;
    return true;
  }
}
