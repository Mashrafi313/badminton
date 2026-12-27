import 'dart:math';

import 'package:badminton/core/athlete_stats.dart';
import 'package:badminton/features/match/domain/athlete.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/domain/match_event.dart';
import 'package:badminton/features/match/domain/score.dart';
import 'package:badminton/features/match/domain/shot_planner.dart';
import 'package:badminton/features/match/domain/shuttle.dart';
import 'package:flutter_test/flutter_test.dart';

Score _score(int left, int right, {int target = 11}) => Score(target: target)
  ..left = left
  ..right = right;

List<MatchEvent> _run(MatchEngine engine, double seconds) {
  final events = <MatchEvent>[];
  for (double t = 0; t < seconds; t += 1 / 60) {
    engine.update(1 / 60);
    events.addAll(engine.takeEvents());
  }
  return events;
}

void main() {
  group('Score', () {
    test('needs a two point lead', () {
      expect(_score(11, 9).isOver, isTrue);
      expect(_score(11, 10).isOver, isFalse);
      expect(_score(12, 10).isOver, isTrue);
    });

    test('stops at the cap', () {
      expect(_score(15, 14).isOver, isTrue);
      expect(_score(30, 29, target: 21).isOver, isTrue);
    });

    test('knows match point', () {
      expect(_score(10, 9).isMatchPoint(Side.left), isTrue);
      expect(_score(10, 9).isMatchPoint(Side.right), isFalse);
      expect(_score(10, 10).isMatchPoint(Side.left), isFalse);
      expect(_score(14, 14).isMatchPoint(Side.right), isTrue);
    });
  });

  group('ShotPlanner', () {
    final planner = ShotPlanner(Random(1));

    test('well timed shots clear the net and land in from anywhere', () {
      for (final side in Side.values) {
        for (final shot in ShotType.values) {
          for (double depth = 0.6; depth <= 6; depth += 0.6) {
            for (double y = 0.4; y <= 3.6; y += 0.4) {
              final launch = planner.plan(
                shot: shot,
                side: side,
                x: side.sign * depth,
                y: y,
                quality: 1,
              );
              final flight = Flight.of(launch);
              final where = '$side $shot from $depth,$y';
              expect(flight.clearsNet(0), isTrue, reason: where);
              expect(
                flight.apex,
                lessThan(Court.ceiling + 0.05),
                reason: where,
              );
              expect(
                flight.landingX * side.facing,
                inInclusiveRange(0.3, Court.halfLength),
                reason: where,
              );
            }
          }
        }
      }
    });

    test('a drop lands shorter than a clear, a smash arrives sooner', () {
      Flight fly(ShotType shot) => Flight.of(
        planner.plan(shot: shot, side: Side.left, x: -3, y: 2.9, quality: 1),
      );
      expect(
        fly(ShotType.drop).landingX,
        lessThan(fly(ShotType.clear).landingX - 1.5),
      );
      expect(
        fly(ShotType.smash).time,
        lessThan(fly(ShotType.clear).time * 0.6),
      );
    });
  });

  group('MatchEngine', () {
    test('waits for the human to serve', () {
      final engine = MatchEngine(random: Random(1));
      _run(engine, 5);
      expect(engine.phase, MatchPhase.serving);
    });

    test('an unreturned serve scores and the winner keeps serving', () {
      final engine = MatchEngine(random: Random(1));
      engine.rightCommand.move = 1;
      engine.leftCommand.shot = ShotType.drop;
      final events = _run(engine, 5);
      final point = events.whereType<PointEvent>().single;
      expect(point.winner, Side.left);
      expect(point.reason, PointReason.winner);
      expect(engine.score.left, 1);
      expect(engine.phase, MatchPhase.serving);
      expect(engine.server, Side.left);
    });

    test('a shuttle below the tape is stopped and costs the point', () {
      final engine = MatchEngine(random: Random(1))
        ..phase = MatchPhase.rally
        ..lastHitter = Side.left;
      engine.shuttle
        ..x = -1
        ..y = 1
        ..vx = 12
        ..vy = 0;
      final events = _run(engine, 1);
      expect(events.whereType<NetEvent>(), isNotEmpty);
      final point = events.whereType<PointEvent>().single;
      expect(point.reason, PointReason.net);
      expect(engine.score.right, 1);
    });

    test('a shuttle past the baseline is out', () {
      final engine = MatchEngine(random: Random(1))
        ..phase = MatchPhase.rally
        ..lastHitter = Side.left;
      engine.shuttle
        ..x = 5
        ..y = 1.5
        ..vx = 8
        ..vy = 1;
      final point = _run(engine, 1.4).whereType<PointEvent>().single;
      expect(point.reason, PointReason.out);
      expect(point.winner, Side.right);
    });

    test('a full power gauge is spent on a super smash', () {
      final engine = MatchEngine(random: Random(1))
        ..phase = MatchPhase.rally
        ..lastHitter = Side.right;
      engine.left
        ..x = -3
        ..energy = 1;
      engine.shuttle
        ..x = -2.6
        ..y = 2.5
        ..vx = 0
        ..vy = -1;
      engine.leftCommand.shot = ShotType.smash;
      final hit = _run(engine, 0.3).whereType<HitEvent>().first;
      expect(hit.isSuper, isTrue);
      expect(engine.left.energy, 0);
      expect(engine.topSmashSpeed, greaterThan(20));
    });

    test('move assist runs an idle player to the shuttle', () {
      double gapWith({required bool assist}) {
        final engine = MatchEngine(moveAssist: assist, random: Random(1))
          ..rightCommand.shot = ShotType.clear
          ..server = Side.right;
        engine.update(1 / 60);
        engine.takeEvents();
        _run(engine, 1.4);
        final landing = engine.landingX;
        return landing == null ? 99 : (landing - engine.left.x).abs();
      }

      expect(gapWith(assist: true), lessThan(0.8));
      expect(gapWith(assist: false), greaterThan(1));
    });

    test('endless mode ends after the last life', () {
      final engine = MatchEngine(mode: MatchMode.endless, random: Random(1));
      for (var i = 0; i < 6; i++) {
        engine
          ..phase = MatchPhase.rally
          ..lastHitter = Side.right;
        engine.shuttle
          ..x = -5
          ..y = 0.2;
        engine.left.x = -0.6;
        _run(engine, 1.7);
        if (engine.phase == MatchPhase.finished) break;
      }
      expect(engine.phase, MatchPhase.finished);
      expect(engine.lives, 0);
    });

    test('a frame hitch gives the same flight as smooth frames', () {
      double landing(double frame) {
        final engine = MatchEngine(random: Random(1));
        engine.leftCommand.shot = ShotType.clear;
        double x = 0;
        for (double t = 0; t < 4; t += frame) {
          engine.update(frame);
          for (final e in engine.takeEvents().whereType<PointEvent>()) {
            x = e.x;
          }
        }
        return x;
      }

      expect(landing(1 / 20), closeTo(landing(1 / 120), 0.15));
    });
  });

  test('players stay on their own side', () {
    final player = Athlete(Side.left, const AthleteStats());
    for (var i = 0; i < 300; i++) {
      player.step(1 / 60, 1);
    }
    expect(player.x, -Court.playerMinX);
  });
}
