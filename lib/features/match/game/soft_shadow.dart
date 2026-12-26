import 'package:flutter/painting.dart';

/// A shadow that fades out towards its edge.
class SoftShadow {
  SoftShadow(double strength)
    : _paint = Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(0, 0, 0, strength),
            Color.fromRGBO(0, 0, 0, strength * 0.7),
            const Color(0x00000000),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));

  final Paint _paint;

  void paint(Canvas canvas, Offset center, double width, double height) {
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(width / 2, height / 2)
      ..drawCircle(Offset.zero, 1, _paint)
      ..restore();
  }
}
