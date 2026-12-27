import 'dart:math' as math;

import '../../../core/athlete_stats.dart';
import 'athlete.dart';
import 'court.dart';
import 'shuttle.dart';

/// Plays one side. [skill] runs from 0 (beginner) to 1 (champion).
class AiController {
  AiController({required this.side, required this.skill, math.Random? random})
    : _random = random ?? math.Random();

  final Side side;
  double skill;
  final math.Random _random;

  double _reaction = 0;
  double _targetX = 0;
  double _timeToContact = 0;
  bool _planned = false;
  bool _willMiss = false;
  bool _letItGo = false;
  bool _jumpSmash = false;
  double _serveDelay = 0;

  double _lerp(double weak, double strong) => weak + (strong - weak) * skill;

  AthleteStats get stats => AthleteStats(
    speed: _lerp(0.7, 1.02),
    power: _lerp(0.82, 1.08),
    control: _lerp(0.75, 1.4),
  );

  void onServeReady() {
    _serveDelay = 0.7 + _random.nextDouble() * 0.6;
  }

  /// Call whenever the opponent strikes the shuttle. [deception] from 0 to 1
  /// is how well a trick shot hid where it was going.
  void onOpponentHit(Shuttle shuttle, {double deception = 0}) {
    _planned = false;
    _reaction = _lerp(0.4, 0.09) * (0.8 + _random.nextDouble() * 0.4);
    _reaction += deception * _lerp(0.42, 0.24);
    final pressure = (shuttle.speed / 32).clamp(0.4, 1.5);
    _willMiss = _random.nextDouble() < _lerp(0.2, 0.09) * pressure;
  }

  void serve(PlayerCommand command, double dt) {
    command.move = 0;
    _serveDelay -= dt;
    if (_serveDelay > 0) return;
    // Better players mix in fast, flat serves.
    if (_random.nextDouble() < _lerp(0, 0.15)) {
      command.shot = ShotType.smash;
      return;
    }
    command.shot = _random.nextDouble() < 0.6 ? ShotType.clear : ShotType.drop;
  }

  void play({
    required PlayerCommand command,
    required Athlete me,
    required Athlete opponent,
    required Shuttle shuttle,
    required bool incoming,
    required double dt,
  }) {
    if (!incoming) {
      _moveTo(command, me, side.sign * Court.homeX);
      return;
    }
    if (_reaction > 0) {
      _reaction -= dt;
      command.move = 0;
      return;
    }
    if (!_planned) _plan(me, shuttle);
    _timeToContact -= dt;

    if (_letItGo) {
      command.move = 0;
      return;
    }
    _moveTo(command, me, _targetX);

    if (_jumpSmash && _timeToContact < 0.36 && !me.airborne) {
      command.jump = true;
      _jumpSmash = false;
    }
    if (_willMiss || !me.canSwing || !me.canReach(shuttle)) return;
    // Better players wait for the sweet spot; the swing window does the rest.
    if (me.sweetDistance(shuttle) < _lerp(1.0, 0.7) || shuttle.y < 0.9) {
      command.shot = _chooseShot(me, opponent, shuttle);
    }
  }

  void _plan(Athlete me, Shuttle shuttle) {
    _planned = true;
    _jumpSmash = false;
    final flight = Flight.of(shuttle);
    final overshoot = flight.landingX * side.sign - Court.halfLength;
    _letItGo = overshoot > _lerp(0.9, 0.15);

    final wantsJump = skill > 0.3 && _random.nextDouble() < _lerp(0, 0.6);
    final error = (_random.nextDouble() * 2 - 1) * _lerp(0.55, 0.08);
    final probe = shuttle.copy();
    const step = 1 / 60;
    for (double t = step; probe.y > 0.5 && t < 6; t += step) {
      probe.step(step);
      if (probe.x * side.sign < 0.3) continue;
      final high = probe.vy < 0 && probe.y < 3.1 && probe.y > 2.5;
      final normal = probe.y < 2.3;
      if (!(wantsJump && high) && !normal) continue;
      final stand = probe.x - side.facing * 0.4;
      if (me.timeToRun((stand - me.x).abs()) * 0.9 > t) continue;
      _targetX = stand + error;
      _timeToContact = t;
      _jumpSmash = high;
      return;
    }
    _targetX = flight.landingX - side.facing * 0.5;
    _timeToContact = flight.time;
  }

  ShotType _chooseShot(Athlete me, Athlete opponent, Shuttle shuttle) {
    final canSmash = shuttle.y >= Stroke.smashHeight;
    if (canSmash && _random.nextDouble() < _lerp(0.15, 0.7)) {
      return ShotType.smash;
    }
    if (_random.nextDouble() < _lerp(0, 0.12)) return ShotType.trick;
    // Drives a flat shuttle back, and takes the pace off a smash.
    final isFast = shuttle.speed > 11;
    if (!canSmash && shuttle.y > 1.2 && _random.nextDouble() < _lerp(0, 0.3)) {
      return ShotType.smash;
    }
    if (isFast && _random.nextDouble() < _lerp(0.1, 0.45)) return ShotType.drop;
    if (_random.nextDouble() < _lerp(0.1, 0.8)) {
      final opponentDepth = opponent.x * opponent.side.sign;
      if (opponentDepth > 3.6) return ShotType.drop;
      if (opponentDepth < 2.4) return ShotType.clear;
    }
    return _random.nextDouble() < 0.68 ? ShotType.clear : ShotType.drop;
  }

  void _moveTo(PlayerCommand command, Athlete me, double x) {
    final gap = x - me.x;
    command.move = gap.abs() < 0.06 ? 0 : me.moveTowards(gap);
  }
}
