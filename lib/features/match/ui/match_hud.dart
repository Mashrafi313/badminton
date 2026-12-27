import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../app/palette.dart';
import '../../../app/scaling.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import '../domain/match_setup.dart';
import '../game/badminton_game.dart';
import 'match_controls.dart';

/// Score, power gauges and announcements above the court.
class MatchHud extends StatelessWidget {
  const MatchHud({
    required this.setup,
    required this.data,
    required this.onPause,
    this.gamesWon = const (0, 0),
    super.key,
  });

  /// Games won so far by the left and right player.
  final (int, int) gamesWon;
  final MatchSetup setup;
  final HudData data;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final endless = setup.mode == MatchMode.endless;
    final serving = data.phase == MatchPhase.serving;
    final humanServes = data.server == Side.left || setup.isTwoPlayer;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.topLeft,
                child: _PlayerPlate(
                  name: setup.leftName,
                  color: setup.leftLook.shirt,
                  energy: data.leftEnergy,
                  stamina: data.leftStamina,
                ),
              ),
            ),
            endless
                ? _EndlessBoard(score: data.endlessScore, lives: data.lives)
                : _ScoreBoard(
                    data: data,
                    games: setup.bestOf > 1 ? gamesWon : null,
                  ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8.r,
                children: [
                  Flexible(
                    child: _PlayerPlate(
                      name: setup.rightName,
                      color: setup.rightLook.shirt,
                      energy: data.rightEnergy,
                      stamina: data.rightStamina,
                      alignEnd: true,
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Pause',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x99081726),
                      foregroundColor: Palette.text,
                      minimumSize: tapSize,
                    ),
                    onPressed: onPause,
                    icon: const Icon(Icons.pause_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 6.h),
        if (serving && humanServes)
          _Chip(
            setup.isTwoPlayer
                ? '${data.server == Side.left ? setup.leftName : setup.rightName} '
                      'to serve'
                : 'Your serve: Clear goes long, Drop goes short',
          ),
        if (data.isReplay) const _Chip('Replay: tap any shot to skip'),
        if (!data.isReplay &&
            data.banner != null &&
            data.phase == MatchPhase.pointOver)
          FittedBox(fit: BoxFit.scaleDown, child: _Banner(data.banner!)),
        // With two sets of controls there is no room at the bottom.
        if (setup.isTwoPlayer)
          if (data.caption case final caption?) _Caption(caption),
      ],
    );
  }
}

/// Commentary and the rally count, clear of the shuttle's flight.
class MatchTicker extends StatelessWidget {
  const MatchTicker({required this.data, super.key});

  /// Twice the wider control plus some air, to stay centred between them.
  static double get _controlsWidth =>
      2 * (MatchControls.padSize().width + 16.w);

  final HudData data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => SizedBox(
      width: math.max(120.w, box.maxWidth - _controlsWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6.r,
        children: [
          if (data.caption case final caption?)
            FittedBox(fit: BoxFit.scaleDown, child: _Caption(caption)),
          if (data.phase == MatchPhase.rally && data.rally >= 4)
            _Chip('Rally ${data.rally}'),
        ],
      ),
    ),
  );
}

class _PlayerPlate extends StatelessWidget {
  const _PlayerPlate({
    required this.name,
    required this.color,
    required this.energy,
    required this.stamina,
    this.alignEnd = false,
  });

  final String name;
  final Color color;
  final int energy;
  final int stamina;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final full = energy >= BadmintonGame.energySteps;
    return Container(
      width: 150.w,
      padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 8.h),
      decoration: BoxDecoration(
        color: const Color(0x99081726),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        spacing: 5.r,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6.r,
            children: [
              CircleAvatar(radius: 5.r, backgroundColor: color),
              Flexible(
                child: Text(
                  full ? 'Super smash!' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: full ? Palette.gold : Palette.text,
                  ),
                ),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: energy / BadmintonGame.energySteps,
            minHeight: 7.h,
            borderRadius: BorderRadius.circular(4.r),
            backgroundColor: const Color(0x40FFFFFF),
            color: full ? Palette.gold : Palette.orange,
            semanticsLabel: '$name power',
          ),
          LinearProgressIndicator(
            value: stamina / BadmintonGame.energySteps,
            minHeight: 4.h,
            borderRadius: BorderRadius.circular(4.r),
            backgroundColor: const Color(0x40FFFFFF),
            color: stamina < BadmintonGame.energySteps * 0.3
                ? Palette.red
                : Palette.sky,
            semanticsLabel: '$name stamina',
          ),
        ],
      ),
    );
  }
}

class _ScoreBoard extends StatelessWidget {
  const _ScoreBoard({required this.data, this.games});

  final HudData data;

  /// Null when the match is a single game.
  final (int, int)? games;

  Widget _games(int won) => Text(
    '$won',
    semanticsLabel: '$won games won',
    style: TextStyle(
      fontSize: 18.sp,
      fontWeight: FontWeight.w900,
      color: Palette.gold,
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 2),
    decoration: BoxDecoration(
      color: Palette.ink,
      borderRadius: BorderRadius.circular(14.r),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (games case (final left, _)?) _games(left),
        _ServeDot(visible: data.server == Side.left),
        _Digits(data.left),
        Text(
          ':',
          style: TextStyle(fontSize: 24.sp, color: Palette.muted),
        ),
        _Digits(data.right),
        _ServeDot(visible: data.server == Side.right),
        if (games case (_, final right)?) _games(right),
      ],
    ),
  );
}

class _ServeDot extends StatelessWidget {
  const _ServeDot({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 4.r,
    backgroundColor: visible ? Palette.lime : Colors.transparent,
  );
}

class _Digits extends StatelessWidget {
  const _Digits(this.value);

  final int value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48.w,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: Text(
        '$value',
        key: ValueKey(value),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 32.sp,
          fontWeight: FontWeight.w900,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

class _EndlessBoard extends StatelessWidget {
  const _EndlessBoard({required this.score, required this.lives});

  final int score;
  final int lives;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 2),
    decoration: BoxDecoration(
      color: Palette.ink,
      borderRadius: BorderRadius.circular(14.r),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Digits(score),
        SizedBox(width: 6.w),
        Semantics(
          label: '$lives lives left',
          child: Row(
            children: [
              for (var i = 0; i < MatchEngine.startingLives; i++)
                Icon(
                  i < lives
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20.r,
                  color: i < lives ? Palette.red : Palette.muted,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 5.h),
    decoration: BoxDecoration(
      color: const Color(0xB3081726),
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700),
    ),
  );
}

/// Big, plain words that young readers can follow at a glance.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxWidth: 270.w),
    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
    decoration: BoxDecoration(
      color: Palette.gold,
      borderRadius: BorderRadius.circular(18.r),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.w900,
        color: Palette.ink,
      ),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.4, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 40.sp,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        color: Colors.white,
        shadows: const [
          Shadow(offset: Offset(0, 3), blurRadius: 6, color: Color(0xCC081726)),
        ],
      ),
    ),
  );
}
