import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/character.dart';
import '../game/athlete_pose.dart';
import 'solid.dart';

/// A 3D body that takes the shape of an [AthletePose]. It is built facing +x
/// with the racket arm on the -z side, which makes everyone right handed.
class AthleteModel {
  AthleteModel(this.look, this._cloth) {
    _head = _add(_buildHead(isHappy: false));
    _happyHead = _add(_buildHead(isHappy: true));
    _tail = _add(_buildTail());
    _torso = _add(_buildTorso());
    _hips = _add(_buildHips());
    for (var i = 0; i < 2; i++) {
      _thighs.add(_add(_buildThigh()));
      _shins.add(_add(_buildShin()));
      _shoes.add(_add(_buildShoe()));
      _upperArms.add(_add(_buildUpperArm()));
      _forearms.add(_add(_buildForearm()));
    }
    _racket = _add(_buildRacket());
  }

  /// The racket swings in a flat plane this far to the side of the body.
  static const double racketSide = 0.2;

  static const double _shoulderWidth = 0.17;
  static const double _hipWidth = 0.085;
  static const double _stance = 0.13;

  static const _sockColor = Color(0xFFF7F8FA);
  static const _soleColor = Color(0xFF3A4454);
  static const _ink = Color(0xFF1B1B22);
  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);

  final AthleteLook look;
  final Material _cloth;
  final Node node = Node(name: 'athlete');
  final List<Node> _thighs = [];
  final List<Node> _shins = [];
  final List<Node> _shoes = [];
  final List<Node> _upperArms = [];
  final List<Node> _forearms = [];
  late final Node _head;
  late final Node _happyHead;
  late final Node _tail;
  late final Node _torso;
  late final Node _hips;
  late final Node _racket;

  static Color _darker(Color c, double by) => Color.lerp(c, _black, by)!;
  static Color _lighter(Color c, double by) => Color.lerp(c, _white, by)!;

  Node _add(Solid solid) {
    final part = solid.node(_cloth);
    node.add(part);
    return part;
  }

  /// Stands at [x] and turned by [turn] radians, where 0 faces +x.
  void place(double x, double height, double turn, {required double side}) {
    node.localTransform = Matrix4.translation(Vector3(x, height, side))
      ..rotateY(turn);
  }

  void apply(AthletePose pose) {
    final lean = -pose.lean * math.pi / 180;
    final twist = -math.asin((0.53 * pose.twist).clamp(-0.9, 0.9));
    final hips = Matrix4.translation(_at(pose.pelvis, 0))..rotateZ(lean);
    _hips.localTransform = hips.clone()..rotateY(twist * 0.35);
    _torso.localTransform = hips.clone()..rotateY(twist);

    final head =
        Matrix4.translation(_at(pose.onBody(0.03, AthletePose.headHeight), 0))
          ..rotateZ((pose.gaze - pose.lean * 0.35) * math.pi / 180)
          ..rotateY(twist * 0.25);
    final isHappy = pose.cheer > 0.5;
    _head
      ..visible = !isHappy
      ..localTransform = head;
    _happyHead
      ..visible = isHappy
      ..localTransform = head;
    _tail.localTransform = head.clone()
      ..translateByVector3(Vector3(-0.13, 0.1, 0))
      ..rotateZ(pose.sway * 0.45);

    _leg(0, pose.onBody(0.02, -0.02), pose.nearFoot, -1);
    _leg(1, pose.onBody(-0.02, -0.02), pose.farFoot, 1);

    final shoulder = _shoulderWidth * math.cos(twist);
    final hand = _at(pose.racketHand, -racketSide);
    _arm(0, _at(pose.racketShoulder, -shoulder), hand, -1);
    // A held shuttle hangs in front of the racket, so reach across to it.
    final offSide = 0.2 - 0.36 * pose.reachAcross;
    _arm(
      1,
      _at(pose.offShoulder, shoulder),
      _at(pose.offShoulder + pose.offArm.hand, offSide),
      1,
    );

    final angle = pose.racketArm.racket * math.pi / 180;
    final along = Vector3(math.cos(angle), math.sin(angle), 0);
    // Tilted a little, so the strings are seen from the side of the court.
    final front =
        Vector3(math.sin(angle), -math.cos(angle), 0) + Vector3(0, 0, -0.75);
    _racket.localTransform = spanning(hand, hand + along, 1, front: front);
  }

  static Vector3 _at(Offset point, double side) =>
      Vector3(point.dx, point.dy, side);

  void _leg(int i, Offset hip, FootPose foot, double side) {
    final knee = jointBetween(
      hip,
      foot.ankle,
      AthletePose.thigh,
      AthletePose.shin,
      bend: 1,
    );
    final from = _at(hip, side * _hipWidth);
    final bend = _at(knee, side * (_hipWidth + _stance) / 2);
    final to = _at(foot.ankle, side * _stance);
    final front = Vector3(1, 0.2, 0);
    _thighs[i].localTransform = spanning(
      from,
      bend,
      AthletePose.thigh,
      front: front,
    );
    _shins[i].localTransform = spanning(
      bend,
      to,
      AthletePose.shin,
      front: front,
    );
    _shoes[i].localTransform = Matrix4.translation(to)
      ..rotateY(side * -0.12)
      ..rotateZ(foot.pitch * math.pi / 180);
  }

  void _arm(int i, Vector3 shoulder, Vector3 hand, double side) {
    final elbow = jointBetween(
      Offset(shoulder.x, shoulder.y),
      Offset(hand.x, hand.y),
      AthletePose.upperArm,
      AthletePose.forearm,
      bend: -1,
    );
    final bend = _at(elbow, (shoulder.z + hand.z) / 2 + side * 0.04);
    final front = Vector3(0, 0.3, side);
    _upperArms[i].localTransform = spanning(
      shoulder,
      bend,
      AthletePose.upperArm,
      front: front,
    );
    _forearms[i].localTransform = spanning(
      bend,
      hand,
      AthletePose.forearm,
      front: front,
    );
  }

  Solid _buildTorso() => Solid()
    ..loft(const [
      Slice.round(0.48, 0.055, x: 0.005),
      Slice.round(0.56, 0.05, x: 0.012),
      Slice.round(0.66, 0.05, x: 0.028),
    ], _darker(look.skin, 0.08))
    ..loft(
      const [
        Slice(-0.05, 0.133, 0.175),
        Slice(0.05, 0.124, 0.164),
        Slice(0.16, 0.112, 0.15),
        Slice(0.28, 0.126, 0.172),
        Slice(0.38, 0.128, 0.188),
        Slice(0.45, 0.112, 0.18),
        Slice(0.5, 0.085, 0.135),
        Slice(0.535, 0.06, 0.075),
      ],
      look.shirt,
      sides: 18,
    )
    ..loft(
      const [Slice(0.27, 0.1275, 0.1735), Slice(0.32, 0.1305, 0.181)],
      _lighter(look.shirt, 0.55),
      sides: 18,
      isClosed: false,
    )
    ..loft(
      const [Slice(0.515, 0.076, 0.098), Slice(0.548, 0.06, 0.068)],
      _lighter(look.shirt, 0.45),
      isClosed: false,
    );

  Solid _buildHips() => Solid()
    ..loft(
      const [
        Slice(-0.12, 0.07, 0.1),
        Slice(-0.08, 0.118, 0.155),
        Slice(-0.03, 0.12, 0.16),
        Slice(0.02, 0.1, 0.136),
      ],
      look.shorts,
      sides: 16,
    );

  Solid _buildThigh() => Solid()
    ..loft(const [
      Slice.round(0, 0.08),
      Slice.round(0.2, 0.076),
      Slice.round(0.4, 0.056),
      Slice.round(0.48, 0.055, x: 0.006),
      Slice.round(0.52, 0.036),
    ], look.skin)
    ..loft(
      const [
        Slice.round(-0.03, 0.085),
        Slice.round(0.04, 0.1),
        Slice.round(0.3, 0.108),
      ],
      look.shorts,
      sides: 14,
    )
    ..loft(
      const [Slice.round(0.275, 0.109), Slice.round(0.302, 0.1105)],
      _lighter(look.shorts, 0.35),
      sides: 14,
      isClosed: false,
    );

  Solid _buildShin() => Solid()
    ..loft(const [
      Slice.round(-0.03, 0.04),
      Slice.round(0.02, 0.052),
      Slice.round(0.13, 0.06, x: -0.014),
      Slice.round(0.28, 0.044, x: -0.006),
      Slice.round(0.42, 0.034),
    ], look.skin)
    ..loft(const [
      Slice.round(0.31, 0.046),
      Slice.round(0.36, 0.043),
      Slice.round(0.46, 0.042),
    ], _sockColor);

  Solid _buildShoe() => Solid()
    ..ball(Vector3(0.055, -0.033, 0), Vector3(0.125, 0.04, 0.046), look.shoes)
    ..ball(Vector3(-0.025, -0.008, 0), Vector3(0.058, 0.052, 0.045), look.shoes)
    ..ball(Vector3(0.055, -0.024, 0), Vector3(0.045, 0.038, 0.05), look.shirt)
    ..loft(
      [
        const Slice(-0.068, 0.132, 0.045, x: 0.05),
        const Slice(-0.045, 0.136, 0.049, x: 0.05),
      ],
      _soleColor,
      sides: 14,
    );

  Solid _buildUpperArm() => Solid()
    ..loft(const [
      Slice.round(0, 0.05),
      Slice.round(0.14, 0.046),
      Slice.round(0.29, 0.037),
      Slice.round(0.315, 0.024),
    ], look.skin)
    ..loft(const [
      Slice.round(-0.055, 0.03),
      Slice.round(-0.03, 0.058),
      Slice.round(0.02, 0.068),
      Slice.round(0.17, 0.066),
    ], look.shirt);

  Solid _buildForearm() => Solid()
    ..loft(const [
      Slice.round(-0.02, 0.028),
      Slice.round(0.05, 0.041),
      Slice.round(0.18, 0.031),
      Slice.round(0.25, 0.025),
    ], look.skin)
    ..ball(Vector3(0, 0.275, 0), Vector3(0.034, 0.046, 0.04), look.skin)
    ..loft(const [
      Slice.round(0.195, 0.033),
      Slice.round(0.235, 0.031),
    ], _lighter(look.shirt, 0.55));

  Solid _buildHead({required bool isHappy}) {
    final skin = look.skin;
    final solid = Solid()
      ..loft(
        const [
          Slice(-0.172, 0.045, 0.04, x: 0.055),
          Slice(-0.15, 0.078, 0.066, x: 0.045),
          Slice(-0.1, 0.112, 0.094, x: 0.022),
          Slice(-0.03, 0.137, 0.116, x: 0.004),
          Slice(0.05, 0.143, 0.123),
          Slice(0.12, 0.126, 0.11),
          Slice(0.165, 0.085, 0.076),
        ],
        skin,
        sides: 18,
      )
      ..ball(
        Vector3(0.143, -0.035, 0),
        Vector3(0.026, 0.03, 0.02),
        _lighter(skin, 0.06),
        sides: 8,
        rows: 5,
      );
    for (final side in const [-1.0, 1.0]) {
      solid
        ..ball(
          Vector3(-0.012, -0.012, side * 0.12),
          Vector3(0.026, 0.038, 0.016),
          _darker(skin, 0.06),
          sides: 8,
          rows: 5,
        )
        ..box(
          Vector3(0.118, 0.05, side * 0.052 - 0.026),
          Vector3(0.141, 0.062, side * 0.052 + 0.026),
          _darker(look.hair, 0.1),
        );
      if (isHappy) {
        solid.box(
          Vector3(0.12, 0.006, side * 0.05 - 0.02),
          Vector3(0.138, 0.016, side * 0.05 + 0.02),
          _ink,
        );
      } else {
        solid
          ..ball(
            Vector3(0.122, 0.012, side * 0.05),
            Vector3(0.018, 0.021, 0.025),
            _white,
            sides: 10,
            rows: 6,
          )
          ..ball(
            Vector3(0.134, 0.013, side * 0.049),
            Vector3(0.0095, 0.0145, 0.014),
            _ink,
            sides: 8,
            rows: 5,
          );
      }
    }
    solid.ball(
      Vector3(0.112, isHappy ? -0.098 : -0.102, 0),
      Vector3(0.024, isHappy ? 0.022 : 0.007, isHappy ? 0.042 : 0.034),
      isHappy ? const Color(0xFF7A2F2F) : _darker(skin, 0.4),
      sides: 10,
      rows: 5,
    );
    _addHair(solid);
    solid.loft(
      const [
        Slice(0.064, 0.155, 0.134, x: -0.006),
        Slice(0.097, 0.152, 0.132, x: -0.008),
      ],
      look.shirt,
      sides: 18,
    );
    return solid;
  }

  void _addHair(Solid solid) {
    final isShaved = look.hairStyle == HairStyle.bald;
    final color = isShaved ? Color.lerp(look.skin, look.hair, 0.3)! : look.hair;
    final thickness = isShaved ? 0.975 : 1.0;
    solid.loft(
      [
        for (final s in const [
          Slice(-0.11, 0.07, 0.08, x: -0.062),
          Slice(-0.06, 0.1, 0.116, x: -0.056),
          Slice(0.04, 0.112, 0.13, x: -0.046),
          Slice(0.075, 0.15, 0.131, x: -0.008),
          Slice(0.13, 0.139, 0.123, x: -0.01),
          Slice(0.175, 0.108, 0.097, x: -0.012),
          Slice(0.205, 0.06, 0.055, x: -0.014),
        ])
          Slice(s.y * thickness, s.rx * thickness, s.rz * thickness, x: s.x),
      ],
      color,
      sides: 18,
    );
    if (look.hairStyle != HairStyle.spiky) return;
    for (var ring = 0; ring < 3; ring++) {
      final count = [1, 6, 9][ring];
      for (var i = 0; i < count; i++) {
        final around = i / count * math.pi * 2 + ring;
        final tip = Vector3(
          math.sin(ring * 0.55) * math.cos(around),
          math.cos(ring * 0.55),
          math.sin(ring * 0.55) * math.sin(around),
        );
        final root = Vector3(-0.012, 0.05, 0) + tip * 0.11;
        solid.cord(
          [root, root + tip * 0.115],
          0.038,
          color,
          endRadius: 0.002,
          sides: 5,
        );
      }
    }
  }

  /// Hair that hangs loose. It starts at the back of the head and swings.
  Solid _buildTail() {
    final color = _darker(look.hair, 0.1);
    final solid = Solid();
    switch (look.hairStyle) {
      case HairStyle.ponytail:
        solid
          ..ball(Vector3(-0.03, 0, 0), Vector3(0.032, 0.032, 0.032), look.shirt)
          ..loft(const [
            Slice.round(-0.36, 0.008, x: -0.09),
            Slice.round(-0.27, 0.036, x: -0.115),
            Slice.round(-0.14, 0.05, x: -0.11),
            Slice.round(-0.03, 0.042, x: -0.075),
            Slice.round(0.02, 0.02, x: -0.05),
          ], color);
      case HairStyle.long:
        solid.loft(
          const [
            Slice(-0.45, 0.025, 0.07, x: -0.03),
            Slice(-0.36, 0.048, 0.115, x: -0.03),
            Slice(-0.2, 0.06, 0.128, x: -0.01),
            Slice(-0.05, 0.05, 0.12, x: 0.02),
            Slice(0.02, 0.03, 0.08, x: 0.03),
          ],
          color,
          sides: 14,
        );
      case HairStyle.bun:
        solid.ball(Vector3(-0.035, 0.05, 0), Vector3.all(0.07), color);
      case HairStyle.short || HairStyle.spiky || HairStyle.bald:
        // Hidden inside the head, so that every style has the same parts.
        solid.ball(Vector3(0.13, -0.08, 0), Vector3.all(0.01), color, sides: 3);
    }
    return solid;
  }

  /// Built along y from the hand, with the strings facing x.
  Solid _buildRacket() {
    const center = AthletePose.racketReach;
    const halfLength = 0.165;
    const halfWidth = 0.13;
    final solid = Solid()
      ..loft(
        const [
          Slice.round(-0.08, 0.019),
          Slice.round(0.1, 0.016),
          Slice.round(0.12, 0.009),
        ],
        const Color(0xFF22252E),
        sides: 8,
      )
      ..loft(
        const [Slice.round(0.11, 0.0075), Slice.round(0.345, 0.0075)],
        const Color(0xFF39424F),
        sides: 6,
      )
      ..cord(
        [
          for (var i = 0; i < 28; i++)
            Vector3(
              0,
              center + math.sin(i / 28 * math.pi * 2) * halfLength,
              math.cos(i / 28 * math.pi * 2) * halfWidth,
            ),
        ],
        0.0105,
        look.racket,
        isLoop: true,
      );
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
          _white,
        )
        ..box(
          Vector3(-string, y - string, -reach * halfWidth),
          Vector3(string, y + string, reach * halfWidth),
          _white,
        );
    }
    return solid;
  }
}
