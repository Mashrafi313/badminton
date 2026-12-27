import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../../../../core/character.dart';
import '../solid.dart';
import 'part_builder.dart';

/// Hair in every style, built around the middle of the head.
class HairParts extends PartBuilder {
  HairParts(super.look, super.profile);

  void cover(Solid solid) {
    final isShaved = look.hairStyle == HairStyle.bald;
    final color = isShaved ? Color.lerp(look.skin, look.hair, 0.3)! : look.hair;
    final size = isShaved ? 0.965 : 1.0;
    form(
      solid,
      [
        for (final s in const [
          Slice(-0.12, 0.05, 0.062, x: -0.066),
          Slice(-0.1, 0.078, 0.093, x: -0.062),
          Slice(-0.05, 0.102, 0.118, x: -0.056),
          Slice(0.03, 0.114, 0.13, x: -0.044),
          Slice(0.075, 0.149, 0.131, x: -0.008),
          Slice(0.13, 0.142, 0.127, x: -0.01),
          Slice(0.175, 0.112, 0.102, x: -0.012),
          Slice(0.205, 0.062, 0.057, x: -0.014),
          Slice(0.214, 0.015, 0.014, x: -0.014),
        ])
          Slice(s.y * size, s.rx * size, s.rz * size, x: s.x),
      ],
      PartBuilder.darker(color, isShaved ? 0 : 0.15),
      sides: 20,
    );
    switch (look.hairStyle) {
      case HairStyle.bald:
        return;
      case HairStyle.spiky:
        _spikes(solid);
      case HairStyle.short:
        _combed(solid, lift: 0.02, isParted: true);
      case HairStyle.ponytail || HairStyle.bun || HairStyle.long:
        _combed(solid, lift: 0.004, isParted: false);
    }
  }

  Color _strand(int i) => switch (i % 3) {
    0 => look.hair,
    1 => PartBuilder.lighter(look.hair, 0.09),
    _ => PartBuilder.darker(look.hair, 0.14),
  };

  /// Locks that run from the forehead over the head to the back. [lift] is
  /// how far they stand up at the front.
  void _combed(Solid solid, {required double lift, required bool isParted}) {
    final count = 7 + curve * 4;
    final steps = 3 + curve * 2;
    for (var i = 0; i < count; i++) {
      final across = (i / (count - 1) * 2 - 1) * 1.2;
      final points = <Vector3>[];
      for (var k = 0; k <= steps; k++) {
        final t = k / steps;
        final over = 0.2 + t * 2.74;
        // A side parting makes the front fall to one side.
        final side = across + (isParted ? 0.3 * (1 - t) * (1 - t) : 0);
        final raised = 1 + lift * 6 * math.pow(1 - t, 3);
        points.add(
          Vector3(
            -0.01 + math.cos(over) * 0.144 * math.cos(side) * raised,
            0.084 + math.sin(over) * 0.128 * math.cos(side) * raised,
            math.sin(side) * 0.13,
          ),
        );
      }
      solid.cord(
        points,
        0.24 / count,
        _strand(i),
        endRadius: 0.13 / count,
        sides: sidesFor(5),
      );
    }
  }

  void _spikes(Solid solid) {
    for (var ring = 0; ring < 4; ring++) {
      final count = const [1, 6, 11, 14][ring];
      for (var i = 0; i < count; i++) {
        final around = i / count * math.pi * 2 + ring * 0.7;
        final tilt = ring * 0.4;
        final out = Vector3(
          math.sin(tilt) * math.cos(around),
          math.cos(tilt),
          math.sin(tilt) * math.sin(around),
        );
        final root = Vector3(-0.012, 0.075, 0) + out * 0.105;
        final long = 0.085 + (i * 7 % 5) * 0.007;
        solid.cord(
          [
            root,
            root + out * (long * 0.55),
            // The tips bend up and to the front.
            root + out * long + Vector3(0.016, 0.014, 0),
          ],
          0.027,
          _strand(i + ring),
          endRadius: 0.0015,
          sides: sidesFor(5),
        );
      }
    }
  }

  /// Hair that hangs loose. It starts at the back of the head and swings.
  Solid tail() {
    final color = PartBuilder.darker(look.hair, 0.1);
    final solid = Solid();
    switch (look.hairStyle) {
      case HairStyle.ponytail:
        ball(
          solid,
          Vector3(-0.03, 0, 0),
          Vector3(0.03, 0.03, 0.03),
          look.shirt,
        );
        form(solid, const [
          Slice.round(-0.37, 0.004, x: -0.075),
          Slice.round(-0.3, 0.028, x: -0.1),
          Slice.round(-0.16, 0.048, x: -0.112),
          Slice.round(-0.05, 0.044, x: -0.085),
          Slice.round(0.01, 0.028, x: -0.056),
          Slice.round(0.025, 0.008, x: -0.045),
        ], color);
        for (var i = 0; i < 7; i++) {
          final z = (i - 3) * 0.013;
          solid.cord(
            [
              Vector3(-0.05, 0.01, z * 0.6),
              Vector3(-0.125, -0.07, z * 1.7),
              Vector3(-0.148 + z.abs() * 0.5, -0.17, z * 2),
              Vector3(-0.118, -0.29, z * 1.3),
              Vector3(-0.08, -0.385, z * 0.5),
            ],
            0.012,
            _strand(i),
            endRadius: 0.002,
            sides: sidesFor(5),
          );
        }
      case HairStyle.long:
        form(
          solid,
          const [
            Slice(-0.46, 0.012, 0.05, x: -0.03),
            Slice(-0.38, 0.042, 0.108, x: -0.03),
            Slice(-0.2, 0.056, 0.124, x: -0.01),
            Slice(-0.05, 0.048, 0.118, x: 0.02),
            Slice(0.02, 0.028, 0.08, x: 0.03),
          ],
          color,
          sides: 16,
        );
        for (var i = 0; i < 11; i++) {
          final z = (i - 5) / 5;
          final back = math.sqrt(1.05 - z * z * 0.9);
          solid.cord(
            [
              Vector3(0.02 - 0.04 * back, 0.02, z * 0.09),
              Vector3(0.012 - 0.055 * back, -0.1, z * 0.118),
              Vector3(-0.012 - 0.056 * back, -0.23, z * 0.12),
              Vector3(-0.032 - 0.036 * back, -0.38, z * 0.102),
              Vector3(-0.032, -0.47 - (i % 3) * 0.014, z * 0.075),
            ],
            0.0165,
            _strand(i),
            endRadius: 0.004,
            sides: sidesFor(5),
          );
        }
      case HairStyle.bun:
        ball(solid, Vector3(-0.035, 0.05, 0), Vector3.all(0.064), color);
        for (var i = 0; i < 6; i++) {
          final turn = i / 6 * math.pi;
          solid.cord(
            [
              for (var k = 0; k < 12; k++)
                () {
                  final a = k / 12 * math.pi * 2;
                  return Vector3(-0.035, 0.05, 0) +
                      Vector3(
                            math.cos(a) * math.cos(turn),
                            math.sin(a),
                            math.cos(a) * math.sin(turn),
                          ) *
                          0.06;
                }(),
            ],
            0.0125,
            _strand(i),
            isLoop: true,
            sides: sidesFor(5),
          );
        }
        ball(
          solid,
          Vector3(0.012, 0.022, 0),
          Vector3(0.022, 0.04, 0.042),
          look.shirt,
        );
      case HairStyle.short || HairStyle.spiky || HairStyle.bald:
        // Hidden inside the head, so that every style has the same parts.
        solid.ball(Vector3(0.13, -0.08, 0), Vector3.all(0.01), color, sides: 3);
    }
    return solid;
  }
}
