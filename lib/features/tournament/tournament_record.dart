import 'dart:convert';

import '../match/domain/difficulty.dart';
import 'tournament.dart';

/// How one person did in a tournament.
class PersonResult {
  const PersonResult({
    required this.id,
    required this.name,
    required this.reached,
    required this.won,
  });

  final String id;
  final String name;

  /// The last round they played in.
  final Stage reached;
  final bool won;

  String get label => won
      ? 'Champion'
      : reached == Stage.grandFinal
      ? 'Runner-up'
      : reached.label;
}

/// A finished tournament, kept for the history.
class TournamentRecord {
  const TournamentRecord({
    required this.name,
    required this.level,
    required this.size,
    required this.date,
    required this.champion,
    required this.people,
  });

  /// Only once [Tournament.isOver].
  factory TournamentRecord.of(Tournament t, DateTime date) => TournamentRecord(
    name: t.name,
    level: t.difficulty,
    size: t.entrants.length,
    date: date,
    champion: t.champion.character.name,
    people: [
      for (final (i, e) in t.entrants.indexed)
        if (e.isPerson)
          PersonResult(
            id: e.character.id,
            name: e.character.name,
            reached: t.reachedBy(i),
            won: t.fixtures.last.winner == i,
          ),
    ],
  );

  final String name;
  final Difficulty level;
  final int size;
  final DateTime date;
  final String champion;
  final List<PersonResult> people;

  bool get isWon => people.any((p) => p.won);

  String encode() => jsonEncode({
    'name': name,
    'level': level.name,
    'size': size,
    'date': date.toIso8601String(),
    'champion': champion,
    'people': [
      for (final p in people)
        {'id': p.id, 'name': p.name, 'reached': p.reached.name, 'won': p.won},
    ],
  });

  /// Null when the saved text can't be read, so one bad entry is only skipped.
  static TournamentRecord? tryDecode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return TournamentRecord(
        name: json['name'] as String,
        level: Difficulty.values.byName(json['level'] as String),
        size: json['size'] as int,
        date: DateTime.parse(json['date'] as String),
        champion: json['champion'] as String,
        people: [
          for (final p in json['people'] as List<dynamic>)
            PersonResult(
              id: (p as Map<String, dynamic>)['id'] as String,
              name: p['name'] as String,
              reached: Stage.values.byName(p['reached'] as String),
              won: p['won'] as bool,
            ),
        ],
      );
    } on Object {
      return null;
    }
  }
}

/// What one person has won over the years.
class PersonTotal {
  PersonTotal(this.name);

  final String name;
  int played = 0;
  int finals = 0;
  int wins = 0;
}

/// Every finished tournament on this phone.
class TournamentHistory {
  /// [trophies] also counts wins from before results were kept.
  factory TournamentHistory(List<String> saved, List<String> trophies) {
    final records = [for (final s in saved) ?TournamentRecord.tryDecode(s)];
    final kept = records.where((r) => r.isWon).length;
    final older = trophies.length > kept ? trophies.length - kept : 0;
    return TournamentHistory._(records.reversed.toList(), older);
  }

  const TournamentHistory._(this.records, this.olderWins);

  /// Newest first.
  final List<TournamentRecord> records;

  /// Wins from before results were kept.
  final int olderWins;

  int get played => records.length + olderWins;
  int get wins => records.where((r) => r.isWon).length + olderWins;

  /// Most wins first. Goes by the newest name of each character.
  List<PersonTotal> get people {
    final totals = <String, PersonTotal>{};
    for (final record in records) {
      for (final p in record.people) {
        final total = totals[p.id] ??= PersonTotal(p.name);
        total.played++;
        if (p.reached == Stage.grandFinal) total.finals++;
        if (p.won) total.wins++;
      }
    }
    return totals.values.toList()..sort((a, b) {
      final byWins = b.wins.compareTo(a.wins);
      return byWins != 0 ? byWins : b.finals.compareTo(a.finals);
    });
  }
}
