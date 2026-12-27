import 'dart:math';

import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/domain/difficulty.dart';
import 'package:badminton/features/tournament/pro_tour.dart';
import 'package:badminton/features/tournament/tournament.dart';
import 'package:badminton/features/tournament/tournament_record.dart';
import 'package:badminton/features/tournament/tournament_rewards.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Tournament _enter(Progress progress, ProEvent event, Random random) {
  final ranking = WorldRanking.of(progress);
  return Tournament.forEvent(
    event,
    field: ranking.fieldFor(event),
    me: ranking.me,
    matchPoints: 7,
    random: random,
  );
}

/// Wins [wins] matches and then loses.
Tournament _play(Tournament start, Random random, {int wins = 99}) {
  var t = start.skipComputerMatches(random);
  var left = wins;
  while (!t.isOver) {
    final isHome = t.entrants[t.fixtures[t.next!].home].isPerson;
    final wonIt = left-- > 0;
    t = (isHome == wonIt ? t.record(t.next!, 2, 1) : t.record(t.next!, 1, 2))
        .skipComputerMatches(random);
  }
  return t;
}

void main() {
  late Progress progress;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    progress = Progress(await SharedPreferences.getInstance());
  });

  test('every event has a full field, whoever the player is', () {
    for (final me in [guest, ...opponents.map((o) => o.character)]) {
      progress.selectCharacter(me);
      for (final event in proEvents) {
        final t = _enter(progress, event, Random(1));
        final ids = {for (final e in t.entrants) e.character.id};
        expect(ids, hasLength(event.size));
        expect(t.entrants.where((e) => e.isPerson).single.character.id, me.id);
      }
    }
  });

  test('is a straight knockout from the round of 32, except the finals', () {
    final open = _play(_enter(progress, proEvents[1], Random(1)), Random(2));
    expect(open.fixtures, hasLength(31));
    expect(open.knockoutStages.first, Stage.roundOf32);
    expect(open.bestOf, 3);
    final finals = _play(
      _enter(progress, proEvents.last, Random(1)),
      Random(2),
    );
    expect(finals.fixtures, hasLength(15));
    expect(finals.stageOf(0), Stage.group);
  });

  test('the two best seeds can only meet in the final', () {
    for (var i = 0; i < 30; i++) {
      final t = _enter(progress, proEvents[4], Random(i));
      int half(int seed) => t.entrants.indexWhere((e) => e.seed == seed) ~/ 16;
      int quarter(int seed) =>
          t.entrants.indexWhere((e) => e.seed == seed) ~/ 8;
      expect(half(1), isNot(half(2)));
      expect({for (var s = 1; s <= 4; s++) quarter(s)}, hasLength(4));
      expect({
        for (var s = 1; s <= 8; s++)
          t.entrants.indexWhere((e) => e.seed == s) ~/ 4,
      }, hasLength(8));
    }
  });

  test('every tournament keeps one arena, also after saving', () {
    for (final event in proEvents) {
      final t = _enter(progress, event, Random(1));
      final saved = Tournament.tryDecode(t.encode())!;
      expect(saved.arena, event.arena);
      expect(saved.event, event);
      expect(saved.encode(), t.encode());
    }
    final own = Tournament.create(
      entrants: const [Entrant(guest, isPerson: true)],
      size: 8,
      difficulty: Difficulty.easy,
      matchPoints: 7,
      pointsPerWin: 3,
      random: Random(1),
      arena: Arena.snow,
    );
    expect(Tournament.tryDecode(own.encode())!.arena, Arena.snow);
  });

  test('going further earns more, and the best result counts', () {
    final event = proEvents[1];
    final earned = <int>[];
    for (var wins = 0; wins <= 5; wins++) {
      final t = _play(
        _enter(progress, event, Random(wins)),
        Random(wins),
        wins: wins,
      );
      finishTournament(progress, t, DateTime(2026));
      earned.add(progress.rankingPoints(event.id));
    }
    expect(earned, [1375, 2200, 3025, 3850, 4675, 5500]);
    finishTournament(
      progress,
      _play(_enter(progress, event, Random(1)), Random(1), wins: 0),
      DateTime(2026),
    );
    expect(progress.rankingPoints(event.id), 5500);
  });

  test('winning each event opens the way to the finals and number one', () {
    expect(WorldRanking.of(progress).canEnter(proEvents.last), isFalse);
    for (final event in proEvents) {
      expect(
        WorldRanking.of(progress).canEnter(event),
        isTrue,
        reason: event.name,
      );
      finishTournament(
        progress,
        _play(_enter(progress, event, Random(3)), Random(3)),
        DateTime(2026),
      );
    }
    expect(WorldRanking.of(progress).myRank, 1);
    expect(progress.trophies, hasLength(proEvents.length));
  });

  group('History', () {
    test('counts wins, finals and earlier trophies for each player', () {
      progress.winTournament(level: 'easy', prize: 100);
      for (final wins in [99, 4, 0]) {
        finishTournament(
          progress,
          _play(
            _enter(progress, proEvents[1], Random(1)),
            Random(1),
            wins: wins,
          ),
          DateTime(2026, 12, 26),
        );
      }
      final history = TournamentHistory(
        progress.tournamentHistory,
        progress.trophies,
      );
      expect(history.played, 4);
      expect(history.wins, 2);
      expect(history.olderWins, 1);
      expect(history.people.single.wins, 1);
      expect(history.people.single.finals, 2);
      expect(history.records.map((r) => r.people.single.label), [
        'Round of 32',
        'Runner-up',
        'Champion',
      ]);
    });

    test('skips an entry it cannot read', () {
      final history = TournamentHistory(['nonsense'], const []);
      expect(history.records, isEmpty);
    });
  });
}
