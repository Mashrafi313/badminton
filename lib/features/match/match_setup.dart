import '../../core/catalog.dart';
import '../../core/character.dart';
import 'domain/match_engine.dart';

/// Everything chosen before a match starts.
class MatchSetup {
  const MatchSetup({
    required this.title,
    required this.leftName,
    required this.leftLook,
    required this.rightName,
    required this.rightLook,
    required this.arena,
    this.mode = MatchMode.versus,
    this.points = 7,
    this.bestOf = 1,
    this.aiSkill,
    this.tourIndex,
    this.moveAssist = false,
    this.isRemote = false,
    this.rivalMoveAssist,
  });

  final String title;
  final String leftName;
  final AthleteLook leftLook;
  final String rightName;
  final AthleteLook rightLook;
  final Arena arena;
  final MatchMode mode;
  final int points;

  /// How many games a match can take, such as three for professionals.
  final int bestOf;
  int get gamesToWin => bestOf ~/ 2 + 1;

  /// Null when a second person plays the right side.
  final double? aiSkill;
  final int? tourIndex;
  final bool moveAssist;

  /// The opponent is a person on another phone.
  final bool isRemote;
  final bool? rivalMoveAssist;

  /// Two people share this screen.
  bool get isTwoPlayer => aiSkill == null && !isRemote;
}

/// How a match against the computer ended, seen from the left player.
class MatchResult {
  const MatchResult({
    required this.won,
    required this.stars,
    required this.coins,
  });

  factory MatchResult.of(MatchSetup setup, MatchEngine engine) {
    if (setup.isTwoPlayer) {
      return const MatchResult(won: false, stars: 0, coins: 20);
    }
    if (setup.mode == MatchMode.endless) {
      return MatchResult(won: false, stars: 0, coins: engine.endlessScore);
    }
    final score = engine.score;
    final won = score.left > score.right;
    if (!won) return const MatchResult(won: false, stars: 0, coins: 10);
    final share = score.right / score.target;
    final stars = share <= 0.3
        ? 3
        : share <= 0.65
        ? 2
        : 1;
    final coins = 30 + ((setup.aiSkill ?? 0.2) * 70).round() + stars * 10;
    return MatchResult(won: true, stars: stars, coins: coins);
  }

  final bool won;
  final int stars;
  final int coins;
}

/// Turns simulation speed into the kind of number seen on TV.
int displaySpeed(double metresPerSecond) => (metresPerSecond * 10.7).round();
