import 'dart:convert';
import 'dart:math';

import 'package:badminton/core/athlete_stats.dart';
import 'package:badminton/features/match/domain/athlete.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/domain/match_event.dart';
import 'package:badminton/features/match/domain/match_sync.dart';
import 'package:badminton/features/match/domain/shot_planner.dart';
import 'package:badminton/features/match/domain/shuttle.dart';
import 'package:badminton/features/match/game/athlete_pose.dart';
import 'package:badminton/features/match/game/replay.dart';
import 'package:flutter_test/flutter_test.dart';

PlayerFrame _player(double x) => PlayerFrame(
  x: x,
  height: 0,
  turn: 1,
  isCharged: false,
  pose: AthletePose(),
);

ShuttleFrame _shuttle(double x) => ShuttleFrame(
  position: Offset(x, 1),
  speed: 0,
  angle: 0,
  roll: 0,
  heat: 0,
  isTrick: false,
  trail: const [],
);

void main() {
  group('Strokes', () {
    Stroke of(ShotType shot, double depth, double height, [double speed = 5]) =>
        Stroke.of(shot, depth: depth, height: height, incoming: speed);

    test('depend on where the shuttle is met', () {
      expect(of(ShotType.clear, 4, 2.4), Stroke.clear);
      expect(of(ShotType.clear, 1, 0.8), Stroke.lift);
      expect(of(ShotType.drop, 4, 2.4), Stroke.drop);
      expect(of(ShotType.drop, 1, 1.2), Stroke.netShot);
      expect(of(ShotType.drop, 3, 1, 15), Stroke.block);
      expect(of(ShotType.smash, 3, 2.4), Stroke.smash);
      expect(of(ShotType.smash, 3, 1.5), Stroke.drive);
    });

    test('a net shot falls shorter than a drop', () {
      final planner = ShotPlanner(Random(1));
      double landing(double x) => Flight.of(
        planner.plan(
          shot: ShotType.drop,
          side: Side.left,
          x: x,
          y: 1.3,
          quality: 1,
        ),
      ).landingX;
      expect(landing(-1), lessThan(landing(-4)));
      expect(landing(-1), inInclusiveRange(0.3, 1.2));
    });
  });

  group('Stamina', () {
    test('running costs it and the break between points restores it', () {
      final engine = MatchEngine(random: Random(1))..phase = MatchPhase.rally;
      engine
        ..lastHitter = Side.left
        ..shuttle.y = 400;
      for (var i = 0; i < 600; i++) {
        engine.leftCommand.move = i ~/ 60 % 2 == 0 ? 1 : -1;
        engine.update(1 / 60);
      }
      final tired = engine.left.stamina;
      expect(tired, lessThan(0.8));
      expect(engine.right.stamina, 1);
      engine.phase = MatchPhase.serving;
      for (var i = 0; i < 60; i++) {
        engine.update(1 / 60);
      }
      expect(engine.left.stamina, greaterThan(tired));
    });

    test('a worn out player is slower, but not helpless', () {
      final player = Athlete(Side.left, const AthleteStats());
      final fresh = player.topSpeed;
      player.tire(5);
      expect(player.topSpeed / fresh, closeTo(0.8, 0.001));
    });
  });

  group('Two phones', () {
    test('send stamina and strokes', () {
      final host = MatchEngine(random: Random(1))..left.tire(0.4);
      final guest = MatchEngine(random: Random(1));
      final sent = jsonDecode(jsonEncode(MatchSync.snapshot(host)));
      MatchSync.apply(sent as Map<String, dynamic>, guest);
      expect(guest.right.stamina, closeTo(0.6, 0.001));
    });

    test('still understand the version before', () {
      final host = MatchEngine(random: Random(1));
      final data = jsonDecode(
        jsonEncode(MatchSync.snapshot(host)),
      ) as Map<String, dynamic>;
      for (final athlete in data['a'] as List<dynamic>) {
        (athlete as List<dynamic>).removeLast();
      }
      final guest = MatchEngine(random: Random(1));
      MatchSync.apply(data, guest);
      expect(guest.right.stamina, 1);

      const hit = HitEvent(
        side: Side.left,
        shot: ShotType.drop,
        x: -1,
        y: 1,
        quality: 1,
        speed: 5,
        isServe: false,
        isSmash: false,
        isSuper: false,
        stroke: Stroke.netShot,
      );
      final wire = MatchSync.encodeEvent(hit);
      expect((MatchSync.decodeEvent(wire) as HitEvent).stroke, Stroke.netShot);
      final old = MatchSync.decodeEvent(wire.sublist(0, 10)) as HitEvent;
      expect(old.stroke, isNull);
      expect(old.side, Side.right);
    });
  });

  test('a replay shows the last hit slowly and then ends', () {
    final replay = Replay();
    void play(double from, double to) {
      for (var t = from; t < to; t += 1 / 60) {
        replay.record(_player(-t), _player(t), _shuttle(t), 1 / 60);
      }
    }

    play(0, 5);
    replay.markHit();
    play(5, 5.8);
    replay.markPoint();
    play(5.8, 6.5);
    replay.start();
    expect(replay.canSkip, isFalse);
    final shown = <double>[];
    var seconds = 0.0;
    while (true) {
      final frame = replay.advance(1 / 60);
      if (frame == null) break;
      shown.add(frame.shuttle.position.dx);
      seconds += 1 / 60;
    }
    expect(replay.canSkip, isTrue);
    expect(shown.first, closeTo(4.6, 0.1));
    expect(shown.last, closeTo(6.05, 0.1));
    expect(seconds, inInclusiveRange(2.5, 4));
    expect(replay.isPlaying, isFalse);
    // Slow motion moves in every picture, and never stands still for one.
    for (var i = 1; i < shown.length; i++) {
      expect(shown[i], greaterThan(shown[i - 1]));
    }
  });
}
