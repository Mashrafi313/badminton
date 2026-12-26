import 'dart:math';

import 'package:badminton/features/match/domain/ai_controller.dart';
import 'package:badminton/features/match/domain/athlete.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/domain/match_event.dart';
import 'package:badminton/features/match/game/athlete_animator.dart';
import 'package:badminton/features/match/game/athlete_pose.dart';
import 'package:flutter_test/flutter_test.dart';

const _dt = 1 / 60;

void main() {
  test('the racket meets the shuttle wherever it is hit', () {
    for (final contact in const [
      Offset(0.35, 2.2),
      Offset(0.7, 0.95),
      Offset(1.2, 0.6),
      Offset(0.9, 1.9),
      Offset(-0.4, 2.2),
      Offset(0.2, 2.5),
      Offset(0.8, 1.4),
    ]) {
      final engine = MatchEngine(pointsToWin: 7);
      final me = engine.left;
      final animator = AthleteAnimator(engine, Side.left);
      engine.shuttle
        ..x = me.x + contact.dx
        ..y = contact.dy
        ..vx = 0
        ..vy = 0;
      me.startSwing(ShotType.clear);
      for (var i = 0; i < 12; i++) {
        animator.update(_dt);
      }
      me.finishSwing(overhead: true);
      animator
        ..strike(engine.shuttle.x, engine.shuttle.y)
        ..update(0.0001);
      final miss = (animator.pose.racketCenter - contact).distance;
      expect(miss, lessThan(0.17), reason: '$contact missed by $miss');
    }
  });

  test('a planted foot does not slide while running', () {
    for (final direction in const [-1.0, 1.0]) {
      final engine = MatchEngine(pointsToWin: 7);
      final me = engine.left..x = direction > 0 ? -6 : -1;
      final animator = AthleteAnimator(engine, Side.left);
      double? planted;
      var checked = 0;
      for (var i = 0; i < 50; i++) {
        me.step(_dt, direction);
        animator.update(_dt);
        final foot = animator.pose.nearFoot.ankle;
        if (i > 15 && (foot.dy - AthletePose.ankleHeight).abs() < 1e-6) {
          final x = me.x + foot.dx;
          if (planted != null) {
            expect(x, closeTo(planted, 0.02));
            checked++;
          }
          planted = x;
        } else {
          planted = null;
        }
      }
      expect(checked, greaterThan(5));
    }
  });

  test('joints stay believable through a whole match', () {
    final engine = MatchEngine(
      pointsToWin: 7,
      leftAi: AiController(side: Side.left, skill: 0.8, random: Random(2)),
      rightAi: AiController(side: Side.right, skill: 0.8, random: Random(3)),
      random: Random(4),
    );
    final animators = {
      for (final side in Side.values) side: AthleteAnimator(engine, side),
    };
    var hits = 0;
    for (var i = 0; i < 60 * 90; i++) {
      engine.update(_dt);
      for (final event in engine.takeEvents()) {
        if (event is HitEvent) {
          hits++;
          animators[event.side]!.strike(event.x, event.y);
        }
      }
      for (final MapEntry(key: side, value: animator) in animators.entries) {
        final before = animator.pose.pelvis;
        animator.update(_dt);
        final pose = animator.pose;
        final Athlete me = engine.athlete(side);
        expect((pose.pelvis - before).distance, lessThan(0.3));
        expect(pose.pelvis.dy, inInclusiveRange(0.5, 1.1));
        expect(
          pose.racketArm.hand.distance,
          lessThan(AthletePose.armReach + 0.02),
        );
        for (final foot in [pose.nearFoot, pose.farFoot]) {
          expect(foot.ankle.dy, greaterThan(0));
          final leg = (foot.ankle - pose.pelvis).distance;
          expect(leg, lessThan(1.06), reason: 'leg $leg at ${me.vx}');
        }
      }
    }
    expect(hits, greaterThan(20));
  });
}
