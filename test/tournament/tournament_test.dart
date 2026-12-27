import 'dart:math';

import 'package:badminton/core/catalog.dart';
import 'package:badminton/features/match/domain/difficulty.dart';
import 'package:badminton/features/tournament/tournament.dart';
import 'package:flutter_test/flutter_test.dart';

Tournament _create(int size, {int people = 1, int seed = 1}) =>
    Tournament.create(
      entrants: [
        for (final (i, o) in opponents.take(min(size, 12)).indexed)
          Entrant(o.character, isPerson: i < people),
      ],
      size: size,
      difficulty: Difficulty.easy,
      matchPoints: 7,
      pointsPerWin: 3,
      random: Random(seed),
    );

/// People always win against the computer.
Tournament _playAll(Tournament start, Random random) {
  var t = start.skipComputerMatches(random);
  while (!t.isOver) {
    final f = t.fixtures[t.next!];
    t =
        (t.entrants[f.home].isPerson
                ? t.record(t.next!, 7, 2)
                : t.record(t.next!, 2, 7))
            .skipComputerMatches(random);
  }
  return t;
}

void main() {
  test('has the right rounds for each size', () {
    expect(_create(32).knockoutStages.map((s) => s.label), [
      'Round of 16',
      'Quarterfinal',
      'Semifinal',
      'Final',
    ]);
    expect(_create(16).knockoutStages.first, Stage.quarterfinal);
    expect(_create(8).knockoutStages.first, Stage.semifinal);
  });

  test('fills every place with a different player', () {
    for (final size in Tournament.sizes) {
      final t = _create(size);
      expect(t.entrants, hasLength(size));
      expect({for (final e in t.entrants) e.character.id}, hasLength(size));
      expect({for (final e in t.entrants) e.character.name}, hasLength(size));
    }
  });

  test('puts people in different groups', () {
    final t = _create(32, people: 8);
    for (var g = 0; g < 8; g++) {
      final group = t.entrants.skip(g * 4).take(4);
      expect(group.where((e) => e.isPerson), hasLength(1));
    }
  });

  test('everyone in a group meets once', () {
    final t = _create(32);
    final pairs = {
      for (final f in t.fixtures) {f.home, f.away}.toList()..sort(),
    };
    expect(pairs.map((p) => p.join('-')).toSet(), hasLength(48));
    for (final f in t.fixtures) {
      expect(Tournament.groupOf(f.home), Tournament.groupOf(f.away));
    }
  });

  test('plays through to a champion', () {
    for (final (size, matches) in [(8, 15), (16, 31), (32, 63)]) {
      final t = _playAll(_create(size), Random(3));
      expect(t.fixtures, hasLength(matches));
      expect(t.champion.isPerson, isTrue);
      expect(t.fixturesIn(Stage.grandFinal), hasLength(1));
    }
  });

  test('group winners and runners-up go through and meet other groups', () {
    for (var seed = 0; seed < 20; seed++) {
      final t = _playAll(_create(32, seed: seed), Random(seed));
      final through = {
        for (var g = 0; g < 8; g++)
          for (final s in t.standings(g).take(2)) s.entrant,
      };
      final round = t.fixturesIn(Stage.roundOf16);
      expect({
        for (final f in round) ...[f.home, f.away],
      }, through);
      for (final stage in t.knockoutStages.where(
        (s) => s != Stage.grandFinal,
      )) {
        for (final f in t.fixturesIn(stage)) {
          expect(Tournament.groupOf(f.home), isNot(Tournament.groupOf(f.away)));
        }
      }
    }
  });

  test('finishes without the people who are out', () {
    var t = _create(8);
    while (!t.isOver) {
      t = t.skipComputerMatches(Random(5));
      if (t.isOver) break;
      final f = t.fixtures[t.next!];
      t = t.entrants[f.home].isPerson
          ? t.record(t.next!, 0, 7)
          : t.record(t.next!, 7, 0);
    }
    expect(t.champion.isPerson, isFalse);
  });

  test('is the same after saving, and drops leagues from old versions', () {
    final t = _playAll(_create(32), Random(3));
    expect(Tournament.tryDecode(t.encode())!.encode(), t.encode());
    expect(Tournament.tryDecode('{"entrants":[],"fixtures":[]}'), isNull);
  });

  test('bigger and harder tournaments pay more', () {
    expect(_create(8).prize, 100);
    expect(_create(16).prize, 200);
    expect(_create(32).prize, 300);
  });
}
