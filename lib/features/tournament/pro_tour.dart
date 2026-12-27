import '../../core/catalog.dart';
import '../../core/character.dart';
import '../../core/progress.dart';
import '../match/domain/difficulty.dart';
import 'extra_players.dart';

/// How big an event is. The world ranking points are those of the real tour.
enum Tier {
  challenge('Challenge', 4000),
  super100('Super 100', 5500),
  super300('Super 300', 7000),
  super500('Super 500', 9200),
  super750('Super 750', 11000),
  super1000('Super 1000', 12000),
  finals('Finals', 12000);

  const Tier(this.label, this.points);
  final String label;

  /// For the champion. Everyone else gets a share.
  final int points;
}

/// One stop of the season.
class ProEvent {
  const ProEvent({
    required this.id,
    required this.name,
    required this.tier,
    required this.arena,
    required this.level,
    required this.skill,
    required this.prize,
    this.entryRank,
    this.absentStars = 0,
  });

  final String id;
  final String name;
  final Tier tier;

  /// Where the event is usually played. The player may choose another.
  final Arena arena;

  /// Decides which trophy it gives.
  final Difficulty level;

  /// Of players without a seed. Seeded players are better.
  final double skill;

  /// Coins for the champion.
  final int prize;

  /// The lowest world ranking that may enter, or null when open to all.
  final int? entryRank;

  /// How many of the world's best skip this event.
  final int absentStars;

  /// The last event of the season is only for the best eight, in two groups.
  bool get isFinals => tier == Tier.finals;
  int get size => isFinals ? 8 : 32;
}

/// The season in order, from the easiest event to the hardest.
const proEvents = [
  ProEvent(
    id: 'bangladesh',
    name: 'Bangladesh International',
    tier: Tier.challenge,
    arena: Arena.village,
    level: Difficulty.easy,
    skill: 0.08,
    prize: 150,
    absentStars: 12,
  ),
  ProEvent(
    id: 'vietnam',
    name: 'Vietnam Open',
    tier: Tier.super100,
    arena: Arena.waterfall,
    level: Difficulty.easy,
    skill: 0.2,
    prize: 250,
    absentStars: 10,
  ),
  ProEvent(
    id: 'swiss',
    name: 'Swiss Open',
    tier: Tier.super300,
    arena: Arena.snow,
    level: Difficulty.medium,
    skill: 0.34,
    prize: 400,
    entryRank: 40,
    absentStars: 6,
  ),
  ProEvent(
    id: 'korea',
    name: 'Korea Open',
    tier: Tier.super500,
    arena: Arena.teaGarden,
    level: Difficulty.medium,
    skill: 0.46,
    prize: 600,
    entryRank: 30,
    absentStars: 3,
  ),
  ProEvent(
    id: 'japan',
    name: 'Japan Open',
    tier: Tier.super750,
    arena: Arena.forest,
    level: Difficulty.hard,
    skill: 0.58,
    prize: 800,
    entryRank: 20,
  ),
  ProEvent(
    id: 'denmark',
    name: 'Denmark Open',
    tier: Tier.super750,
    arena: Arena.village,
    level: Difficulty.hard,
    skill: 0.64,
    prize: 800,
    entryRank: 20,
  ),
  ProEvent(
    id: 'indonesia',
    name: 'Indonesia Open',
    tier: Tier.super1000,
    arena: Arena.teaGarden,
    level: Difficulty.pro,
    skill: 0.74,
    prize: 1200,
    entryRank: 12,
  ),
  ProEvent(
    id: 'china',
    name: 'China Open',
    tier: Tier.super1000,
    arena: Arena.teaGarden,
    level: Difficulty.pro,
    skill: 0.78,
    prize: 1200,
    entryRank: 12,
  ),
  ProEvent(
    id: 'finals',
    name: 'World Tour Finals',
    tier: Tier.finals,
    arena: Arena.village,
    level: Difficulty.pro,
    skill: 0.85,
    prize: 1500,
    entryRank: 8,
  ),
];

class Ranked {
  const Ranked(this.character, this.points);

  final Character character;
  final int points;
}

/// Everyone on the tour, best first. The player's points are the sum of their
/// best result at each event.
class WorldRanking {
  factory WorldRanking.of(Progress progress) {
    final me = progress.character;
    final myPoints = [for (final e in proEvents) progress.rankingPoints(e.id)]
        .fold(0, (a, b) => a + b);
    final rivals =
        <Ranked>[
          for (final o in opponents)
            Ranked(progress.current(o.character), (o.skill * 70000).round()),
          for (final (i, c) in extraPlayers.indexed)
            Ranked(c, 1000 + (extraPlayers.length - 1 - i) * 600),
        ]..removeWhere(
          (r) => r.character.id == me.id || r.character.name == me.name,
        );
    final everyone = [...rivals, Ranked(me, myPoints)]
      ..sort((a, b) => b.points.compareTo(a.points));
    return WorldRanking._(everyone, me);
  }

  const WorldRanking._(this.players, this.me);

  final List<Ranked> players;
  final Character me;

  /// Counted from 1.
  int get myRank => players.indexWhere((r) => r.character.id == me.id) + 1;
  int get myPoints => players[myRank - 1].points;

  bool canEnter(ProEvent event) =>
      event.entryRank == null || myRank <= event.entryRank!;

  /// Who takes part in [event], best first and always including the player.
  List<Character> fieldFor(ProEvent event) {
    final rivals = [
      for (final r in players)
        if (r.character.id != me.id) r.character,
    ];
    final places = event.size - 1;
    final most = rivals.length - places;
    final skipped = event.absentStars < most ? event.absentStars : most;
    final entered = {
      me.id,
      for (final c in rivals.skip(skipped).take(places)) c.id,
    };
    return [
      for (final r in players)
        if (entered.contains(r.character.id)) r.character,
    ];
  }
}
