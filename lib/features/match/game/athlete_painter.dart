import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../../core/character.dart';

/// Everything needed to draw a player at one instant.
class AthletePose {
  double runPhase = 0;

  /// -1 is running backwards and 1 is running at the opponent.
  double run = 0;
  bool airborne = false;
  double armAngle = 35;
  double cheer = 0;
  double sad = 0;
  double breath = 0;
}

/// Draws a cartoon athlete in metres: feet at the origin, facing +x, y up.
class AthletePainter {
  AthletePainter(this.look);

  final AthleteLook look;
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _fill = Paint();

  static const _shoe = Color(0xFFFDFDFD);
  static const _eye = Color(0xFF1B1B22);

  void paint(Canvas canvas, AthletePose pose) {
    final run = pose.run.abs();
    final bob =
        math.sin(pose.runPhase * 2) * 0.03 * run +
        math.sin(pose.breath * 3) * 0.012;
    final hip = Offset(0, 0.8 + bob);
    final shoulder = Offset(0.04 + pose.run * 0.1, 1.34 + bob);

    final (backFoot, frontFoot) = _feet(pose);
    _leg(canvas, hip + const Offset(-0.07, 0), backFoot, dim: true);
    _offArm(canvas, shoulder, pose, run);
    _leg(canvas, hip + const Offset(0.07, 0), frontFoot, dim: false);
    _torso(canvas, hip, shoulder);
    _head(canvas, shoulder, pose);
    _racketArm(canvas, shoulder, pose);
  }

  (Offset, Offset) _feet(AthletePose pose) {
    if (pose.airborne) {
      return (const Offset(-0.34, 0.24), const Offset(0.16, 0.08));
    }
    final run = pose.run.abs();
    Offset foot(double phase, double stance) {
      final stride = math.sin(phase) * 0.36 * run * pose.run.sign;
      final lift = math.max(0.0, math.cos(phase)) * 0.2 * run;
      return Offset(stance * (1 - run) + stride, 0.05 + lift);
    }

    return (foot(pose.runPhase + math.pi, -0.2), foot(pose.runPhase, 0.2));
  }

  void _line(Canvas canvas, List<Offset> points, double width, Color color) {
    _stroke
      ..strokeWidth = width
      ..color = color;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, _stroke);
  }

  Color _shade(Color c, bool dim) =>
      dim ? Color.lerp(c, const Color(0xFF000000), 0.2)! : c;

  void _leg(Canvas canvas, Offset hip, Offset foot, {required bool dim}) {
    final knee = Offset.lerp(hip, foot, 0.5)! + const Offset(0.09, 0.03);
    _line(canvas, [hip, knee, foot], 0.13, _shade(look.skin, dim));
    _line(
      canvas,
      [hip, Offset.lerp(hip, knee, 0.75)!],
      0.23,
      _shade(look.shorts, dim),
    );
    _line(
      canvas,
      [foot + const Offset(-0.03, 0.02), foot + const Offset(0.11, 0)],
      0.12,
      _shade(_shoe, dim),
    );
  }

  void _torso(Canvas canvas, Offset hip, Offset shoulder) {
    _line(canvas, [hip, hip + const Offset(0, 0.05)], 0.33, look.shorts);
    _line(
      canvas,
      [hip + const Offset(0, 0.17), shoulder + const Offset(0, -0.05)],
      0.36,
      look.shirt,
    );
    _line(
      canvas,
      [hip + const Offset(-0.1, 0.17), shoulder + const Offset(-0.1, -0.08)],
      0.05,
      const Color(0x59FFFFFF),
    );
  }

  void _offArm(Canvas canvas, Offset shoulder, AthletePose pose, double run) {
    final swing = math.sin(pose.runPhase) * 35 * run;
    final resting = -20 + swing;
    // Balances the racket arm, and goes up to celebrate.
    final angle = resting + (100 - resting) * pose.cheer - 55 * pose.sad;
    final elbow = shoulder + _polar(angle - 35, 0.24);
    _line(
      canvas,
      [shoulder, elbow, elbow + _polar(angle + 15, 0.24)],
      0.11,
      _shade(look.skin, true),
    );
    _line(canvas, [shoulder, elbow], 0.16, _shade(look.shirt, true));
  }

  Offset _polar(double degrees, double length) {
    final r = degrees * math.pi / 180;
    return Offset(math.cos(r), math.sin(r)) * length;
  }

  void _racketArm(Canvas canvas, Offset shoulder, AthletePose pose) {
    final angle =
        pose.armAngle + (75 - pose.armAngle) * pose.cheer - 85 * pose.sad;
    final elbow = shoulder + _polar(angle - 22, 0.25);
    final hand = elbow + _polar(angle + 12, 0.25);
    final tilt = angle + 16;
    final throat = hand + _polar(tilt, 0.3);
    final center = hand + _polar(tilt, 0.52);

    _line(canvas, [hand, throat], 0.035, look.racket);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt * math.pi / 180);
    const face = Rect.fromLTRB(-0.23, -0.17, 0.23, 0.17);
    canvas.drawOval(face, _fill..color = const Color(0x40FFFFFF));
    _stroke
      ..strokeWidth = 0.012
      ..color = const Color(0x99FFFFFF);
    for (final d in const [-0.1, 0.0, 0.1]) {
      canvas.drawLine(Offset(d, -0.15), Offset(d, 0.15), _stroke);
      canvas.drawLine(Offset(-0.2, d * 0.8), Offset(0.2, d * 0.8), _stroke);
    }
    // A dark rim keeps pale rackets visible against a bright sky.
    _stroke
      ..strokeWidth = 0.08
      ..color = const Color(0x8010203A);
    canvas.drawOval(face, _stroke);
    _stroke
      ..strokeWidth = 0.045
      ..color = look.racket;
    canvas.drawOval(face, _stroke);
    canvas.restore();

    _line(canvas, [shoulder, elbow, hand], 0.12, look.skin);
    _line(
      canvas,
      [shoulder, Offset.lerp(shoulder, elbow, 0.8)!],
      0.18,
      look.shirt,
    );
    _line(
      canvas,
      [hand - _polar(tilt, 0.05), hand + _polar(tilt, 0.07)],
      0.06,
      const Color(0xFF22252E),
    );
    canvas.drawCircle(hand, 0.07, _fill..color = look.skin);
  }

  void _head(Canvas canvas, Offset shoulder, AthletePose pose) {
    canvas.save();
    canvas.translate(shoulder.dx + 0.04, shoulder.dy + 0.37);
    canvas.rotate(0.1 * pose.cheer - 0.3 * pose.sad);
    const r = 0.27;

    _fill.color = look.hair;
    switch (look.hairStyle) {
      case HairStyle.ponytail:
        canvas.drawOval(const Rect.fromLTRB(-0.52, -0.22, -0.2, 0.1), _fill);
      case HairStyle.long:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(-0.32, -0.5, -0.02, 0.14),
            const Radius.circular(0.13),
          ),
          _fill,
        );
      case HairStyle.bun:
        canvas.drawCircle(const Offset(-0.2, 0.26), 0.13, _fill);
      case HairStyle.spiky:
        final spikes = Path()..moveTo(0.24, 0.08);
        for (var i = 0; i <= 5; i++) {
          final a = 25 + i * 32.0;
          final tip = _polar(a, r + 0.15);
          final valley = _polar(a + 16, r - 0.01);
          spikes
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(valley.dx, valley.dy);
        }
        canvas.drawPath(spikes..close(), _fill);
      case HairStyle.short || HairStyle.bald:
        break;
    }

    canvas.drawCircle(Offset.zero, r, _fill..color = look.skin);
    if (look.hairStyle != HairStyle.bald) {
      // Hair cap covering the back and top of the head.
      canvas.drawPath(
        Path()
          ..addArc(
            Rect.fromCircle(center: Offset.zero, radius: r + 0.02),
            0.45,
            math.pi * 0.98,
          )
          ..quadraticBezierTo(-0.1, 0.06, 0.1, 0.13)
          ..close(),
        _fill..color = look.hair,
      );
    }
    _line(
      canvas,
      const [Offset(-0.25, 0.08), Offset(0, 0.14), Offset(0.24, 0.12)],
      0.06,
      look.shirt,
    );
    canvas.drawCircle(
      const Offset(-0.06, -0.04),
      0.055,
      _fill..color = look.skin,
    );

    if (pose.cheer > 0.5) {
      _line(
        canvas,
        const [Offset(0.08, 0), Offset(0.12, 0.035), Offset(0.16, 0)],
        0.025,
        _eye,
      );
    } else {
      canvas.drawOval(
        const Rect.fromLTRB(0.095, -0.035, 0.155, 0.06),
        _fill..color = _eye,
      );
      canvas.drawCircle(
        const Offset(0.135, 0.035),
        0.012,
        _fill..color = const Color(0xFFFFFFFF),
      );
    }
    final smile = pose.sad > 0.5 ? 0.04 : -0.03 - pose.cheer * 0.03;
    canvas.drawPath(
      Path()
        ..moveTo(0.08, -0.13)
        ..quadraticBezierTo(0.13, -0.13 + smile, 0.19, -0.11),
      _stroke
        ..strokeWidth = 0.022
        ..color = const Color(0xFF7A2F2F),
    );
    canvas.restore();
  }
}
