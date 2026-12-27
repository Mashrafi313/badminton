import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../solid.dart';
import 'part_builder.dart';

/// Everything below the head. Each limb runs up the y axis from its upper
/// joint, and the front of the body looks along +x.
class BodyParts extends PartBuilder {
  BodyParts(super.look, super.profile);

  static const _sock = Color(0xFFF7F8FA);
  static const _wristband = Slice.round(0.2, 0.0335);

  /// 1 on the outer sides of a limb or body, and 0 in front and behind.
  static double flank(double around) =>
      ((math.sin(around).abs() - 0.86) / 0.08).clamp(0.0, 1.0);

  Solid torso() {
    final shirt = look.shirt;
    final panel = PartBuilder.darker(shirt, 0.38);
    final trim = PartBuilder.lighter(shirt, 0.6);
    final solid = Solid();
    form(
      solid,
      const [
        Slice.round(0.47, 0.062, x: 0.002),
        Slice.round(0.54, 0.052, x: 0.01),
        Slice.round(0.61, 0.05, x: 0.02),
        Slice.round(0.67, 0.052, x: 0.03),
      ],
      look.skin,
      paint: (_, y) => PartBuilder.darker(look.skin, y > 0.58 ? 0.2 : 0.06),
    );
    form(
      solid,
      const [
        Slice(-0.075, 0.137, 0.178),
        Slice(-0.03, 0.134, 0.174),
        Slice(0.06, 0.122, 0.158),
        Slice(0.16, 0.115, 0.149),
        Slice(0.27, 0.127, 0.166, x: 0.004),
        Slice(0.37, 0.131, 0.182, x: 0.006),
        Slice(0.44, 0.119, 0.182, x: 0.003),
        Slice(0.49, 0.094, 0.15),
        Slice(0.525, 0.07, 0.096),
        Slice(0.545, 0.06, 0.07),
      ],
      shirt,
      sides: 22,
      paint: (around, y) {
        // Folds of cloth above the waist, and shade where it hangs.
        final fold = math.sin(around * 5 + y * 21) * (y < 0.2 ? 0.07 : 0.02);
        final base = PartBuilder.darker(shirt, (0.06 + fold).clamp(0.0, 1.0));
        return Color.lerp(base, panel, y < 0.42 ? flank(around) : 0)!;
      },
    );
    band(
      solid,
      const Slice(-0.079, 0.14, 0.181),
      const Slice(-0.058, 0.1385, 0.1795),
      trim,
      sides: 22,
    );
    // A slanted flash across the chest.
    solid.loft(
      const [
        Slice(0.265, 0.129, 0.168, x: 0.004),
        Slice(0.3, 0.1305, 0.1725, x: 0.0045),
      ],
      trim,
      sides: sidesFor(22),
      isClosed: false,
    );
    form(
      solid,
      const [
        Slice(0.522, 0.074, 0.1),
        Slice(0.538, 0.07, 0.084),
        Slice(0.556, 0.061, 0.067, x: 0.002),
      ],
      trim,
      isClosed: false,
      sides: 16,
    );
    return solid;
  }

  Solid hips() {
    final solid = Solid();
    form(
      solid,
      const [
        Slice(-0.135, 0.05, 0.07),
        Slice(-0.11, 0.092, 0.125),
        Slice(-0.06, 0.12, 0.158),
        Slice(-0.01, 0.12, 0.158),
        Slice(0.03, 0.1, 0.136),
      ],
      look.shorts,
      sides: 18,
    );
    return solid;
  }

  Solid thigh() {
    final shorts = look.shorts;
    final stripe = PartBuilder.lighter(shorts, 0.55);
    final solid = Solid();
    form(
      solid,
      const [
        Slice.round(0.1, 0.08),
        Slice.round(0.22, 0.082, x: 0.008),
        Slice.round(0.34, 0.068, x: 0.008),
        Slice.round(0.43, 0.056, x: 0.006),
        Slice.round(0.48, 0.053, x: 0.008),
        Slice.round(0.52, 0.04, x: 0.004),
        Slice.round(0.535, 0.012),
      ],
      look.skin,
      sides: 14,
      top: PartBuilder.darker(look.skin, 0.06),
    );
    form(
      solid,
      const [
        Slice.round(-0.075, 0.02),
        Slice.round(-0.055, 0.062),
        Slice.round(-0.02, 0.092),
        Slice.round(0.05, 0.106),
        Slice.round(0.17, 0.112),
        Slice.round(0.3, 0.121),
        Slice.round(0.302, 0.088),
      ],
      shorts,
      sides: 18,
      paint: (around, y) {
        final fold = math.sin(around * 4 + y * 26).abs() * 0.12;
        return Color.lerp(
          PartBuilder.darker(shorts, fold),
          stripe,
          flank(around),
        )!;
      },
    );
    band(
      solid,
      const Slice.round(0.283, 0.1222),
      const Slice.round(0.3015, 0.1232),
      stripe,
      sides: 18,
    );
    return solid;
  }

  Solid shin() {
    final solid = Solid();
    form(
      solid,
      const [
        Slice.round(-0.05, 0.014),
        Slice.round(-0.035, 0.038, x: 0.004),
        Slice.round(0, 0.052, x: 0.006),
        Slice.round(0.05, 0.051, x: 0.002),
        Slice.round(0.13, 0.058, x: -0.014),
        Slice.round(0.19, 0.056, x: -0.016),
        Slice.round(0.28, 0.042, x: -0.007),
        Slice.round(0.38, 0.034),
      ],
      look.skin,
      sides: 14,
    );
    ball(
      solid,
      Vector3(0.032, 0.004, 0),
      Vector3(0.026, 0.034, 0.03),
      PartBuilder.lighter(look.skin, 0.04),
    );
    form(
      solid,
      const [
        Slice.round(0.285, 0.044, x: -0.006),
        Slice.round(0.292, 0.0485, x: -0.006),
        Slice.round(0.33, 0.045, x: -0.004),
        Slice.round(0.39, 0.04),
        Slice.round(0.44, 0.0405),
        Slice.round(0.47, 0.043),
      ],
      _sock,
      sides: 14,
    );
    band(
      solid,
      const Slice.round(0.306, 0.0494, x: -0.0055),
      const Slice.round(0.32, 0.0482, x: -0.005),
      look.shirt,
      sides: 14,
    );
    return solid;
  }

  Solid shoe() {
    final solid = Solid();
    final color = look.shoes;
    // Built from heel to toe, so lay the y axis along the ground.
    final along = Matrix4.rotationZ(-math.pi / 2);
    form(
      solid,
      const [
        Slice(-0.088, 0.006, 0.012, x: 0.034),
        Slice(-0.08, 0.03, 0.03, x: 0.028),
        Slice(-0.05, 0.047, 0.04, x: 0.014),
        Slice(-0.005, 0.05, 0.043, x: 0.012),
        Slice(0.05, 0.039, 0.046, x: 0.024),
        Slice(0.1, 0.028, 0.051, x: 0.034),
        Slice(0.145, 0.022, 0.047, x: 0.04),
        Slice(0.175, 0.014, 0.034, x: 0.044),
        Slice(0.188, 0.003, 0.01, x: 0.048),
      ],
      color,
      sides: 14,
      at: along,
      paint: (_, y) => y > 0.12 ? PartBuilder.darker(color, 0.1) : color,
    );
    solid
      ..loft(
        const [
          Slice(-0.058, 0.139, 0.05, x: 0.05),
          Slice(-0.042, 0.137, 0.049, x: 0.05),
          Slice(-0.036, 0.13, 0.044, x: 0.05),
        ],
        PartBuilder.white,
        sides: sidesFor(18),
      )
      ..loft(
        const [
          Slice(-0.069, 0.135, 0.048, x: 0.05),
          Slice(-0.057, 0.14, 0.051, x: 0.05),
        ],
        look.shirt,
        sides: sidesFor(18),
      );
    for (final side in const [-1.0, 1.0]) {
      solid.cord(
        [
          Vector3(-0.03, 0.012, side * 0.0405),
          Vector3(0.02, -0.022, side * 0.0465),
          Vector3(0.075, -0.034, side * 0.0495),
        ],
        0.0062,
        look.shirt,
        endRadius: 0.003,
      );
    }
    for (var i = 0; i < 3; i++) {
      final x = 0.038 + i * 0.021;
      final y = 0.018 - i * 0.0125;
      solid.cord(
        [
          Vector3(x, y - 0.011, -0.025),
          Vector3(x + 0.003, y, 0),
          Vector3(x, y - 0.011, 0.025),
        ],
        0.0038,
        PartBuilder.lighter(look.shorts, 0.7),
      );
    }
    return solid;
  }

  Solid upperArm() {
    final shirt = look.shirt;
    final solid = Solid();
    form(solid, const [
      Slice.round(0.08, 0.046),
      Slice.round(0.15, 0.048, x: 0.004),
      Slice.round(0.22, 0.041, x: 0.002),
      Slice.round(0.28, 0.036),
      Slice.round(0.31, 0.028),
      Slice.round(0.322, 0.008),
    ], look.skin);
    form(
      solid,
      const [
        Slice.round(-0.07, 0.008),
        Slice.round(-0.058, 0.036),
        Slice.round(-0.03, 0.059),
        Slice.round(0.01, 0.07),
        Slice.round(0.08, 0.07),
        Slice.round(0.165, 0.076),
        Slice.round(0.167, 0.05),
      ],
      shirt,
      sides: 16,
      paint: (around, y) => PartBuilder.darker(
        shirt,
        0.05 + math.sin(around * 3 + y * 30).abs() * 0.08,
      ),
    );
    band(
      solid,
      const Slice.round(0.148, 0.0768),
      const Slice.round(0.1665, 0.0778),
      PartBuilder.lighter(shirt, 0.6),
      sides: 16,
    );
    return solid;
  }

  Solid forearm({required bool holdsRacket}) {
    final skin = look.skin;
    final solid = Solid();
    form(solid, const [
      Slice.round(-0.035, 0.01),
      Slice.round(-0.02, 0.028),
      Slice.round(0.01, 0.037),
      Slice.round(0.06, 0.042),
      Slice.round(0.12, 0.037),
      Slice.round(0.19, 0.028),
      Slice.round(0.25, 0.0235),
      Slice.round(0.275, 0.022),
    ], skin);
    form(solid, const [
      Slice.round(0.196, 0.029),
      _wristband,
      Slice.round(0.23, 0.032),
      Slice.round(0.234, 0.027),
    ], PartBuilder.lighter(look.shirt, 0.6));
    if (holdsRacket) {
      // The fingers are part of the racket, so that they never let go.
      ball(solid, Vector3(0, 0.268, 0), Vector3(0.026, 0.032, 0.03), skin);
      return solid;
    }
    ball(solid, Vector3(0, 0.295, 0), Vector3(0.018, 0.043, 0.034), skin);
    for (var i = 0; i < 4; i++) {
      final z = (i - 1.5) * 0.0165;
      final long = const [0.052, 0.064, 0.06, 0.046][i];
      solid.cord(
        [
          Vector3(0, 0.322, z),
          Vector3(0.006, 0.322 + long * 0.55, z * 1.15),
          Vector3(0.022, 0.322 + long, z * 1.1),
        ],
        0.0092,
        PartBuilder.darker(skin, i.isEven ? 0 : 0.05),
        endRadius: 0.0068,
        sides: sidesFor(5),
      );
    }
    solid.cord(
      [
        Vector3(0.006, 0.28, 0.027),
        Vector3(0.016, 0.306, 0.044),
        Vector3(0.024, 0.33, 0.044),
      ],
      0.0105,
      skin,
      endRadius: 0.0075,
      sides: sidesFor(5),
    );
    return solid;
  }
}
