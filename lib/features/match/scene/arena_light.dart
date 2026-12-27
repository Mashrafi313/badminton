import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../../../core/catalog.dart';
import 'solid.dart';

/// The colours of the light in an arena.
class ArenaLight {
  const ArenaLight({
    required this.color,
    required this.strength,
    required this.direction,
    required this.fill,
    this.air = const Color(0xFFD5EAF5),
  });

  final Color color;
  final double strength;
  final (double, double, double) direction;

  /// Light that comes from all around, such as from the sky.
  final double fill;

  /// What far hills fade into.
  final Color air;

  /// The light that a matt surface facing [normal] sends back, worked out like
  /// the 3D engine does it. Its surroundings are brighter above than below.
  Vector3 on(Vector3 normal) {
    final (x, y, z) = direction;
    final towardsLight = -Vector3(x, y, z).normalized();
    final direct = strength / math.pi * math.max(0.0, normal.dot(towardsLight));
    final around = fill * (0.6 + 0.32 * normal.y);
    final tint = Solid.linear(color);
    return Vector3(tint.x, tint.y, tint.z) * direct + Vector3.all(around);
  }

  static ArenaLight of(Arena arena) => switch (arena) {
    Arena.village => const ArenaLight(
      color: Color(0xFFFFF1CE),
      strength: 3,
      direction: (-0.6, -1, 0.5),
      fill: 0.6,
    ),
    Arena.teaGarden => const ArenaLight(
      color: Color(0xFFFFEFC8),
      strength: 2.8,
      direction: (0.6, -1, 0.5),
      fill: 0.6,
      air: Color(0xFFE3F0E6),
    ),
    Arena.forest => const ArenaLight(
      color: Color(0xFFFFF0C9),
      strength: 2.5,
      direction: (-0.5, -1, 0.4),
      fill: 0.55,
      air: Color(0xFFD9EBCF),
    ),
    Arena.waterfall => const ArenaLight(
      color: Color(0xFFF4FBFF),
      strength: 2.6,
      direction: (0.4, -1, 0.5),
      fill: 0.6,
    ),
    Arena.snow => const ArenaLight(
      color: Color(0xFFFFF4E6),
      strength: 2.3,
      direction: (-0.6, -0.9, 0.5),
      fill: 0.6,
      air: Color(0xFFDCE9F6),
    ),
  };
}
