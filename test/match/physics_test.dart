import 'dart:math';

import 'package:badminton/core/athlete_stats.dart';
import 'package:badminton/features/match/domain/athlete.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/domain/match_event.dart';
import 'package:badminton/features/match/domain/net.dart';
import 'package:badminton/features/match/domain/shot_planner.dart';
import 'package:badminton/features/match/domain/shuttle.dart';
import 'package:flutter_test/flutter_test.dart';

const _dt = 1 / 120;

/// Flies [s] at the net and reports the first thing it met.
NetContact _throwAtNet(Shuttle s, {double seconds = 1}) {
  for (var t = 0.0; t < seconds; t += _dt) {
    final x = s.x;
    final y = s.y;
    s.step(_dt);
    final contact = Net.collide(s, x, y, _dt);
    if (contact != NetContact.none) return contact;
  }
  return NetContact.none;
}

void main() {
  group('Shuttle', () {
    test('falls no faster than its terminal speed', () {
      final s = Shuttle(y: 100);
      for (var i = 0; i < 600; i++) {
        s.step(_dt);
      }
      expect(-s.vy, closeTo(Shuttle.terminalSpeed, 0.01));
    });

    test('flies the same at any frame rate', () {
      Shuttle fly(double dt) {
        final s = Shuttle(x: -5, y: 2, vx: 30, vy: 12);
        for (var i = 0; i < (1 / dt).round(); i++) {
          s.step(dt);
        }
        return s;
      }

      final slow = fly(1 / 30);
      final fast = fly(1 / 480);
      expect(slow.x, closeTo(fast.x, 0.1));
      expect(slow.y, closeTo(fast.y, 0.05));
    });

    test('never gains energy, and comes to rest on the floor', () {
      final s = Shuttle(y: 2, vx: 6);
      double energy() => s.speed * s.speed / 2 + Shuttle.gravity * s.y;
      var before = energy();
      var bounces = 0;
      var falling = false;
      for (var i = 0; i < 480; i++) {
        s.settle(_dt);
        if (falling && s.vy > 0) bounces++;
        falling = s.vy < 0;
        expect(energy(), lessThanOrEqualTo(before + 1e-3));
        before = energy();
      }
      expect(bounces, greaterThan(0));
      expect(s.speed, 0);
      expect(s.y, Shuttle.groundY);
    });
  });

  group('Net', () {
    test('stops a shuttle in the mesh, which drops on the same side', () {
      final s = Shuttle(x: -1, y: 1.3, vx: 20);
      expect(_throwAtNet(s), NetContact.mesh);
      expect(s.x, lessThan(0));
      expect(s.speed, lessThan(3));
    });

    test('lets one through below the mesh', () {
      final s = Shuttle(x: -1, y: 0.6, vx: 20);
      expect(_throwAtNet(s), NetContact.under);
    });

    test('a clip on the top of the tape can still go over', () {
      final s = Shuttle(x: -0.5, y: Court.netHeight + 0.03, vx: 12);
      final before = s.speed;
      expect(_throwAtNet(s), NetContact.tape);
      expect(s.vx, greaterThan(0));
      expect(s.speed, lessThan(before));
    });

    test('a shuttle never stays balanced on the tape', () {
      for (var i = 0; i < 200; i++) {
        final s = Shuttle(
          x: -0.1 + i * 0.001 + 0.0003,
          y: 1.75,
          vx: (i % 7 - 3) * 0.02,
        );
        var t = 0.0;
        while (s.y > 1.4 && t < 5) {
          final x = s.x;
          final y = s.y;
          s.step(_dt);
          Net.collide(s, x, y, _dt);
          t += _dt;
        }
        expect(t, lessThan(5), reason: 'dropped at ${s.x}');
      }
    });

    test('flying below it loses the point', () {
      final engine = MatchEngine(random: Random(1))
        ..phase = MatchPhase.rally
        ..lastHitter = Side.left;
      engine.shuttle
        ..x = -0.4
        ..y = 0.6
        ..vx = 15;
      PointEvent? point;
      for (var i = 0; i < 60; i++) {
        engine.update(1 / 60);
        point ??= engine.takeEvents().whereType<PointEvent>().firstOrNull;
      }
      expect(point!.x, greaterThan(0));
      expect(point.winner, Side.right);
      expect(point.reason, PointReason.net);
    });
  });

  group('Players', () {
    test('jump as high as real gravity allows', () {
      final me = Athlete(Side.left, const AthleteStats())..jump();
      var top = 0.0;
      var time = 0.0;
      while (me.airborne) {
        me.step(_dt, 0);
        top = max(top, me.height);
        time += _dt;
      }
      expect(top, closeTo(0.66, 0.03));
      expect(time, closeTo(0.73, 0.03));
    });

    test('keep their speed in the air', () {
      final me = Athlete(Side.left, const AthleteStats())
        ..vx = 3
        ..jump();
      for (var i = 0; i < 30; i++) {
        me.step(_dt, -1);
      }
      expect(me.vx, 3);
    });

    test('stop where they mean to, without sliding past', () {
      final me = Athlete(Side.left, const AthleteStats())..x = -6;
      var furthest = me.x;
      for (var i = 0; i < 360; i++) {
        me.step(_dt, me.moveTowards(-2 - me.x));
        furthest = max(furthest, me.x);
      }
      expect(me.x, closeTo(-2, 0.05));
      expect(furthest, lessThan(-1.9));
    });
  });

  test('a faster swing, cleaner hit or faster shuttle all add speed', () {
    final plain = ShotPlanner.speedOffStrings(19);
    expect(ShotPlanner.speedOffStrings(22), greaterThan(plain));
    expect(ShotPlanner.speedOffStrings(19, incoming: 8), greaterThan(plain));
    expect(ShotPlanner.speedOffStrings(19, quality: 0.3), lessThan(plain));
  });
}
