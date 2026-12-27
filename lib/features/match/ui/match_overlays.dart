import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../app/app_scope.dart';
import '../../../app/palette.dart';
import '../../../app/widgets.dart';
import '../../bluetooth/peer_match.dart';
import '../../shop/racket_care.dart';
import '../domain/match_engine.dart';
import '../domain/match_setup.dart';

class _Panel extends StatelessWidget {
  const _Panel({required this.children, this.width = 440});

  final List<Widget> children;
  final double width;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xB3060F1A),
    child: SafeArea(
      minimum: EdgeInsets.all(8.r),
      // Shrinks on small phones, so the buttons are always in view.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          width: width.w,
          padding: EdgeInsets.all(20.r),
          decoration: BoxDecoration(
            color: Palette.panel,
            borderRadius: BorderRadius.circular(24.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14.r,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 30.sp,
      fontWeight: FontWeight.w900,
      fontStyle: FontStyle.italic,
    ),
  );
}

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({
    required this.onResume,
    required this.onRestart,
    required this.onQuit,
    this.peer,
    super.key,
  });

  final VoidCallback onResume;

  /// Null hides the button, as in a match between two phones.
  final VoidCallback? onRestart;
  final VoidCallback onQuit;

  /// The other phone, whose voice can be turned off here.
  final PeerMatch? peer;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return _Panel(
      children: [
        const _Title('Paused'),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20.r,
          children: [
            _Toggle('Sound', progress.sound, progress.setSound),
            _Toggle('Commentary', progress.commentary, progress.setCommentary),
            _Toggle('Vibration', progress.haptics, progress.setHaptics),
            if (peer case final peer? when peer.canTalk)
              ListenableBuilder(
                listenable: peer,
                builder: (_, _) => _Toggle(
                  "Friend's voice",
                  !peer.isFriendMuted,
                  (on) => peer.muteFriend(!on),
                ),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10.r,
          runSpacing: 10.h,
          children: [
            PillButton(
              label: 'Resume',
              icon: Icons.play_arrow_rounded,
              onPressed: onResume,
            ),
            if (onRestart != null)
              PillButton(
                label: 'Restart',
                color: Palette.panelLight,
                onPressed: onRestart,
              ),
            PillButton(
              label: 'Quit',
              color: Palette.panelLight,
              onPressed: onQuit,
            ),
          ],
        ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.label, this.value, this.onChanged);

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8.r,
      children: [
        Text(label, style: TextStyle(fontSize: 16.sp)),
        SizedBox(
          height: 44.h,
          child: FittedBox(
            child: Switch(value: value, onChanged: onChanged),
          ),
        ),
      ],
    ),
  );
}

/// Shown before a match when the racket has worn out.
class WornRacketOverlay extends StatelessWidget {
  const WornRacketOverlay({
    required this.onRepaired,
    required this.onPlay,
    super.key,
  });

  final VoidCallback onRepaired;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) => _Panel(
    children: [
      const _Title('Your racket is worn out'),
      Text(
        'Shots are weaker and harder to aim until you repair it.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16.sp, color: Palette.muted),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 10.r,
        runSpacing: 10.h,
        children: [
          RepairButton(
            racket: AppScope.progressOf(context).racket,
            onRepaired: onRepaired,
          ),
          PillButton(
            label: 'Play anyway',
            color: Palette.panelLight,
            onPressed: onPlay,
          ),
        ],
      ),
    ],
  );
}

class TutorialOverlay extends StatelessWidget {
  const TutorialOverlay({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => _Panel(
    width: 720,
    children: [
      const _Title('How to play'),
      const _TipRow(
        _Tip(
          Icons.open_with_rounded,
          Palette.text,
          'Left oval: run and jump',
          'Slide left or right to run. Push up or tap the top to jump. '
              'The blue bar shows how fresh you are.',
        ),
        _Tip(
          Icons.pie_chart_rounded,
          Palette.sky,
          'Right wheel: your shots',
          'Tap a part or slide to it. Clear goes far, Drop falls short. '
              'Close to the net, Drop is a net shot.',
        ),
      ),
      const _TipRow(
        _Tip(
          Icons.bolt_rounded,
          Palette.orange,
          'Smash',
          'Use it when the shuttle is high. A full power bar makes it a super '
              'smash.',
        ),
        _Tip(
          Icons.auto_awesome_rounded,
          Palette.violet,
          'Trick',
          'Fools your opponent, but goes wrong easily if your timing is bad.',
        ),
      ),
      PillButton(label: 'Start', onPressed: onDone),
    ],
  );
}

class _TipRow extends StatelessWidget {
  const _TipRow(this.first, this.second);

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 24.r,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );
}

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.color, this.title, this.body);

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 14.r,
    children: [
      Icon(icon, color: color, size: 32.r),
      Expanded(
        child: Text.rich(
          TextSpan(
            text: '$title\n',
            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
            children: [
              TextSpan(
                text: body,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w400,
                  color: Palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// The score of each game, such as 7–4  5–7  7–3.
String _listGames(List<(int, int)> games) =>
    [for (final (left, right) in games) '$left–$right'].join('   ');

/// Shown between the games of a longer match.
class IntervalOverlay extends StatelessWidget {
  const IntervalOverlay({
    required this.setup,
    required this.games,
    required this.onNext,
    super.key,
  });

  final MatchSetup setup;
  final List<(int, int)> games;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final (left, right) = games.last;
    final winner = left > right ? setup.leftName : setup.rightName;
    return _Panel(
      children: [
        _Title('Game ${games.length} to $winner'),
        Text(
          _listGames(games),
          style: TextStyle(fontSize: 36.sp, fontWeight: FontWeight.w900),
        ),
        Text(
          'First to win ${setup.gamesToWin} games wins the match',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16.sp, color: Palette.muted),
        ),
        PillButton(
          label: 'Play game ${games.length + 1}',
          icon: Icons.play_arrow_rounded,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class ResultOverlay extends StatelessWidget {
  const ResultOverlay({
    required this.games,
    required this.setup,
    required this.engine,
    required this.result,
    required this.isRecord,
    required this.onAgain,
    required this.onLeave,
    this.onNext,
    super.key,
  });

  /// The score of every game played.
  final List<(int, int)> games;
  final MatchSetup setup;
  final MatchEngine engine;
  final MatchResult result;
  final bool isRecord;

  /// Null when the result is final, as in a tournament.
  final VoidCallback? onAgain;
  final VoidCallback onLeave;
  final VoidCallback? onNext;

  String get _headline {
    if (setup.mode == MatchMode.endless) {
      return isRecord ? 'New best!' : 'Nice run';
    }
    if (setup.isTwoPlayer) {
      final leftWon = engine.score.left > engine.score.right;
      return '${leftWon ? setup.leftName : setup.rightName} wins!';
    }
    return result.won ? 'You win!' : '${setup.rightName} wins';
  }

  @override
  Widget build(BuildContext context) {
    final endless = setup.mode == MatchMode.endless;
    return _Panel(
      children: [
        _Title(_headline),
        if (result.won) StarRow(result.stars, size: 44.r),
        Text(
          endless
              ? '${engine.endlessScore}'
              : games.length > 1
              ? _listGames(games)
              : '${engine.score.left} : ${engine.score.right}',
          style: TextStyle(fontSize: 44.sp, fontWeight: FontWeight.w900),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20.r,
          runSpacing: 6.h,
          children: [
            Text(
              'Longest rally ${engine.longestRally}',
              style: TextStyle(fontSize: 15.sp, color: Palette.muted),
            ),
            if (engine.topSmashSpeed > 0)
              Text(
                'Top smash ${displaySpeed(engine.topSmashSpeed)} km/h',
                style: TextStyle(fontSize: 15.sp, color: Palette.muted),
              ),
            if (result.coins > 0) CoinCount(result.coins, prefix: '+'),
          ],
        ),
        if (!setup.isTwoPlayer) const RacketNotice(warnsEarly: true),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10.r,
          runSpacing: 10.h,
          children: [
            if (onNext != null)
              PillButton(
                label: 'Next opponent',
                icon: Icons.arrow_forward_rounded,
                onPressed: onNext,
              ),
            if (onAgain != null)
              PillButton(
                label: 'Play again',
                icon: Icons.replay_rounded,
                color: onNext == null ? Palette.lime : Palette.panelLight,
                onPressed: onAgain,
              ),
            PillButton(
              label: onAgain == null ? 'Continue' : 'Leave',
              color: onAgain == null ? Palette.lime : Palette.panelLight,
              onPressed: onLeave,
            ),
          ],
        ),
      ],
    );
  }
}

class LostOverlay extends StatelessWidget {
  const LostOverlay({required this.onLeave, super.key});

  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) => _Panel(
    children: [
      const _Title('Your friend left'),
      Text(
        'The connection to the other phone has ended.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16.sp, color: Palette.muted),
      ),
      PillButton(label: 'OK', onPressed: onLeave),
    ],
  );
}
