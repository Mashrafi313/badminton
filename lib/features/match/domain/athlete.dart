import 'dart:math' as math;

import 'court.dart';
import 'shuttle.dart';

/// What makes one player or racket different from another. 1 is average.
class AthleteStats {
  const AthleteStats({this.speed = 1, this.power = 1, this.control = 1});

  final double speed;
  final double power;
  final double control;

  AthleteStats operator *(AthleteStats other) => AthleteStats(
    speed: speed * other.speed,
    power: power * other.power,
    control: control * other.control,
  );
}

/// Input for one player, written by touch, keyboard or AI.
class PlayerCommand {
  /// -1 is left and 1 is right on screen.
  double move = 0;
  bool jump = false;
  ShotType? shot;

  void clearPresses() {
    jump = false;
    shot = null;
  }
}

class Athlete {
  Athlete(this.side, this.stats) : x = side.sign * Court.homeX;

  static const double runSpeed = 5.4;
  static const double reach = 1.4;
  static const double swingWindow = 0.28;

  /// The hardest that shoes can push off or brake before they slip.
  static const double grip = 14;

  /// Lifts the body 66 cm, like a strong jump smash.
  static const double _jumpSpeed = 3.6;
  static const double _whiffRecovery = 0.22;

  final Side side;
  AthleteStats stats;

  double x;
  double vx = 0;
  double height = 0;
  double vy = 0;

  /// 1 is fresh and 0 is worn out. Tired players are slower and hit softer.
  double stamina = 1;

  double get topSpeed => runSpeed * stats.speed * (0.8 + 0.2 * stamina);
  double get strength => stats.power * (0.88 + 0.12 * stamina);

  /// Above zero uses energy up and below zero wins it back.
  void tire(double amount) => stamina = (stamina - amount).clamp(0.0, 1.0);

  /// Power gauge from 0 to 1; a full gauge turns the next smash super.
  double energy = 0;

  ShotType? swing;
  double swingAge = 0;
  double _swingLimit = swingWindow;
  double _recovery = 0;
  double _lastDistance = double.infinity;

  /// Seconds since the last contact, used to animate the follow-through.
  double sinceHit = 10;
  bool lastHitOverhead = true;

  bool get airborne => height > 0;
  bool get canSwing => swing == null && _recovery <= 0;

  void resetForServe(double targetX) {
    x = targetX;
    vx = 0;
    height = 0;
    vy = 0;
    swing = null;
    _recovery = 0;
  }

  void jump() {
    if (airborne) return;
    vy = _jumpSpeed;
    height = 0.001;
  }

  void startSwing(ShotType shot, {double window = swingWindow}) {
    if (!canSwing) return;
    swing = shot;
    swingAge = 0;
    _swingLimit = window;
    _lastDistance = double.infinity;
  }

  /// Shows a swing decided on another phone, until that phone ends it.
  void showSwing(ShotType shot) {
    swing = shot;
    swingAge = 0;
    _swingLimit = 1;
  }

  void finishSwing({required bool overhead}) {
    swing = null;
    sinceHit = 0;
    lastHitOverhead = overhead;
  }

  /// How hard to run to stop [gap] metres away without sliding past it.
  double moveTowards(double gap) {
    final speed = math.sqrt(2 * 0.7 * grip * gap.abs());
    return gap.sign * math.min(1, speed / topSpeed);
  }

  /// Seconds needed to run [distance] from standing still and stop there.
  double timeToRun(double distance) {
    final top = topSpeed;
    return distance < top * top / grip
        ? 2 * math.sqrt(distance / grip)
        : distance / top + top / grip;
  }

  void step(double dt, double move) {
    // Nothing to push against in the air, so a jump keeps its speed.
    if (!airborne) {
      final target = move.clamp(-1.0, 1.0) * topSpeed;
      vx += (target - vx).clamp(-grip * dt, grip * dt);
    }
    x += vx * dt;
    final depth = x * side.sign;
    if (depth < Court.playerMinX || depth > Court.playerMaxX) {
      x = side.sign * depth.clamp(Court.playerMinX, Court.playerMaxX);
      vx = 0;
    }

    if (airborne) {
      vy -= Shuttle.gravity * dt;
      height = math.max(0, height + vy * dt);
      if (height == 0) vy = 0;
    }

    sinceHit += dt;
    _recovery = math.max(0, _recovery - dt);
    if (swing != null) {
      swingAge += dt;
      if (swingAge > _swingLimit + 1e-9) {
        swing = null;
        _recovery = _whiffRecovery;
      }
    }
  }

  bool canReach(Shuttle s) {
    final dx = s.x - (x + side.facing * 0.25);
    final dy = s.y - (height + 1.4);
    return dx * dx + dy * dy <= reach * reach && s.x * side.sign > -0.1;
  }

  /// Distance to the nearer of the overhead and underhand sweet spots.
  double sweetDistance(Shuttle s) {
    double to(double forward, double up) {
      final dx = s.x - (x + side.facing * forward);
      final dy = s.y - (height + up);
      return math.sqrt(dx * dx + dy * dy);
    }

    return math.min(to(0.35, 2.2), to(0.7, 0.95));
  }

  double contactQuality(Shuttle s) =>
      (1 - (sweetDistance(s) - 0.25) / 0.95).clamp(0.0, 1.0);

  /// Waits for the best moment inside the swing, so early taps still feel fair.
  bool shouldConnect(Shuttle s, double dt) {
    if (swing == null) return false;
    if (!canReach(s)) {
      _lastDistance = double.infinity;
      return false;
    }
    final distance = sweetDistance(s);
    final leaving = distance > _lastDistance;
    _lastDistance = distance;
    return distance < 0.28 || leaving || swingAge + dt >= _swingLimit;
  }
}
