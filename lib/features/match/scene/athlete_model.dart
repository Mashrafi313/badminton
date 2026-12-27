import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/character.dart';
import '../../../core/graphics_quality.dart';
import '../game/athlete_pose.dart';
import 'athlete/body_parts.dart';
import 'athlete/hair_parts.dart';
import 'athlete/head_parts.dart';
import 'athlete/racket_parts.dart';
import 'solid.dart';

/// A 3D body that takes the shape of an [AthletePose]. It is built facing +x
/// with the racket arm on the -z side, which makes everyone right handed.
class AthleteModel {
  /// Only a player who [canCheer] has a happy face too.
  AthleteModel(
    AthleteLook look,
    this._cloth,
    GraphicsProfile profile, {
    bool canCheer = true,
  }) {
    final face = HeadParts(look, profile);
    final body = BodyParts(look, profile);
    _head = _add(face.head(isHappy: false));
    _happyHead = canCheer ? _add(face.head(isHappy: true)) : null;
    _tail = _add(HairParts(look, profile).tail());
    _torso = _add(body.torso());
    _hips = _add(body.hips());
    for (var i = 0; i < 2; i++) {
      _thighs.add(_add(body.thigh()));
      _shins.add(_add(body.shin()));
      _shoes.add(_add(body.shoe()));
      _upperArms.add(_add(body.upperArm()));
      _forearms.add(_add(body.forearm(holdsRacket: i == 0)));
    }
    _racket = _add(RacketParts(look, profile).racket());
  }

  /// The racket swings in a flat plane this far to the side of the body.
  static const double racketSide = 0.2;

  static const double _shoulderWidth = 0.17;
  static const double _hipWidth = 0.085;
  static const double _stance = 0.13;

  final Material _cloth;
  final Node node = Node(name: 'athlete');
  final List<Node> _thighs = [];
  final List<Node> _shins = [];
  final List<Node> _shoes = [];
  final List<Node> _upperArms = [];
  final List<Node> _forearms = [];
  late final Node _head;
  late final Node? _happyHead;
  late final Node _tail;
  late final Node _torso;
  late final Node _hips;
  late final Node _racket;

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
    final isHappy = pose.cheer > 0.5 && _happyHead != null;
    _head
      ..visible = !isHappy
      ..localTransform = head;
    _happyHead
      ?..visible = isHappy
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
}
