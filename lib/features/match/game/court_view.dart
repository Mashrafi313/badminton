import 'dart:math' as math;
import 'dart:ui';

import '../domain/court.dart';

/// Maps court metres to screen pixels.
class CourtView {
  CourtView(this.size)
    : scale = math.min(
        size.width / 13.4,
        size.height * (_groundLine - _scoreboard) / (Court.ceiling + 0.2),
      ),
      groundY = size.height * _groundLine;

  static const double _groundLine = 0.69;

  /// Space kept for the scoreboard, so the shuttle always flies below it.
  static const double _scoreboard = 0.168;

  final Size size;
  final double scale;
  final double groundY;

  /// Metres between the floor and the scoreboard.
  double get roomAbove => (groundY - size.height * _scoreboard) / scale;

  Offset at(double x, double y) =>
      Offset(size.width / 2 + x * scale, groundY - y * scale);

  /// A point on the floor; [z] runs from -1 (far edge) to 1 (near edge).
  Offset floor(double x, double z) => Offset(
    size.width / 2 + (x * (1 + 0.06 * z) - 0.14 * z) * scale,
    groundY + z * 0.48 * scale,
  );
}
