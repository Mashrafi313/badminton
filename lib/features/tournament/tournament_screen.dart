import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/peer_link.dart';
import '../../core/progress.dart';
import '../bluetooth/lobby_screen.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/domain/match_setup.dart';
import '../match/ui/match_screen.dart';
import 'history_screen.dart';
import 'pro_tour_screen.dart';
import 'tournament.dart';
import 'tournament_progress.dart';
import 'tournament_rewards.dart';
import 'tournament_setup.dart';
import 'trophy.dart';

/// Shows the saved tournament, or the ways to start one.
class TournamentScreen extends StatelessWidget {
  const TournamentScreen({super.key});

  static void _save(Progress progress, Tournament tournament) =>
      progress.setTournament(tournament.encode());

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final tournament = Tournament.tryDecode(
      progress.tournament,
      latest: progress.current,
    );
    if (tournament == null) {
      return const _Start();
    }
    return PageFrame(
      title: tournament.event == null
          ? 'Tournament: ${tournament.difficulty.label}'
          : tournament.name,
      action: IconButton(
        tooltip: 'Tournament history',
        onPressed: () => Navigator.of(context).push(HistoryScreen.route()),
        icon: const Icon(Icons.history_rounded),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: 16.h),
        child: Row(
          spacing: 16.r,
          children: [
            Expanded(flex: 6, child: TournamentProgress(tournament)),
            Expanded(
              flex: 5,
              child: tournament.isOver
                  ? _Champion(
                      tournament,
                      onNew: () => progress.setTournament(null),
                    )
                  : _NextMatch(
                      tournament,
                      onPlay: () => _play(context, progress, tournament),
                      onStop: () => _confirmStop(context, progress),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmStop(BuildContext context, Progress progress) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End this tournament?'),
        content: const Text('All results will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep playing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'End tournament',
              style: TextStyle(color: Palette.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed ?? false) progress.setTournament(null);
  }

  Future<void> _play(
    BuildContext context,
    Progress progress,
    Tournament tournament,
  ) async {
    final index = tournament.next!;
    final fixture = tournament.fixtures[index];
    final home = tournament.entrants[fixture.home];
    final away = tournament.entrants[fixture.away];
    // The person always plays on the left.
    final isSwapped = !home.isPerson;
    final left = isSwapped ? away : home;
    final right = isSwapped ? home : away;

    void record(int leftScore, int rightScore) {
      final updated = tournament
          .record(
            index,
            isSwapped ? rightScore : leftScore,
            isSwapped ? leftScore : rightScore,
          )
          .skipComputerMatches(Random());
      _save(progress, updated);
      if (updated.isOver) finishTournament(progress, updated, DateTime.now());
    }

    var usesTwoPhones = false;
    if (right.isPerson && PeerRoute.available.isNotEmpty) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (_) => const _PhoneChoice(),
      );
      if (choice == null || !context.mounted) return;
      usesTwoPhones = choice;
    }
    await Navigator.of(context).push(
      usesTwoPhones
          ? MaterialPageRoute<void>(
              builder: (_) => LobbyScreen(
                player: left.character,
                friend: right.character,
                points: tournament.matchPoints,
                arena: tournament.arena,
                onResult: record,
              ),
            )
          : MatchScreen.route(
              MatchSetup(
                title: tournament.name,
                leftName: left.character.name,
                // Shop items only count against the computer.
                leftLook: right.isPerson
                    ? left.character.look
                    : progress.dressed(left.character),
                rightName: right.character.name,
                rightLook: right.character.look,
                arena: tournament.arena,
                points: tournament.matchPoints,
                bestOf: tournament.bestOf,
                aiSkill: right.isPerson ? null : tournament.skillOf(right),
                moveAssist: progress.moveAssist,
              ),
              onResult: record,
            ),
    );
  }
}

/// Leads to the professional tour, the player's own tournaments and what was
/// won before.
class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final navigator = Navigator.of(context);
    void begin(Tournament created) {
      TournamentScreen._save(progress, created.skipComputerMatches(Random()));
      navigator.pop();
    }

    void open(Widget page) =>
        navigator.push(MaterialPageRoute<void>(builder: (_) => page));

    final won = progress.trophies.length;
    return PageFrame(
      title: 'Tournament',
      child: Padding(
        padding: EdgeInsets.only(bottom: 16.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16.r,
          children: [
            Expanded(
              child: BigChoice(
                icon: Icons.public_rounded,
                title: 'Pro tour',
                subtitle: 'Real events and a world ranking',
                onTap: () => open(ProTourScreen(onEnter: begin)),
              ),
            ),
            Expanded(
              child: BigChoice(
                icon: Icons.groups_rounded,
                title: 'Your own',
                subtitle: 'Choose the players and rules',
                onTap: () => open(
                  PageFrame(
                    title: 'New tournament',
                    child: TournamentSetup(onCreate: begin),
                  ),
                ),
              ),
            ),
            Expanded(
              child: BigChoice(
                icon: Icons.emoji_events_rounded,
                title: 'History',
                subtitle: won == 1
                    ? '1 tournament won'
                    : '$won tournaments won',
                onTap: () => navigator.push(HistoryScreen.route()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneChoice extends StatelessWidget {
  const _PhoneChoice();

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Palette.ink,
    child: SizedBox(
      width: 560.w,
      height: 220.h,
      child: Padding(
        padding: EdgeInsets.all(16.r),
        child: Row(
          spacing: 16.r,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: BigChoice(
                icon: Icons.phonelink_rounded,
                title: 'Two phones',
                subtitle: 'Each player on their own phone',
                onTap: () => Navigator.of(context).pop(true),
              ),
            ),
            Expanded(
              child: BigChoice(
                icon: Icons.smartphone_rounded,
                title: 'Same phone',
                subtitle: 'Share the screen',
                onTap: () => Navigator.of(context).pop(false),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NextMatch extends StatelessWidget {
  const _NextMatch(
    this.tournament, {
    required this.onPlay,
    required this.onStop,
  });

  final Tournament tournament;
  final VoidCallback onPlay;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final index = tournament.next!;
    final fixture = tournament.fixtures[index];
    final stage = tournament.stageOf(index);
    Widget side(int entrant, {bool facingLeft = false}) => Expanded(
      child: Column(
        children: [
          Expanded(
            child: AthletePreview(
              look: tournament.entrants[entrant].character.look,
              facingLeft: facingLeft,
            ),
          ),
          Text(
            tournament.entrants[entrant].character.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w900),
          ),
          Text(switch (tournament.entrants[entrant]) {
            Entrant(:final seed?) => 'Seed $seed',
            _ when tournament.event != null => 'Unseeded',
            Entrant(isPerson: true) => 'Person',
            _ => 'Computer',
          }, style: const TextStyle(color: Palette.muted)),
        ],
      ),
    );

    return Column(
      children: [
        Text(
          stage == Stage.group
              ? Tournament.groupName(Tournament.groupOf(fixture.home))
              : stage.label,
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.w900,
            color: Palette.gold,
          ),
        ),
        Text(
          switch (stage) {
            Stage.group => 'The best two go through',
            Stage.grandFinal => 'Win the trophy and ${tournament.prize} coins',
            _ => 'Win or go home',
          },
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Palette.muted),
        ),
        SizedBox(height: 6.h),
        Expanded(
          child: Row(
            children: [
              side(fixture.home),
              Text(
                'VS',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: Palette.gold,
                ),
              ),
              side(fixture.away, facingLeft: true),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10.r,
            children: [
              PillButton(
                label: 'Play match',
                icon: Icons.play_arrow_rounded,
                onPressed: onPlay,
              ),
              PillButton(
                label: 'End',
                color: Palette.panelLight,
                onPressed: onStop,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Champion extends StatelessWidget {
  const _Champion(this.tournament, {required this.onNew});

  final Tournament tournament;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final champion = tournament.champion;
    // Only one person enters a professional event.
    final reward = tournament.event == null
        ? null
        : Reward.of(
            tournament,
            tournament.entrants.indexWhere((e) => e.isPerson),
          );
    return Column(
      children: [
        Text(
          '${champion.character.name} is the champion!',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 19.sp, fontWeight: FontWeight.w900),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(child: AthletePreview(look: champion.character.look)),
              Expanded(
                // Shrinks to fit on small phones.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    spacing: 6.h,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.elasticOut,
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Trophy(tournament.difficulty, size: 96.r),
                      ),
                      if (reward != null && !reward.isChampion)
                        Text(
                          'You reached the ${reward.reached.label}',
                          textAlign: TextAlign.center,
                        ),
                      if (champion.isPerson || (reward?.coins ?? 0) > 0) ...[
                        const Text('Prize money'),
                        CoinCount(
                          reward?.coins ?? tournament.prize,
                          prefix: '+',
                        ),
                      ],
                      if (reward != null)
                        Text(
                          '${reward.rankingPoints} ranking points',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Palette.lime,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 8.h),
        PillButton(label: 'New tournament', onPressed: onNew),
      ],
    );
  }
}
