import '../../core/progress.dart';
import 'tournament.dart';
import 'tournament_record.dart';

/// What a person takes home from a finished tournament.
class Reward {
  const Reward({
    required this.reached,
    required this.isChampion,
    required this.coins,
    required this.rankingPoints,
  });

  /// Only professional events pay for more than the title.
  factory Reward.of(Tournament t, int entrant) {
    final isChampion = t.fixtures.last.winner == entrant;
    final reached = t.reachedBy(entrant);
    final event = t.event;
    return Reward(
      reached: reached,
      isChampion: isChampion,
      coins: isChampion
          ? t.prize
          : event == null
          ? 0
          : (event.prize * reached.prize).round(),
      rankingPoints: event == null
          ? 0
          : (event.tier.points * (isChampion ? 1 : reached.points)).round(),
    );
  }

  final Stage reached;
  final bool isChampion;
  final int coins;
  final int rankingPoints;
}

/// Pays the prizes and writes the result into the history. Only once per
/// tournament, right when it ends.
void finishTournament(Progress progress, Tournament t, DateTime date) {
  progress.addToHistory(TournamentRecord.of(t, date).encode());
  for (final (i, entrant) in t.entrants.indexed) {
    if (!entrant.isPerson) continue;
    final reward = Reward.of(t, i);
    if (reward.isChampion) {
      progress.winTournament(level: t.difficulty.name, prize: reward.coins);
    } else if (reward.coins > 0) {
      progress.addCoins(reward.coins);
    }
    if (t.event case final event?) {
      progress.raiseRanking(event.id, reward.rankingPoints);
    }
  }
}
