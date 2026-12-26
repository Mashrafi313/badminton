import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../../core/character.dart';
import 'athlete_pose.dart';

/// Draws an athlete in metres: feet at the origin, facing +x, y up. The light
/// comes from above and in front.
class AthletePainter {
  AthletePainter(this.look);

  final AthleteLook look;
  final Paint _fill = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static const _sole = Color(0xFF3A4454);
  static const _ink = Color(0xFF1B1B22);
  static const _black = Color(0xFF000000);
  static const _white = Color(0xFFFFFFFF);

  static Color _darker(Color c, double by) => Color.lerp(c, _black, by)!;
  static Color _lighter(Color c, double by) => Color.lerp(c, _white, by)!;

  void paint(Canvas canvas, AthletePose pose) {
    final nearHip = pose.onBody(0.035, 0);
    final farHip = pose.onBody(-0.035, 0);
    _arm(canvas, pose.offShoulder, pose.offShoulder + pose.offArm.hand, 0.22);
    _leg(canvas, farHip, pose.farFoot, pose.sway, 0.22);
    _leg(canvas, nearHip, pose.nearFoot, pose.sway, 0);
    _backHair(canvas, pose);
    _torso(canvas, pose);
    _head(canvas, pose);
    _trail(canvas, pose.racketTrail);
    _racket(canvas, pose.racketHand, pose.racketArm.racket);
    _arm(canvas, pose.racketShoulder, pose.racketHand, 0);
  }

  /// A limb that narrows from [a] to [b], lit along its upper edge.
  void _limb(
    Canvas canvas,
    Offset a,
    Offset b,
    double startRadius,
    double endRadius,
    Color color,
  ) {
    void shape(double scale, Offset nudge, Color shade) {
      final gap = b - a;
      final length = math.max(1e-4, gap.distance);
      final normal = Offset(-gap.dy, gap.dx) / length;
      final from = a + nudge;
      final to = b + nudge;
      final r1 = startRadius * scale;
      final r2 = endRadius * scale;
      _fill.color = shade;
      canvas
        ..drawPath(
          Path()..addPolygon([
            from + normal * r1,
            to + normal * r2,
            to - normal * r2,
            from - normal * r1,
          ], true),
          _fill,
        )
        ..drawCircle(from, r1, _fill)
        ..drawCircle(to, r2, _fill);
    }

    shape(1, Offset.zero, _darker(color, 0.17));
    shape(0.72, Offset(startRadius * 0.2, startRadius * 0.14), color);
  }

  void _leg(Canvas canvas, Offset hip, FootPose foot, double sway, double dim) {
    final ankle = foot.ankle;
    final knee = jointBetween(
      hip,
      ankle,
      AthletePose.thigh,
      AthletePose.shin,
      bend: 1,
    );
    final skin = _darker(look.skin, dim);
    _limb(canvas, hip, knee, 0.095, 0.062, skin);
    final calf = Offset.lerp(knee, ankle, 0.32)! + const Offset(-0.014, 0);
    _limb(canvas, knee, calf, 0.058, 0.062, skin);
    _limb(canvas, calf, ankle, 0.062, 0.036, skin);
    _limb(
      canvas,
      Offset.lerp(knee, ankle, 0.76)!,
      ankle,
      0.044,
      0.042,
      _darker(_white, dim + 0.04),
    );
    _foot(canvas, foot, dim);

    final hem = Offset.lerp(hip, knee, 0.68)! + Offset(sway * 0.025, 0);
    _limb(canvas, hip, hem, 0.115, 0.108, _darker(look.shorts, dim));
  }

  void _foot(Canvas canvas, FootPose foot, double dim) {
    canvas
      ..save()
      ..translate(foot.ankle.dx, foot.ankle.dy)
      ..rotate(foot.pitch * math.pi / 180);
    paintShoe(canvas, _darker(look.shoes, dim), _darker(look.shirt, dim));
    canvas.restore();
  }

  /// A shoe in metres, with the ankle at the origin and the toes at +x.
  static void paintShoe(Canvas canvas, Color color, Color stripe) {
    final fill = Paint();
    canvas
      ..drawPath(
        Path()
          ..moveTo(-0.075, -0.045)
          ..lineTo(-0.07, 0.015)
          ..quadraticBezierTo(-0.01, 0.045, 0.045, 0.012)
          ..quadraticBezierTo(0.1, -0.008, 0.16, -0.018)
          ..quadraticBezierTo(0.2, -0.03, 0.185, -0.05)
          ..close(),
        fill..color = color,
      )
      ..drawPath(
        Path()
          ..moveTo(0.02, 0.005)
          ..lineTo(0.065, -0.045)
          ..lineTo(0.1, -0.045)
          ..lineTo(0.05, 0.005)
          ..close(),
        fill..color = stripe,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-0.08, -0.07, 0.19, -0.043),
          const Radius.circular(0.012),
        ),
        fill..color = _sole,
      );
  }

  void _arm(Canvas canvas, Offset shoulder, Offset hand, double dim) {
    final skin = _darker(look.skin, dim);
    final elbow = jointBetween(
      shoulder,
      hand,
      AthletePose.upperArm,
      AthletePose.forearm,
      bend: -1,
    );
    _limb(canvas, shoulder, elbow, 0.056, 0.043, skin);
    _limb(canvas, elbow, hand, 0.045, 0.029, skin);
    canvas.drawCircle(hand, 0.042, _fill..color = skin);
    _limb(
      canvas,
      shoulder,
      Offset.lerp(shoulder, elbow, 0.56)!,
      0.076,
      0.073,
      _darker(look.shirt, dim),
    );
  }

  /// Draws in the body's own frame, with the hips at the origin.
  void _onBody(Canvas canvas, AthletePose pose, VoidCallback draw) {
    canvas
      ..save()
      ..translate(pose.pelvis.dx, pose.pelvis.dy)
      ..rotate(-pose.lean * math.pi / 180);
    draw();
    canvas.restore();
  }

  void _torso(Canvas canvas, AthletePose pose) => _onBody(canvas, pose, () {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-0.125, -0.07, 0.125, 0.12),
        const Radius.circular(0.06),
      ),
      _fill..color = _darker(look.shorts, 0.08),
    );
    // Neck.
    _limb(
      canvas,
      const Offset(0.005, 0.5),
      const Offset(0.025, 0.63),
      0.056,
      0.05,
      _darker(look.skin, 0.08),
    );

    final flap = pose.sway * 0.035;
    final turn = pose.twist * 0.02;
    final shirt = Path()
      ..moveTo(-0.135 + flap, 0.005)
      ..quadraticBezierTo(-0.112, 0.16, -0.14 + turn, 0.34)
      ..quadraticBezierTo(-0.155, 0.48, -0.07, 0.535)
      ..quadraticBezierTo(0.01, 0.56, 0.07, 0.53)
      ..quadraticBezierTo(0.155, 0.47, 0.142 + turn, 0.34)
      ..quadraticBezierTo(0.112, 0.16, 0.13 + flap, 0)
      ..quadraticBezierTo(0, -0.03, -0.135 + flap, 0.005)
      ..close();
    canvas
      ..drawPath(shirt, _fill..color = look.shirt)
      ..save()
      ..clipPath(shirt)
      // The back is turned away from the light.
      ..drawPath(
        Path()
          ..moveTo(-0.2, -0.05)
          ..lineTo(-0.055, -0.05)
          ..quadraticBezierTo(-0.02, 0.2, -0.085, 0.6)
          ..lineTo(-0.2, 0.6)
          ..close(),
        _fill..color = _darker(look.shirt, 0.17),
      )
      ..drawPath(
        Path()
          ..moveTo(0.075, 0.5)
          ..quadraticBezierTo(0.115, 0.3, 0.08, 0.02)
          ..lineTo(0.11, 0.02)
          ..quadraticBezierTo(0.15, 0.3, 0.115, 0.5)
          ..close(),
        _fill..color = _lighter(look.shirt, 0.22),
      );
    // Creases gather where the body bends.
    _stroke
      ..strokeWidth = 0.01
      ..color = _darker(look.shirt, 0.24);
    final bend = 0.03 + pose.lean.abs() * 0.0012;
    for (final y in const [0.09, 0.16]) {
      canvas.drawPath(
        Path()
          ..moveTo(-0.03, y - bend / 2)
          ..quadraticBezierTo(0.03, y + bend, 0.1, y + bend / 2),
        _stroke,
      );
    }
    canvas
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(-0.05, 0.542)
          ..quadraticBezierTo(0.02, 0.505, 0.07, 0.532),
        _stroke
          ..strokeWidth = 0.02
          ..color = _lighter(look.shirt, 0.45),
      );
  });

  void _onHead(Canvas canvas, AthletePose pose, VoidCallback draw) {
    final center = pose.onBody(0.035, AthletePose.headHeight);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate((pose.gaze - pose.lean * 0.35) * math.pi / 180)
      ..scale(1.06);
    draw();
    canvas.restore();
  }

  /// Hair that hangs behind the shoulders.
  void _backHair(Canvas canvas, AthletePose pose) => _onHead(canvas, pose, () {
    final swing = pose.sway * 0.09;
    _fill.color = _darker(look.hair, 0.12);
    switch (look.hairStyle) {
      case HairStyle.ponytail:
        canvas.drawPath(
          Path()
            ..moveTo(-0.12, 0.13)
            ..quadraticBezierTo(-0.3, 0.14, -0.27 + swing, -0.08)
            ..quadraticBezierTo(-0.25 + swing, -0.2, -0.2 + swing, -0.24)
            ..quadraticBezierTo(-0.19, -0.08, -0.13, 0.03)
            ..close(),
          _fill,
        );
      case HairStyle.long:
        canvas.drawPath(
          Path()
            ..moveTo(-0.02, 0.17)
            ..quadraticBezierTo(-0.2, 0.14, -0.18, -0.06)
            ..quadraticBezierTo(-0.2 + swing, -0.24, -0.16 + swing, -0.35)
            ..quadraticBezierTo(-0.08 + swing, -0.37, -0.03 + swing, -0.3)
            ..lineTo(0, -0.05)
            ..close(),
          _fill,
        );
      case HairStyle.bun:
        canvas.drawCircle(const Offset(-0.15, 0.15), 0.072, _fill);
      case HairStyle.short || HairStyle.spiky || HairStyle.bald:
        break;
    }
  });

  static final Path _face = Path()
    ..moveTo(-0.145, 0.02)
    ..cubicTo(-0.15, 0.13, -0.08, 0.19, 0.01, 0.19)
    ..cubicTo(0.1, 0.19, 0.143, 0.12, 0.143, 0.055)
    ..lineTo(0.142, 0.025)
    ..quadraticBezierTo(0.178, -0.026, 0.174, -0.04)
    ..quadraticBezierTo(0.165, -0.056, 0.143, -0.056)
    ..quadraticBezierTo(0.156, -0.08, 0.144, -0.098)
    ..quadraticBezierTo(0.15, -0.13, 0.132, -0.152)
    ..quadraticBezierTo(0.1, -0.184, 0.05, -0.168)
    ..quadraticBezierTo(-0.04, -0.14, -0.075, -0.095)
    ..quadraticBezierTo(-0.14, -0.06, -0.145, 0.02)
    ..close();

  static final Path _hairCap = Path()
    ..moveTo(0.138, 0.09)
    ..cubicTo(0.13, 0.18, 0.06, 0.213, -0.005, 0.211)
    ..cubicTo(-0.11, 0.21, -0.175, 0.13, -0.166, 0)
    ..quadraticBezierTo(-0.16, -0.07, -0.115, -0.092)
    ..lineTo(-0.07, -0.05)
    ..quadraticBezierTo(-0.055, 0, -0.03, 0.05)
    ..quadraticBezierTo(0.02, 0.085, 0.07, 0.078)
    ..quadraticBezierTo(0.11, 0.075, 0.138, 0.09)
    ..close();

  void _head(Canvas canvas, AthletePose pose) => _onHead(canvas, pose, () {
    canvas
      ..drawPath(_face, _fill..color = look.skin)
      ..save()
      ..clipPath(_face)
      // Shade under the jaw and at the back of the cheek.
      ..drawPath(
        Path()
          ..moveTo(-0.16, 0.04)
          ..quadraticBezierTo(-0.03, -0.04, 0.03, -0.125)
          ..quadraticBezierTo(0.08, -0.15, 0.14, -0.15)
          ..lineTo(0.14, -0.2)
          ..lineTo(-0.16, -0.2)
          ..close(),
        _fill..color = _darker(look.skin, 0.13),
      )
      ..restore();
    _hair(canvas);
    _features(canvas, pose);
  });

  void _hair(Canvas canvas) {
    if (look.hairStyle == HairStyle.bald) {
      canvas.drawPath(
        _hairCap,
        _fill..color = look.hair.withValues(alpha: 0.16),
      );
    } else {
      canvas.drawPath(_hairCap, _fill..color = look.hair);
      if (look.hairStyle == HairStyle.spiky) {
        final spikes = Path()..moveTo(0.13, 0.1);
        for (var i = 0; i < 6; i++) {
          final angle = 42 + i * 25.0;
          final tip = polar(angle, 0.275);
          final valley = polar(angle + 13, 0.19);
          spikes
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(valley.dx, valley.dy);
        }
        canvas.drawPath(spikes..close(), _fill);
      }
      canvas.drawPath(
        Path()
          ..moveTo(0.08, 0.165)
          ..quadraticBezierTo(0, 0.205, -0.08, 0.165),
        _stroke
          ..strokeWidth = 0.014
          ..color = _lighter(look.hair, 0.2),
      );
    }
    // The headband, in the colour of the shirt.
    canvas.drawPath(
      Path()
        ..moveTo(-0.158, 0.06)
        ..quadraticBezierTo(0, 0.105, 0.14, 0.092),
      _stroke
        ..strokeWidth = 0.034
        ..color = look.shirt,
    );
    canvas
      ..drawOval(
        const Rect.fromLTRB(-0.052, -0.05, 0.008, 0.032),
        _fill..color = look.skin,
      )
      ..drawOval(
        const Rect.fromLTRB(-0.036, -0.032, -0.006, 0.014),
        _fill..color = _darker(look.skin, 0.2),
      );
  }

  void _features(Canvas canvas, AthletePose pose) {
    final isHappy = pose.cheer > 0.5;
    if (isHappy) {
      canvas.drawPath(
        Path()
          ..moveTo(0.072, 0.01)
          ..quadraticBezierTo(0.095, 0.034, 0.12, 0.012),
        _stroke
          ..strokeWidth = 0.012
          ..color = _ink,
      );
    } else {
      canvas
        ..drawOval(
          const Rect.fromLTRB(0.068, -0.004, 0.124, 0.034),
          _fill..color = _white,
        )
        ..drawCircle(const Offset(0.103, 0.015), 0.0165, _fill..color = _ink)
        ..drawCircle(const Offset(0.108, 0.021), 0.005, _fill..color = _white);
    }
    final frown = pose.sad * 0.014;
    canvas.drawPath(
      Path()
        ..moveTo(0.062, 0.052 - frown)
        ..quadraticBezierTo(0.095, 0.066, 0.128, 0.052 + frown),
      _stroke
        ..strokeWidth = 0.013
        ..color = _darker(look.hair, 0.1),
    );
    if (isHappy) {
      canvas.drawPath(
        Path()
          ..moveTo(0.08, -0.084)
          ..quadraticBezierTo(0.115, -0.09, 0.143, -0.082)
          ..quadraticBezierTo(0.125, -0.128, 0.08, -0.084)
          ..close(),
        _fill..color = const Color(0xFF7A2F2F),
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(0.088, -0.1 - pose.sad * 0.01)
          ..quadraticBezierTo(0.12, -0.106 + pose.sad * 0.016, 0.143, -0.097),
        _stroke
          ..strokeWidth = 0.011
          ..color = _darker(look.skin, 0.45),
      );
    }
  }

  /// The blur a fast racket leaves behind.
  void _trail(Canvas canvas, List<Offset> points) {
    if (points.length < 3) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final middle = Offset.lerp(points[i], points[i + 1], 0.5)!;
      path.quadraticBezierTo(points[i].dx, points[i].dy, middle.dx, middle.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    _stroke.strokeCap = StrokeCap.butt;
    for (final width in const [0.26, 0.17, 0.08]) {
      canvas.drawPath(
        path,
        _stroke
          ..strokeWidth = width
          ..color = const Color(0x1CFFFFFF),
      );
    }
    _stroke.strokeCap = StrokeCap.round;
  }

  void _racket(Canvas canvas, Offset hand, double angle) {
    canvas
      ..save()
      ..translate(hand.dx, hand.dy)
      ..rotate(angle * math.pi / 180);
    _stroke
      ..strokeWidth = 0.02
      ..color = const Color(0xFF39424F);
    canvas.drawLine(const Offset(0.06, 0), const Offset(0.35, 0), _stroke);

    const center = Offset(AthletePose.racketReach, 0);
    final face = Rect.fromCenter(center: center, width: 0.33, height: 0.26);
    canvas
      ..drawOval(face, _fill..color = const Color(0x2EFFFFFF))
      ..save()
      ..clipPath(Path()..addOval(face));
    _stroke
      ..strokeWidth = 0.007
      ..color = const Color(0xB3FFFFFF);
    for (var i = -4; i <= 4; i++) {
      final along = center.dx + i * 0.036;
      canvas.drawLine(Offset(along, -0.13), Offset(along, 0.13), _stroke);
      if (i.abs() < 4) {
        canvas.drawLine(
          Offset(0.33, i * 0.036),
          Offset(0.67, i * 0.036),
          _stroke,
        );
      }
    }
    canvas.restore();
    // A dark rim keeps pale rackets visible against a bright sky.
    canvas
      ..drawOval(
        face,
        _stroke
          ..strokeWidth = 0.05
          ..color = const Color(0x8010203A),
      )
      ..drawOval(
        face,
        _stroke
          ..strokeWidth = 0.026
          ..color = look.racket,
      )
      ..drawLine(
        const Offset(-0.07, 0),
        const Offset(0.1, 0),
        _stroke
          ..strokeWidth = 0.042
          ..color = const Color(0xFF22252E),
      )
      ..restore();
  }
}
