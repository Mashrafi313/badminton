import 'dart:math';

import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/ui/setups.dart';
import 'package:badminton/features/tournament/tournament.dart';
import 'package:badminton/features/tournament/tournament_screen.dart';
import 'package:badminton/features/tournament/trophy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stops at the first match of [until], or plays to the end.
Tournament _playTo(Stage? until) {
  final random = Random(4);
  var t = Tournament.create(
    entrants: [
      for (final (i, o) in opponents.indexed)
        Entrant(o.character, isPerson: i == 0),
    ],
    size: 32,
    difficulty: Difficulty.hard,
    matchPoints: 7,
    pointsPerWin: 3,
    random: random,
  ).skipComputerMatches(random);
  while (!t.isOver && t.stageOf(t.next!) != until) {
    final f = t.fixtures[t.next!];
    t =
        (t.entrants[f.home].isPerson
                ? t.record(t.next!, 7, 3)
                : t.record(t.next!, 3, 7))
            .skipComputerMatches(random);
  }
  return t;
}

void main() {
  Future<Progress> pump(
    WidgetTester tester,
    Size size, {
    Tournament? saved,
    List<String> trophies = const [],
  }) async {
    SharedPreferences.setMockInitialValues({
      'tournament': ?saved?.encode(),
      'trophies': trophies,
    });
    final progress = Progress(await SharedPreferences.getInstance());
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        progress: progress,
        audio: const SilentAudio(),
        child: ScreenUtilInit(
          designSize: designSize,
          fontSizeResolver: scaleText,
          builder: (_, _) =>
              MaterialApp(theme: buildTheme(), home: const TournamentScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    return progress;
  }

  for (final size in const [Size(640, 360), Size(851, 393), Size(1280, 800)]) {
    final name = '${size.width.round()}x${size.height.round()}';

    testWidgets('setup fits $name and starts a tournament', (tester) async {
      final progress = await pump(
        tester,
        size,
        trophies: ['easy', 'easy', 'pro'],
      );
      expect(find.byType(TrophyShelf), findsOneWidget);
      expect(find.text('Easy ×2'), findsOneWidget);
      await tester.tap(find.text('Start tournament'));
      await tester.pump(const Duration(seconds: 1));
      expect(
        Tournament.tryDecode(progress.tournament)!.entrants,
        hasLength(32),
      );
      expect(find.text('The best two go through'), findsOneWidget);
    });

    testWidgets('every stage fits $name', (tester) async {
      await pump(tester, size, saved: _playTo(Stage.group));
      expect(find.textContaining('Group '), findsWidgets);
      await pump(tester, size, saved: _playTo(Stage.quarterfinal));
      expect(find.text('Win or go home'), findsOneWidget);
    });

    testWidgets('the champion gets a trophy on $name', (tester) async {
      await pump(tester, size, saved: _playTo(null));
      expect(find.byType(Trophy), findsOneWidget);
      expect(find.text('+900'), findsOneWidget);
    });
  }

  testWidgets('winning keeps the trophy and pays the prize', (tester) async {
    final progress = await pump(tester, const Size(851, 393));
    progress.winTournament(level: 'hard', prize: 900);
    expect(progress.trophies, ['hard']);
    expect(progress.coins, 900);
  });
}
