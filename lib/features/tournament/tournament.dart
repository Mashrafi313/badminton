import 'dart:convert';
import 'dart:math';

import '../../core/catalog.dart';
import '../../core/character.dart';
import '../match/domain/difficulty.dart';
import 'extra_players.dart';
import 'pro_tour.dart';

class Entrant {
  const Entrant(this.character, {required this.isPerson, this.seed});

  final Character character;
  final bool isPerson;

  /// 1 for the favourite, and null for most players.
  final int? seed;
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
  group('Group stage', points: 0.4, prize: 0.1),
  roundOf32('Round of 32', points: 0.25, prize: 0),
  roundOf16('Round of 16', points: 0.4, prize: 0.05),
  quarterfinal('Quarterfinal', points: 0.55, prize: 0.1),
  semifinal('Semifinal', points: 0.7, prize: 0.25),
  grandFinal('Final', points: 0.85, prize: 0.5);

  const Stage(this.label, {required this.points, required this.prize});
  final String label;

  /// The share of a champion's reward for going out in this round of an event.
  final double points;
  final double prize;
}

/// Groups of four, then knockout rounds until one player is left. The best two
/// of each group go through. Most professional events have no groups and start
/// with the first knockout round. Never changes in place.
class Tournament {
  const Tournament._({
    required this.entrants,
    required this.difficulty,
    required this.matchPoints,
    required this.pointsPerWin,
    required this.fixtures,
    required this.arena,
    this.event,
  });

  /// Empty places go to made-up computer players.
  factory Tournament.create({
    required List<Entrant> entrants,
    required int size,
    required Difficulty difficulty,
    required int matchPoints,
    required int pointsPerWin,
    required Random random,
    Arena arena = Arena.village,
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
      arena: arena,
    );
  }

  /// Enters [me] into a professional event. [field] is best first. It is held
  /// at its usual place unless another [arena] is chosen.
  factory Tournament.forEvent(
    ProEvent event, {
    required List<Character> field,
    required Character me,
    required int matchPoints,
    required Random random,
    Arena? arena,
  }) {
    assert(field.length == event.size);
    // Where the seeds go, so that the best can only meet late.
    final places = event.isFinals
        ? const [0, groupSize]
        : [
            0,
            31,
            ...[8, 23]..shuffle(random),
            ...[4, 12, 19, 27]..shuffle(random),
          ];
    final draw = List<Entrant?>.filled(event.size, null);
    for (final (i, place) in places.indexed) {
      final c = field[i];
      draw[place] = Entrant(c, isPerson: c.id == me.id, seed: i + 1);
    }
    final others = field.skip(places.length).toList()..shuffle(random);
    for (final c in others) {
      draw[draw.indexOf(null)] = Entrant(c, isPerson: c.id == me.id);
    }
    return Tournament._(
      entrants: [for (final e in draw) e!],
      difficulty: event.level,
      matchPoints: matchPoints,
      pointsPerWin: 1,
      fixtures: event.isFinals
          ? _groupFixtures(event.size ~/ groupSize)
          : [for (var i = 0; i < event.size; i += 2) Fixture(i, i + 1)],
      arena: arena ?? event.arena,
      event: event,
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

  /// Every match is played here.
  final Arena arena;

  /// Null for the player's own tournaments.
  final ProEvent? event;

  String get name => event?.name ?? 'Tournament';

  /// Professional matches are the best of three games.
  int get bestOf => event == null ? 1 : 3;
  bool get hasGroups => event?.isFinals ?? true;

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

  int get groupCount => hasGroups ? entrants.length ~/ groupSize : 0;
  int get _groupMatches => groupCount * _matchesPerGroup;

  /// The knockout rounds in this size of tournament, first to last.
  List<Stage> get knockoutStages => Stage.values.sublist(switch (hasGroups
      ? entrants.length ~/ 2
      : entrants.length) {
    32 => Stage.roundOf32.index,
    16 => Stage.roundOf16.index,
    8 => Stage.quarterfinal.index,
    _ => Stage.semifinal.index,
  });

  static int matchesIn(Stage stage) => switch (stage) {
    Stage.group => throw ArgumentError.value(stage),
    Stage.roundOf32 => 16,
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

  /// The last round in which [entrant] has a match.
  Stage reachedBy(int entrant) => stageOf(
    fixtures.lastIndexWhere((f) => f.home == entrant || f.away == entrant),
  );

  /// How well the computer plays as [entrant].
  double skillOf(Entrant entrant) {
    final base = event?.skill ?? difficulty.skill;
    final seed = entrant.seed;
    return seed == null ? base : min(1, base + (9 - seed) * 0.02);
  }

  /// Prize money for the champion. More matches and a harder level pay more.
  int get prize =>
      event?.prize ??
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
      final winner = event == null ? matchPoints : bestOf ~/ 2 + 1;
      final loser = random.nextInt(event == null ? matchPoints - 1 : winner);
      current =
          random.nextDouble() < _chance(entrants[f.home], entrants[f.away])
          ? current.record(i, winner, loser)
          : current.record(i, loser, winner);
    }
    return current;
  }

  /// How often [home] beats [away]. The better seed is the favourite.
  static double _chance(Entrant home, Entrant away) {
    const none = 99;
    final difference = (away.seed ?? none) - (home.seed ?? none);
    return difference == 0
        ? 0.5
        : difference > 0
        ? 0.75
        : 0.25;
  }

  Tournament _with(List<Fixture> fixtures) => Tournament._(
    entrants: entrants,
    difficulty: difficulty,
    matchPoints: matchPoints,
    pointsPerWin: pointsPerWin,
    fixtures: fixtures,
    arena: arena,
    event: event,
  );

  String encode() => jsonEncode({
    'format': _format,
    'entrants': [
      for (final e in entrants)
        {'who': e.character.encode(), 'person': e.isPerson, 'seed': ?e.seed},
    ],
    'arena': arena.name,
    'event': ?event?.id,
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
      final event = json['event'] as String?;
      return Tournament._(
        // Older versions saved none, or one that is gone now.
        arena: Arena.values.asNameMap()[json['arena']] ?? Arena.village,
        event: event == null
            ? null
            : proEvents.firstWhere((e) => e.id == event),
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
      seed: json['seed'] as int?,
    );
  }
}
