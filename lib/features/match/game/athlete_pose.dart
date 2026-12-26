import 'dart:math' as math;
import 'dart:ui';

/// A point [length] away in the direction [degrees], where 90 is up.
Offset polar(double degrees, double length) {
  final r = degrees * math.pi / 180;
  return Offset(math.cos(r), math.sin(r)) * length;
}

/// Where a hand is, measured from its shoulder, and which way the racket
/// points. Angles run on past 180 so that swings turn the right way.
class ArmPose {
  const ArmPose(this.hand, [this.racket = 0]);

  final Offset hand;
  final double racket;

  static ArmPose lerp(ArmPose a, ArmPose b, double t) => ArmPose(
    Offset.lerp(a.hand, b.hand, t)!,
    a.racket + (b.racket - a.racket) * t,
  );
}

class FootPose {
  const FootPose(this.ankle, [this.pitch = 0]);

  final Offset ankle;

  /// Degrees. Below zero the toes point down.
  final double pitch;

  static FootPose lerp(FootPose a, FootPose b, double t) => FootPose(
    Offset.lerp(a.ankle, b.ankle, t)!,
    a.pitch + (b.pitch - a.pitch) * t,
  );
}

/// The position of every joint at one instant, in metres. The origin is on the
/// floor below the player, x points at the opponent and y points up.
class AthletePose {
  static const double thigh = 0.48;
  static const double shin = 0.46;
  static const double ankleHeight = 0.07;
  static const double upperArm = 0.29;
  static const double forearm = 0.27;
  static const double armReach = upperArm + forearm - 0.01;

  /// From the hand to the middle of the strings.
  static const double racketReach = 0.5;

  static const double _shoulderHeight = 0.5;
  static const double headHeight = 0.76;

  static const ready = ArmPose(Offset(0.34, -0.04), 62);
  static const guard = ArmPose(Offset(0.33, -0.02));
  static const stanceFront = FootPose(Offset(0.27, ankleHeight));
  static const stanceBack = FootPose(Offset(-0.27, ankleHeight), -8);

  Offset pelvis = const Offset(0, 0.88);

  /// Degrees the body tips towards the opponent.
  double lean = 9;

  /// -1 has the racket shoulder drawn back and 1 has it swung through.
  double twist = -0.2;

  /// Degrees the head looks up or down.
  double gaze = 0;
  FootPose nearFoot = stanceFront;
  FootPose farFoot = stanceBack;
  ArmPose racketArm = ready;
  ArmPose offArm = guard;

  /// How far loose cloth and hair trail behind, from -1 to 1.
  double sway = 0;
  double cheer = 0;
  double sad = 0;

  /// 1 while the free hand holds the shuttle in front of the racket.
  double reachAcross = 0;

  /// Recent positions of the strings during a swing, oldest first.
  final List<Offset> racketTrail = [];

  AthletePose copy() => AthletePose()
    ..pelvis = pelvis
    ..lean = lean
    ..twist = twist
    ..gaze = gaze
    ..nearFoot = nearFoot
    ..farFoot = farFoot
    ..racketArm = racketArm
    ..offArm = offArm
    ..sway = sway
    ..cheer = cheer
    ..sad = sad
    ..reachAcross = reachAcross
    ..racketTrail.addAll(racketTrail);

  static AthletePose lerp(AthletePose a, AthletePose b, double t) {
    double mix(double from, double to) => from + (to - from) * t;
    return AthletePose()
      ..pelvis = Offset.lerp(a.pelvis, b.pelvis, t)!
      ..lean = mix(a.lean, b.lean)
      ..twist = mix(a.twist, b.twist)
      ..gaze = mix(a.gaze, b.gaze)
      ..nearFoot = FootPose.lerp(a.nearFoot, b.nearFoot, t)
      ..farFoot = FootPose.lerp(a.farFoot, b.farFoot, t)
      ..racketArm = ArmPose.lerp(a.racketArm, b.racketArm, t)
      ..offArm = ArmPose.lerp(a.offArm, b.offArm, t)
      ..sway = mix(a.sway, b.sway)
      ..cheer = mix(a.cheer, b.cheer)
      ..sad = mix(a.sad, b.sad)
      ..reachAcross = mix(a.reachAcross, b.reachAcross)
      ..racketTrail.addAll(a.racketTrail);
  }

  /// A point on the body, given in metres along and up the spine.
  Offset onBody(double x, double y) {
    final r = lean * math.pi / 180;
    return pelvis +
        Offset(
          x * math.cos(r) + y * math.sin(r),
          y * math.cos(r) - x * math.sin(r),
        );
  }

  Offset get racketShoulder => onBody(0.02 + 0.09 * twist, _shoulderHeight);
  Offset get offShoulder => onBody(0.02 - 0.09 * twist, _shoulderHeight);
  Offset get racketHand => racketShoulder + racketArm.hand;
  Offset get racketCenter => racketHand + polar(racketArm.racket, racketReach);

  /// Standing ready and breathing, for menus.
  void breathe(double time) {
    final breath = math.sin(time * 3);
    pelvis = Offset(0, 0.89 + breath * 0.006);
    lean = 5 + breath * 0.6;
    racketArm = ArmPose(Offset(0.31, -0.13 + breath * 0.008), 52 + breath);
    offArm = ArmPose(Offset(0.16, -0.36 + breath * 0.006));
  }
}

/// Finds the elbow or knee between two joints. [bend] picks the side it sticks
/// out on.
Offset jointBetween(
  Offset from,
  Offset to,
  double first,
  double second, {
  required double bend,
}) {
  final gap = to - from;
  final distance = gap.distance.clamp(
    (first - second).abs() + 0.001,
    first + second - 0.001,
  );
  final along =
      (first * first - second * second + distance * distance) / (2 * distance);
  final out = math.sqrt(math.max(0, first * first - along * along));
  final direction = gap.distance < 1e-6
      ? const Offset(0, -1)
      : gap / gap.distance;
  return from +
      direction * along +
      Offset(-direction.dy, direction.dx) * out * bend;
}
