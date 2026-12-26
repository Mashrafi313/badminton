import 'dart:math';

import 'package:badminton/features/match/domain/ai_controller.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/domain/match_event.dart';
import 'package:flutter_test/flutter_test.dart';

class _Series {
  int leftWins = 0;
  int points = 0;
  int hits = 0;
  final reasons = <PointReason, int>{};
  double seconds = 0;

  double get averageRally => hits / points;
}

_Series _play(double leftSkill, double rightSkill, {int matches = 60}) {
  final series = _Series();
  for (var seed = 0; seed < matches; seed++) {
    final random = Random(seed);
    final engine = MatchEngine(
      leftAi: AiController(side: Side.left, skill: leftSkill, random: random),
      rightAi: AiController(
        side: Side.right,
        skill: rightSkill,
        random: random,
      ),
      random: random,
    );
    var elapsed = 0.0;
    while (engine.phase != MatchPhase.finished) {
      engine.update(1 / 60);
      elapsed += 1 / 60;
      for (final event in engine.takeEvents().whereType<PointEvent>()) {
        series.points++;
        series.hits += event.rally;
        series.reasons.update(event.reason, (n) => n + 1, ifAbsent: () => 1);
      }
      if (elapsed > 3600) fail('match $seed never finished');
    }
    series.seconds += elapsed;
    if (engine.winner == Side.left) series.leftWins++;
  }
  return series;
}

void main() {
  for (final skill in [0.1, 0.5, 0.95]) {
    test('evenly matched players at $skill have playable rallies', () {
      final s = _play(skill, skill);
      printOnFailure('rally ${s.averageRally} reasons ${s.reasons}');
      // ignore: avoid_print
      print(
        'skill $skill: rally ${s.averageRally.toStringAsFixed(1)} '
        '${s.reasons} left ${s.leftWins}/60 '
        '${(s.seconds / 60).toStringAsFixed(0)}s per match',
      );
      expect(s.averageRally, inInclusiveRange(3, 20));
      expect(s.leftWins, inInclusiveRange(18, 42));
    });
  }

  test('the more skilled player usually wins', () {
    expect(_play(0.7, 0.25).leftWins, greaterThanOrEqualTo(50));
    expect(_play(0.25, 0.7).leftWins, lessThanOrEqualTo(10));
  });
}
