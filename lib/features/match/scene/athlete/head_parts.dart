import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../solid.dart';
import 'hair_parts.dart';
import 'part_builder.dart';

/// The head and face, looking along +x.
class HeadParts extends PartBuilder {
  HeadParts(super.look, super.profile);

  static const _ink = Color(0xFF1B1B22);

  Solid head({required bool isHappy}) {
    final skin = look.skin;
    final solid = Solid();
    form(
      solid,
      const [
        Slice(-0.18, 0.018, 0.018, x: 0.07),
        Slice(-0.17, 0.052, 0.046, x: 0.06),
        Slice(-0.14, 0.088, 0.075, x: 0.04),
        Slice(-0.09, 0.117, 0.1, x: 0.018),
        Slice(-0.03, 0.135, 0.115, x: 0.004),
        Slice(0.04, 0.143, 0.122),
        Slice(0.1, 0.133, 0.115),
        Slice(0.15, 0.1, 0.09),
        Slice(0.178, 0.045, 0.04),
      ],
      skin,
      sides: 22,
      paint: (_, y) => PartBuilder.darker(skin, y < -0.15 ? 0.14 : 0),
    );
    for (final side in const [-1.0, 1.0]) {
      _eye(solid, side, isHappy: isHappy);
      _ear(solid, side);
    }
    _nose(solid);
    _mouth(solid, isHappy: isHappy);
    HairParts(look, profile).cover(solid);
    // The headband.
    form(
      solid,
      const [
        Slice(0.062, 0.15, 0.13, x: -0.006),
        Slice(0.067, 0.163, 0.146, x: -0.006),
        Slice(0.096, 0.162, 0.1455, x: -0.008),
        Slice(0.101, 0.148, 0.129, x: -0.008),
      ],
      look.shirt,
      sides: 22,
      isClosed: false,
    );
    return solid;
  }

  void _eye(Solid solid, double side, {required bool isHappy}) {
    final skin = look.skin;
    final z = side * 0.048;
    // The brow, a little higher when happy.
    final brow = isHappy ? 0.006 : 0.0;
    solid.cord(
      [
        Vector3(0.137, 0.043 + brow, side * 0.021),
        Vector3(0.132, 0.05 + brow, side * 0.047),
        Vector3(0.112, 0.044 + brow, side * 0.078),
      ],
      0.0068,
      PartBuilder.darker(look.hair, 0.15),
      endRadius: 0.003,
    );
    if (isHappy) {
      // Closed in a smile.
      solid.cord(
        [
          Vector3(0.1355, 0.007, side * 0.024),
          Vector3(0.131, 0.018, z),
          Vector3(0.1175, 0.007, side * 0.071),
        ],
        0.0042,
        _ink,
      );
      return;
    }
    ball(
      solid,
      Vector3(0.111, 0.01, z),
      Vector3(0.021, 0.0175, 0.0265),
      PartBuilder.white,
    );
    ball(
      solid,
      Vector3(0.1215, 0.01, z),
      Vector3(0.0125, 0.0135, 0.0135),
      const Color(0xFF5A3823),
    );
    ball(
      solid,
      Vector3(0.1275, 0.01, z),
      Vector3(0.0082, 0.0082, 0.0082),
      _ink,
    );
    ball(
      solid,
      Vector3(0.1345, 0.0148, z - 0.004),
      Vector3.all(0.0027),
      PartBuilder.white,
    );
    // The lid covers the top of the eye, or it would stare.
    ball(
      solid,
      Vector3(0.1105, 0.0215, z),
      Vector3(0.0245, 0.0105, 0.0295),
      PartBuilder.darker(skin, 0.07),
    );
    solid.cord(
      [
        Vector3(0.131, 0.0125, side * 0.0225),
        Vector3(0.1355, 0.0175, z),
        Vector3(0.1175, 0.0125, side * 0.0755),
      ],
      0.0026,
      _ink,
    );
  }

  void _ear(Solid solid, double side) {
    ball(
      solid,
      Vector3(-0.012, -0.012, side * 0.12),
      Vector3(0.027, 0.038, 0.014),
      PartBuilder.darker(look.skin, 0.04),
    );
    ball(
      solid,
      Vector3(-0.007, -0.011, side * 0.128),
      Vector3(0.015, 0.024, 0.0095),
      PartBuilder.darker(look.skin, 0.2),
    );
  }

  void _nose(Solid solid) {
    final skin = PartBuilder.lighter(look.skin, 0.04);
    solid.cord(
      [Vector3(0.13, 0.03, 0), Vector3(0.14, 0, 0), Vector3(0.149, -0.03, 0)],
      0.009,
      skin,
      endRadius: 0.0145,
      sides: sidesFor(8),
    );
    ball(
      solid,
      Vector3(0.149, -0.034, 0),
      Vector3(0.0175, 0.014, 0.0165),
      skin,
    );
    for (final side in const [-1.0, 1.0]) {
      ball(
        solid,
        Vector3(0.137, -0.039, side * 0.0135),
        Vector3(0.0125, 0.0095, 0.0095),
        look.skin,
      );
    }
  }

  void _mouth(Solid solid, {required bool isHappy}) {
    final lips = Color.lerp(look.skin, const Color(0xFFA8443F), 0.42)!;
    if (isHappy) {
      ball(
        solid,
        Vector3(0.12, -0.089, 0),
        Vector3(0.02, 0.0215, 0.042),
        const Color(0xFF6B2426),
      );
      ball(
        solid,
        Vector3(0.1235, -0.081, 0),
        Vector3(0.0185, 0.0095, 0.034),
        PartBuilder.white,
      );
      return;
    }
    ball(solid, Vector3(0.122, -0.081, 0), Vector3(0.017, 0.0052, 0.03), lips);
    ball(
      solid,
      Vector3(0.121, -0.0925, 0),
      Vector3(0.0175, 0.0065, 0.024),
      lips,
    );
    ball(
      solid,
      Vector3(0.1222, -0.0865, 0),
      Vector3(0.0165, 0.0022, 0.031),
      PartBuilder.darker(look.skin, 0.6),
    );
  }
}
