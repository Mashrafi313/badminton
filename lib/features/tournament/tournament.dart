import 'dart:convert';
import 'dart:math';

import '../../core/character.dart';
import '../match/ui/setups.dart';
import 'extra_players.dart';

class Entrant {
  const Entrant(this.character, {required this.isPerson});

  final Character character;
  final bool isPerson;
}

/// A match between two entrants, named by their position in the list.
class Fixture {
  const Fixture(this.home, this.away, [this.homeScore, this.awayScore]);

  final int home;
  final int away;
  final int? homeScore;
  final int? awayScore;

  bool get isPlayed => homeScore != null;
  int get winner => homeScore! > awayScore! ? home : away;
}

class Standing {
  Standing(this.entrant);

  final int entrant;
  int played = 0;
  int wins = 0;
  int points = 0;

  /// Rally points won minus lost, which separates equal players.
  int difference = 0;
}

enum Stage {
  group('Group stage'),
  roundOf16('Round of 16'),
  quarterfinal('Quarterfinal'),
  semifinal('Semifinal'),
  grandFinal('Final');

  const Stage(this.label);
  final String label;
}

/// Groups of four, then knockout rounds until one player is left. The best two
/// of each group go through. Never changes in place.
class Tournament {
  const Tournament._({
    required this.entrants,
    required this.difficulty,
    required this.matchPoints,
    required this.pointsPerWin,
    required this.fixtures,
  });

  /// Empty places go to made-up computer players.
  factory Tournament.create({
    required List<Entrant> entrants,
    required int size,
    required Difficulty difficulty,
    required int matchPoints,
    required int pointsPerWin,
    required Random random,
  }) {
    assert(sizes.contains(size) && entrants.length <= size);
    final names = {for (final e in entrants) e.character.name};
    final extras = extraPlayers.where((c) => !names.contains(c.name));
    final computers = [
      ...entrants.where((e) => !e.isPerson),
      for (final c in extras.take(size - entrants.length))
        Entrant(c, isPerson: false),
    ]..shuffle(random);
    final people = entrants.where((e) => e.isPerson).toList()..shuffle(random);
    return Tournament._(
      entrants: _draw([...people, ...computers], size ~/ groupSize),
      difficulty: difficulty,
      matchPoints: matchPoints,
      pointsPerWin: pointsPerWin,
      fixtures: _groupFixtures(size ~/ groupSize),
    );
  }

  static const int groupSize = 4;
  static const List<int> sizes = [8, 16, 32];
  static const int _matchesPerGroup = 6;
  static const int _format = 2;

  /// Each group is four in a row, so entrant 5 is in the second group.
  final List<Entrant> entrants;
  final Difficulty difficulty;
  final int matchPoints;
  final int pointsPerWin;

  /// All group matches, then each knockout round once its players are known.
  final List<Fixture> fixtures;

  /// Deals players out one group at a time, so people meet as late as possible.
  static List<Entrant> _draw(List<Entrant> ordered, int groups) => [
    for (var g = 0; g < groups; g++)
      for (var i = g; i < ordered.length; i += groups) ordered[i],
  ];

  /// One round of every group at a time, so nobody waits long.
  static List<Fixture> _groupFixtures(int groups) => [
    for (final round in const [
      [(0, 3), (1, 2)],
      [(0, 2), (3, 1)],
      [(0, 1), (2, 3)],
    ])
      for (var g = 0; g < groups; g++)
        for (final (home, away) in round)
          Fixture(g * groupSize + home, g * groupSize + away),
  ];

  static String groupName(int group) => 'Group ${'ABCDEFGH'[group]}';
  static int groupOf(int entrant) => entrant ~/ groupSize;

  int get groupCount => entrants.length ~/ groupSize;
  int get _groupMatches => groupCount * _matchesPerGroup;

  /// The knockout rounds in this size of tournament, first to last.
  List<Stage> get knockoutStages => Stage.values.sublist(switch (groupCount) {
    8 => Stage.roundOf16.index,
    4 => Stage.quarterfinal.index,
    _ => Stage.semifinal.index,
  });

  static int matchesIn(Stage stage) => switch (stage) {
    Stage.group => throw ArgumentError.value(stage),
    Stage.roundOf16 => 8,
    Stage.quarterfinal => 4,
    Stage.semifinal => 2,
    Stage.grandFinal => 1,
  };

  Stage stageOf(int fixture) {
    var end = _groupMatches;
    if (fixture < end) return Stage.group;
    return knockoutStages.firstWhere((s) => fixture < (end += matchesIn(s)));
  }

  /// Empty until the round before it has been played.
  List<Fixture> fixturesIn(Stage stage) => [
    for (final (i, f) in fixtures.indexed)
      if (stageOf(i) == stage) f,
  ];

  /// Index of the next match, or null when the final has been played.
  int? get next {
    final index = fixtures.indexWhere((f) => !f.isPlayed);
    return index < 0 ? null : index;
  }

  bool get isOver => next == null;

  /// The table of one group, best first.
  List<Standing> standings(int group) {
    final first = group * groupSize;
    final table = [for (var i = 0; i < groupSize; i++) Standing(first + i)];
    for (final f in fixtures.take(_groupMatches)) {
      if (!f.isPlayed || groupOf(f.home) != group) continue;
      final margin = f.homeScore! - f.awayScore!;
      table[f.home - first]
        ..played += 1
        ..difference += margin;
      table[f.away - first]
        ..played += 1
        ..difference -= margin;
      table[f.winner - first]
        ..wins += 1
        ..points += pointsPerWin;
    }
    return table..sort((a, b) {
      final byPoints = b.points.compareTo(a.points);
      if (byPoints != 0) return byPoints;
      final byDifference = b.difference.compareTo(a.difference);
      return byDifference != 0 ? byDifference : a.entrant - b.entrant;
    });
  }

  /// Only once [isOver].
  Entrant get champion => entrants[fixtures.last.winner];

  /// Prize money for the champion. More matches and a harder level pay more.
  int get prize =>
      switch (difficulty) {
        Difficulty.easy => 100,
        Difficulty.medium => 200,
        Difficulty.hard => 300,
        Difficulty.pro => 450,
      } *
      switch (groupCount) {
        8 => 3,
        4 => 2,
        _ => 1,
      };

  Tournament record(int fixture, int homeScore, int awayScore) {
    if (fixtures[fixture].isPlayed) return this;
    final updated = [...fixtures];
    updated[fixture] = Fixture(
      fixtures[fixture].home,
      fixtures[fixture].away,
      homeScore,
      awayScore,
    );
    final played = _with(updated);
    return played.isOver ? _with([...updated, ...played._nextRound()]) : played;
  }

  /// The round that follows when every match so far has been played.
  List<Fixture> _nextRound() {
    final last = stageOf(fixtures.length - 1);
    if (last == Stage.grandFinal) return const [];
    if (last != Stage.group) {
      final winners = [for (final f in fixturesIn(last)) f.winner];
      return [
        for (var i = 0; i < winners.length; i += 2)
          Fixture(winners[i], winners[i + 1]),
      ];
    }
    final tables = [for (var g = 0; g < groupCount; g++) standings(g)];
    // Two players from one group can only meet again in the final.
    return [
      for (final winnersFrom in const [0, 1])
        for (var g = 0; g < groupCount; g += 2)
          Fixture(
            tables[g + winnersFrom][0].entrant,
            tables[g + 1 - winnersFrom][1].entrant,
          ),
    ];
  }

  /// Settles matches between two computer players up to the next one that
  /// needs a person.
  Tournament skipComputerMatches(Random random) {
    var current = this;
    for (var i = current.next; i != null; i = current.next) {
      final f = current.fixtures[i];
      if (entrants[f.home].isPerson || entrants[f.away].isPerson) break;
      final loser = random.nextInt(matchPoints - 1);
      current = random.nextBool()
          ? current.record(i, matchPoints, loser)
          : current.record(i, loser, matchPoints);
    }
    return current;
  }

  Tournament _with(List<Fixture> fixtures) => Tournament._(
    entrants: entrants,
    difficulty: difficulty,
    matchPoints: matchPoints,
    pointsPerWin: pointsPerWin,
    fixtures: fixtures,
  );

  String encode() => jsonEncode({
    'format': _format,
    'entrants': [
      for (final e in entrants)
        {'who': e.character.encode(), 'person': e.isPerson},
    ],
    'difficulty': difficulty.name,
    'matchPoints': matchPoints,
    'pointsPerWin': pointsPerWin,
    'fixtures': [
      for (final f in fixtures) [f.home, f.away, f.homeScore, f.awayScore],
    ],
  });

  /// [latest] can give a character the looks it was edited to since.
  static Tournament? tryDecode(
    String? source, {
    Character Function(Character character)? latest,
  }) {
    if (source == null) return null;
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      // Leagues saved by older versions had no knockout rounds.
      if (json['format'] != _format) return null;
      return Tournament._(
        entrants: [
          for (final e in json['entrants'] as List<dynamic>)
            _entrant(e as Map<String, dynamic>, latest),
        ],
        difficulty: Difficulty.values.byName(json['difficulty'] as String),
        matchPoints: json['matchPoints'] as int,
        pointsPerWin: json['pointsPerWin'] as int,
        fixtures: [
          for (final f in json['fixtures'] as List<dynamic>)
            Fixture(
              (f as List)[0] as int,
              f[1] as int,
              f[2] as int?,
              f[3] as int?,
            ),
        ],
      );
    } on Object {
      return null;
    }
  }

  static Entrant _entrant(
    Map<String, dynamic> json,
    Character Function(Character character)? latest,
  ) {
    final saved = Character.tryDecode(json['who'] as String)!;
    return Entrant(
      latest?.call(saved) ?? saved,
      isPerson: json['person'] as bool,
    );
  }
}
