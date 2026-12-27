import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../../game/athlete_pose.dart';
import '../solid.dart';
import 'part_builder.dart';

/// The racket, with the fingers that hold it.
class RacketParts extends PartBuilder {
  RacketParts(super.look, super.profile);

  /// Built along y from the hand, with the strings facing x.
  Solid racket() {
    const center = AthletePose.racketReach;
    const halfLength = 0.165;
    const halfWidth = 0.13;
    const grip = Color(0xFF22252E);
    final solid = Solid();
    form(
      solid,
      const [
        Slice.round(-0.09, 0.018),
        Slice.round(-0.082, 0.0215),
        Slice.round(-0.06, 0.0185),
        Slice.round(0.09, 0.0165),
        Slice.round(0.112, 0.0125),
        Slice.round(0.135, 0.0078),
      ],
      grip,
      sides: 8,
    );
    // The turns of the grip tape.
    for (var i = 0; i < 6; i++) {
      final y = -0.05 + i * 0.026;
      band(
        solid,
        Slice.round(y, 0.0192),
        Slice.round(y + 0.005, 0.0186),
        const Color(0xFF3B404D),
        sides: 8,
      );
    }
    solid
      ..loft(
        const [Slice.round(0.11, 0.0072), Slice.round(0.32, 0.0068)],
        const Color(0xFF39424F),
        sides: sidesFor(6),
      )
      ..loft(
        const [
          Slice.round(0.3, 0.0075),
          Slice(0.327, 0.0085, 0.013),
          Slice(0.342, 0.0085, 0.024),
        ],
        look.racket,
        sides: sidesFor(8),
      )
      ..cord(
        [
          for (var i = 0; i < 36; i++)
            Vector3(
              0,
              center + math.sin(i / 36 * math.pi * 2) * halfLength,
              math.cos(i / 36 * math.pi * 2) * halfWidth,
            ),
        ],
        0.0102,
        look.racket,
        isLoop: true,
      );
    _strings(solid, center, halfLength, halfWidth);
    _fingers(solid);
    return solid;
  }

  void _strings(
    Solid solid,
    double center,
    double halfLength,
    double halfWidth,
  ) {
    const string = 0.0016;
    for (var i = -4; i <= 4; i++) {
      final share = i / 5;
      final reach = math.sqrt(1 - share * share);
      final z = share * halfWidth;
      final y = center + share * halfLength;
      solid
        ..box(
          Vector3(-string, center - reach * halfLength, z - string),
          Vector3(string, center + reach * halfLength, z + string),
          PartBuilder.white,
        )
        ..box(
          Vector3(-string, y - string, -reach * halfWidth),
          Vector3(string, y + string, reach * halfWidth),
          PartBuilder.white,
        );
    }
  }

  /// Four fingers and a thumb around the grip.
  void _fingers(Solid solid) {
    final skin = look.skin;
    for (var i = 0; i < 4; i++) {
      final y = -0.032 + i * 0.0205;
      solid.cord(
        [
          for (var k = 0; k <= 7; k++)
            () {
              final around = 0.4 + k / 7 * 4.6;
              return Vector3(
                math.cos(around) * 0.0275,
                y + k * 0.0012,
                math.sin(around) * 0.0275,
              );
            }(),
        ],
        0.0108,
        PartBuilder.darker(skin, i.isEven ? 0 : 0.06),
        endRadius: 0.0085,
        sides: sidesFor(5),
      );
    }
    solid.cord(
      [
        Vector3(0.02, -0.005, 0.022),
        Vector3(0.027, 0.03, 0.012),
        Vector3(0.02, 0.066, 0.006),
      ],
      0.0112,
      skin,
      endRadius: 0.0085,
      sides: sidesFor(5),
    );
  }
}
