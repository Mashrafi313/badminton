import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../../../../core/character.dart';
import '../../../../core/graphics_quality.dart';
import '../solid.dart';

/// Shapes that every part of a player is made of. Better graphics give them
/// more sides and smoother outlines.
abstract class PartBuilder {
  PartBuilder(this.look, this.profile)
    : curve = switch (profile) {
        GraphicsProfile.low => 1,
        GraphicsProfile.medium => 2,
        GraphicsProfile.high || GraphicsProfile.ultra => 3,
      },
      _roundness = switch (profile) {
        GraphicsProfile.low => 0.8,
        GraphicsProfile.medium => 1,
        GraphicsProfile.high => 1.4,
        GraphicsProfile.ultra => 1.7,
      };

  final AthleteLook look;
  final GraphicsProfile profile;

  /// Pieces between two given slices.
  final int curve;

  /// How many sides round shapes have, where 1 is normal.
  final double _roundness;

  static const white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);

  static Color darker(Color c, double by) => Color.lerp(c, _black, by)!;
  static Color lighter(Color c, double by) => Color.lerp(c, white, by)!;

  int sidesFor(int normal) => math.max(5, (normal * _roundness).round());

  /// A smooth shape through [slices].
  void form(
    Solid solid,
    List<Slice> slices,
    Color color, {
    int sides = 12,
    bool isClosed = true,
    Color? top,
    Matrix4? at,
    Color Function(double around, double y)? paint,
  }) => solid.loft(
    Slice.smooth(slices, curve),
    color,
    sides: sidesFor(sides),
    isClosed: isClosed,
    top: top,
    at: at,
    paint: paint,
  );

  void ball(Solid solid, Vector3 center, Vector3 radii, Color color) =>
      solid.ball(center, radii, color, sides: sidesFor(9), rows: 4 + curve);

  /// A ring of cloth. It needs as many [sides] as the shape that it goes
  /// around, or the corners of that shape poke through.
  void band(
    Solid solid,
    Slice low,
    Slice high,
    Color color, {
    int sides = 12,
  }) => solid.loft([low, high], color, sides: sidesFor(sides), isClosed: false);
}
