import 'dart:math' as math;
import 'dart:ui';

import '../domain/athlete.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import 'athlete_pose.dart';

/// Turns what a player is doing in the match into body movement. It only
/// watches the match, so it can never change a result.
class AthleteAnimator {
  AthleteAnimator(this._engine, this.side);

  final MatchEngine _engine;
  final Side side;
  final AthletePose pose = AthletePose();

  static const double _strokeTime = 0.4;
  static const double _followTime = 0.14;
  static const double _splitTime = 0.24;
  static const double _landTime = 0.28;

  static const _highSpot = Offset(0.35, 2.2);
  static const _lowSpot = Offset(0.7, 0.95);
  static const _highBack = ArmPose(Offset(-0.16, 0.2), 218);
  static const _highThrough = ArmPose(Offset(0.36, -0.3), -62);
  static const _lowBack = ArmPose(Offset(-0.2, -0.3), -158);
  static const _lowThrough = ArmPose(Offset(0.34, 0.24), 96);
  static const _serveHold = ArmPose(Offset(-0.12, -0.42), -112);

  double _time = 0;
  double _gait = 0;
  double _strokeAge = double.infinity;
  Offset _contact = _highSpot;
  bool _isHigh = true;
  bool _wasSwinging = false;
  bool _wasAirborne = false;
  Side? _lastHitter;
  double _splitAge = double.infinity;
  double _landAge = double.infinity;
  double _lunge = 0;
  double _lastSpeed = 0;
  double _sinceSqueak = 0;

  /// True for the one update in which a foot came down.
  bool hasStepped = false;

  /// True for the one update in which a shoe slipped in a sudden stop.
  bool hasSqueaked = false;

  Athlete get _me => _engine.athlete(side);

  /// Measured from the player, with x pointing at the opponent.
  Offset _local(double x, double y) =>
      Offset((x - _me.x) * side.facing, y - _me.height);

  /// The racket met the shuttle at this point on the court.
  void strike(double x, double y) => _strikeAt(_local(x, y));

  void _strikeAt(Offset contact) {
    _contact = contact;
    _isHigh = contact.dy > 1.55;
    _strokeAge = 0;
    _wasSwinging = false;
  }

  void update(double dt) {
    final me = _me;
    _time += dt;
    _strokeAge += dt;
    _splitAge += dt;
    _landAge += dt;

    // A swing that ends without a hit still goes all the way through.
    final isSwinging = me.swing != null;
    if (_wasSwinging && !isSwinging && _strokeAge > _strokeTime) {
      _strikeAt(_isHigh ? _highSpot : _lowSpot);
    }
    _wasSwinging = isSwinging;
    if (_wasAirborne && !me.airborne) _landAge = 0;
    _wasAirborne = me.airborne;
    // Real players hop on the spot as the opponent hits, ready to go anywhere.
    if (_engine.lastHitter != _lastHitter) {
      _lastHitter = _engine.lastHitter;
      if (_lastHitter == side.opponent && !me.airborne) _splitAge = 0;
    }

    final shuttle = _local(_engine.shuttle.x, _engine.shuttle.y);
    if (isSwinging) {
      _isHigh = shuttle.dy > 1.55;
      _contact = shuttle;
    }
    _listenToFeet(me, dt);
    _moods(dt);
    _body(me, dt, isSwinging: isSwinging);
    _feet(me, dt);
    _arms(me, dt, shuttle, isSwinging: isSwinging);
    _look(shuttle, dt);
  }

  void _listenToFeet(Athlete me, double dt) {
    final braking = (_lastSpeed - me.vx) * _lastSpeed.sign / math.max(dt, 1e-3);
    _sinceSqueak += dt;
    hasSqueaked =
        !me.airborne &&
        _lastSpeed.abs() > 2.5 &&
        braking > 25 &&
        _sinceSqueak > 0.9;
    if (hasSqueaked) _sinceSqueak = 0;
    _lastSpeed = me.vx;
    hasStepped = _landAge == 0;
  }

  static double _ease(double dt, double rate) => 1 - math.exp(-dt * rate);
  static double _smooth(double t) => t * t * (3 - 2 * t);
  static double _mix(double a, double b, double t) => a + (b - a) * t;

  bool get _isStroking => _strokeAge < _strokeTime;
  bool get _isServing =>
      _engine.phase == MatchPhase.serving && _engine.server == side;

  void _moods(double dt) {
    final isOver =
        _engine.phase == MatchPhase.pointOver ||
        _engine.phase == MatchPhase.finished;
    final won = _engine.lastPointWinner == side;
    final ease = _ease(dt, 9);
    pose
      ..cheer += ((isOver && won ? 1 : 0) - pose.cheer) * ease
      ..sad += ((isOver && !won ? 1 : 0) - pose.sad) * ease;
  }

  /// 0 while drawn back, 1 at the hit.
  double _swingProgress(Offset shuttle) {
    final gap = (shuttle - (_isHigh ? _highSpot : _lowSpot)).distance;
    final secondsAway = gap / math.max(4, _engine.shuttle.speed);
    return _smooth(1 - ((secondsAway - 0.01) / 0.08).clamp(0.0, 1.0));
  }

  void _body(Athlete me, double dt, {required bool isSwinging}) {
    final speed = me.vx * side.facing;
    final effort = (speed / Athlete.runSpeed).clamp(-1.0, 1.0);
    final running = _smooth((speed.abs() / 1.4).clamp(0.0, 1.0));

    var lean = _mix(9, effort > 0 ? 16 : 1, effort.abs());
    var twist = -0.2;
    var lunge = 0.0;
    var shift = Offset.zero;
    if (isSwinging || _isStroking) {
      final away = _contact - const Offset(0.07, 1.38);
      final missing = (away.distance - 1.02).clamp(0.0, 0.6);
      final low = ((1.2 - _contact.dy) / 0.8).clamp(0.0, 1.0);
      shift = away / math.max(0.01, away.distance) * missing;
      if (!me.airborne) lunge = math.max(low * 0.75, missing / 0.55);
      if (isSwinging) {
        lean = _isHigh ? -11 : 12 + 14 * low;
        twist = _isHigh ? -1 : -0.7;
      } else {
        final through = (_strokeAge / _followTime).clamp(0.0, 1.0);
        lean = _isHigh ? _mix(8, 27, through) : _mix(16 + 14 * low, 6, through);
        twist = _mix(0.2, _isHigh ? 1 : 0.7, through);
      }
    }
    // Tired players bend forward and breathe hard between shots.
    final tired = (1 - me.stamina) * (1 - running);
    if (!isSwinging && !_isStroking) lean += 14 * tired;
    lean += 14 * pose.sad - 8 * pose.cheer;

    final quick = isSwinging || _isStroking ? 26.0 : 11.0;
    _lunge += (lunge - _lunge) * _ease(dt, quick);

    final landing = _landAge < _landTime
        ? math.sin(_landAge / _landTime * math.pi) * 0.17
        : 0.0;
    final split = _splitAge < _splitTime
        ? math.sin(_splitAge / _splitTime * math.pi * 2) * 0.05
        : 0.0;
    final bounce =
        math.sin(_time * 7) * (0.008 + 0.012 * tired) * (1 - running);
    final stride = math.cos(_gait * math.pi * 4) * 0.025 * running;
    final height = me.airborne
        ? 0.93
        : _mix(0.86, 0.91, running) -
              _lunge * 0.17 -
              landing +
              split +
              bounce +
              stride +
              0.05 * pose.cheer;
    final target = Offset(
      shift.dx * 0.9 + 0.1 * _lunge,
      height + shift.dy.clamp(-0.12, 0.08),
    );
    pose
      ..pelvis = Offset.lerp(pose.pelvis, target, _ease(dt, 30))!
      ..lean += (lean - pose.lean) * _ease(dt, quick)
      ..twist += (twist - pose.twist) * _ease(dt, quick)
      ..sway +=
          ((-effort - me.vy * 0.05).clamp(-1.0, 1.0) - pose.sway) *
          _ease(dt, 7);
  }

  void _feet(Athlete me, double dt) {
    final speed = me.vx * side.facing;
    final step = 0.34 + speed.abs() * 0.085;
    // One step is half a turn, which keeps a planted foot still on the floor.
    final before = (_gait * 2).floor();
    _gait = (_gait + speed * dt / (2 * step)) % 1;
    if (!me.airborne && speed.abs() > 1 && (_gait * 2).floor() != before) {
      hasStepped = true;
    }

    final FootPose near;
    final FootPose far;
    final double rate;
    if (me.airborne) {
      // The legs swap over as the racket comes through.
      final kick = _isStroking ? _smooth(math.min(1, _strokeAge / 0.16)) : 0.0;
      const tucked = FootPose(Offset(-0.38, 0.36), -65);
      const leading = FootPose(Offset(0.2, 0.17), -25);
      near = FootPose.lerp(leading, tucked, kick);
      far = FootPose.lerp(tucked, leading, kick);
      rate = 18;
    } else {
      final running = _smooth((speed.abs() / 1.4).clamp(0.0, 1.0));
      final hop = _splitAge < _splitTime
          ? math.max(0.0, math.sin(_splitAge / _splitTime * math.pi)) * 0.05
          : 0.0;
      FootPose place(FootPose stance, double phase, double reach) {
        final resting = FootPose(stance.ankle + Offset(0, hop), stance.pitch);
        final lunging = FootPose(
          Offset(reach, AthletePose.ankleHeight),
          reach > 0 ? 6 : -38,
        );
        return FootPose.lerp(
          FootPose.lerp(resting, _stride(phase % 1, step, speed), running),
          lunging,
          _lunge.clamp(0.0, 1.0),
        );
      }

      final hips = pose.pelvis.dx;
      near = place(AthletePose.stanceFront, _gait, hips + 0.52);
      far = place(AthletePose.stanceBack, _gait + 0.5, hips - 0.7);
      // Anything slower would drag a planted foot along with the body.
      rate = running > 0.9 && _landAge > 0.1 ? double.infinity : 28;
    }
    final ease = _ease(dt, rate);
    pose
      ..nearFoot = FootPose.lerp(pose.nearFoot, near, ease)
      ..farFoot = FootPose.lerp(pose.farFoot, far, ease);
  }

  /// The first half of [phase] is on the floor and the second is in the air.
  static FootPose _stride(double phase, double step, double speed) {
    if (phase < 0.5) {
      return FootPose(
        Offset(step * (0.5 - 2 * phase), AthletePose.ankleHeight),
        phase > 0.35 ? -(phase - 0.35) * 160 : 0,
      );
    }
    final t = (phase - 0.5) * 2;
    final lift = math.sin(t * math.pi);
    return FootPose(
      Offset(
        step * (_smooth(t) - 0.5),
        AthletePose.ankleHeight + lift * (0.07 + speed.abs() * 0.035),
      ),
      -24 * (1 - t) - 30 * lift * (1 - t),
    );
  }

  /// Puts the middle of the strings on [point], as far as the arm allows.
  ArmPose _reachFor(Offset point) {
    const racket = AthletePose.racketReach;
    final away = point - pose.racketShoulder;
    final distance = math.max(0.05, away.distance);
    var angle = math.atan2(away.dy, away.dx) * 180 / math.pi;
    if (_isHigh && angle < -90) angle += 360;
    if (!_isHigh && angle > 100) angle -= 360;
    if (distance >= AthletePose.armReach + racket) {
      return ArmPose(polar(angle, AthletePose.armReach), angle);
    }
    // The arm leads and the racket follows, with the wrist cocked between.
    final cock =
        math.acos((distance / (2 * racket)).clamp(0.0, 1.0)) * 180 / math.pi;
    angle -= cock * 0.5;
    var hand = away - polar(angle, racket);
    if (hand.distance > AthletePose.armReach) {
      hand = hand / hand.distance * AthletePose.armReach;
    }
    return ArmPose(hand, angle);
  }

  void _arms(
    Athlete me,
    double dt,
    Offset shuttle, {
    required bool isSwinging,
  }) {
    final speed = me.vx * side.facing;
    final pump =
        math.sin(_gait * math.pi * 2) *
        (speed.abs() / Athlete.runSpeed).clamp(0.0, 1.0);

    ArmPose racket;
    ArmPose off;
    double rate;
    if (isSwinging) {
      final back = _isHigh ? _highBack : _lowBack;
      final progress = _swingProgress(shuttle);
      racket = ArmPose.lerp(back, _reachFor(shuttle), progress);
      // The free hand points at a high shuttle, or balances a lunge.
      off = _isHigh
          ? ArmPose.lerp(
              const ArmPose(Offset(0.3, 0.42)),
              const ArmPose(Offset(0.16, -0.12)),
              progress,
            )
          : const ArmPose(Offset(-0.34, 0.1));
      rate = _mix(30, 90, progress);
    } else if (_isStroking) {
      final through = _isHigh ? _highThrough : _lowThrough;
      if (_strokeAge < _followTime) {
        final t = _strokeAge / _followTime;
        racket = ArmPose.lerp(
          _reachFor(_contact),
          through,
          1 - (1 - t) * (1 - t),
        );
        rate = double.infinity;
      } else {
        final t = (_strokeAge - _followTime) / (_strokeTime - _followTime);
        racket = ArmPose.lerp(through, AthletePose.ready, _smooth(t));
        rate = 40;
      }
      off = _isHigh
          ? const ArmPose(Offset(-0.14, -0.26))
          : const ArmPose(Offset(-0.36, 0.06));
    } else if (_isServing) {
      racket = _serveHold;
      // Holds the shuttle by its feathers until it is served.
      off = ArmPose(shuttle + const Offset(-0.02, 0.1) - pose.offShoulder);
      rate = 14;
    } else {
      racket = ArmPose(
        AthletePose.ready.hand + Offset(-pump * 0.08, pump * 0.03),
        AthletePose.ready.racket + pump * 6,
      );
      off = ArmPose(
        Offset.lerp(
          AthletePose.guard.hand,
          Offset(0.08 + pump * 0.3, -0.24 + pump.abs() * 0.08),
          (speed.abs() / 2).clamp(0.0, 1.0),
        )!,
      );
      rate = 12;
    }

    racket = ArmPose.lerp(
      racket,
      const ArmPose(Offset(-0.1, 0.5), 84),
      pose.cheer,
    );
    racket = ArmPose.lerp(
      racket,
      const ArmPose(Offset(0.1, -0.5), -64),
      pose.sad,
    );
    off = ArmPose.lerp(off, const ArmPose(Offset(0.36, 0.34)), pose.cheer);
    off = ArmPose.lerp(off, const ArmPose(Offset(0.06, -0.5)), pose.sad);

    pose
      ..racketArm = ArmPose.lerp(pose.racketArm, racket, _ease(dt, rate))
      ..offArm = ArmPose.lerp(pose.offArm, off, _ease(dt, 20))
      ..reachAcross +=
          ((_isServing ? 1 : 0) - pose.reachAcross) * _ease(dt, 14);

    final isFast = isSwinging || _strokeAge < _followTime * 1.4;
    final trail = pose.racketTrail;
    if (isFast) trail.add(pose.racketCenter);
    if (trail.isNotEmpty && (!isFast || trail.length > 7)) trail.removeAt(0);
  }

  void _look(Offset shuttle, double dt) {
    final away = shuttle - pose.onBody(0, AthletePose.headHeight);
    final angle =
        math.atan2(away.dy, math.max(0.4, away.dx.abs())) * 180 / math.pi;
    final target =
        angle.clamp(-32.0, 42.0) * 0.7 * (1 - pose.sad) - 24 * pose.sad;
    pose.gaze += (target - pose.gaze) * _ease(dt, 9);
  }
}
