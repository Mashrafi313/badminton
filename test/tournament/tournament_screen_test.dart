import 'dart:math';

import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/domain/difficulty.dart';
import 'package:badminton/features/tournament/pro_tour.dart';
import 'package:badminton/features/tournament/tournament.dart';
import 'package:badminton/features/tournament/tournament_rewards.dart';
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

/// Loses the first match of the Vietnam Open.
Tournament _lostEvent(Progress progress) {
  final ranking = WorldRanking.of(progress);
  final random = Random(2);
  var t = Tournament.forEvent(
    proEvents[1],
    field: ranking.fieldFor(proEvents[1]),
    me: ranking.me,
    matchPoints: 7,
    random: random,
  ).skipComputerMatches(random);
  while (!t.isOver) {
    final f = t.fixtures[t.next!];
    t =
        (t.entrants[f.home].isPerson
                ? t.record(t.next!, 1, 2)
                : t.record(t.next!, 2, 1))
            .skipComputerMatches(random);
  }
  return t;
}

Future<void> _chooseArena(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.text('Choose the arena'), findsOneWidget);
  await tester.ensureVisible(find.text(name).last);
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text(name).last);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  Future<Progress> pump(
    WidgetTester tester,
    Size size, {
    Tournament? saved,
    List<String> trophies = const [],
    int coins = 0,
  }) async {
    SharedPreferences.setMockInitialValues({
      'tournament': ?saved?.encode(),
      'trophies': trophies,
      'coins': coins,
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
      await tester.tap(find.text('History'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TrophyShelf), findsOneWidget);
      expect(find.text('Easy ×2'), findsOneWidget);
      expect(find.text('tournaments won of 3 played'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Your own'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Start tournament'));
      await _chooseArena(tester, 'Tea garden');
      expect(Tournament.tryDecode(progress.tournament)!.arena, Arena.teaGarden);
      expect(
        Tournament.tryDecode(progress.tournament)!.entrants,
        hasLength(32),
      );
      expect(find.text('The best two go through'), findsOneWidget);
    });

    testWidgets('a pro event is entered and ends on $name', (tester) async {
      final progress = await pump(tester, size);
      await tester.tap(find.text('Pro tour'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('World number 45'), findsOneWidget);
      await tester.tap(find.text('Enter').first);
      await _chooseArena(tester, 'Tea garden');
      final entered = Tournament.tryDecode(progress.tournament)!;
      expect(entered.arena, Arena.teaGarden);
      expect(entered.event, proEvents.first);
      expect(find.text('Bangladesh International'), findsOneWidget);

      final lost = _lostEvent(progress);
      finishTournament(progress, lost, DateTime(2026, 12, 26));
      progress.setTournament(lost.encode());
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('You reached the Round of 32'), findsOneWidget);
      await tester.tap(find.byTooltip('Tournament history'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Vietnam Open'), findsOneWidget);
      expect(find.text('You: Round of 32'), findsOneWidget);
      expect(find.textContaining('26 Dec 2026'), findsOneWidget);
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

  testWidgets('a locked arena is paid for before the tournament', (
    tester,
  ) async {
    final progress = await pump(tester, const Size(851, 393), coins: 520);
    await tester.tap(find.text('Pro tour'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Enter').first);
    await _chooseArena(tester, 'Snowy peaks');
    await tester.tap(find.text('Unlock'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Not enough coins'), findsOneWidget);
    expect(progress.tournament, isNull);

    await _chooseArena(tester, 'Pine forest');
    await tester.tap(find.text('Unlock'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(progress.coins, 20);
    expect(Tournament.tryDecode(progress.tournament)!.arena, Arena.forest);
  });

  testWidgets('going back from the arenas starts nothing', (tester) async {
    final progress = await pump(tester, const Size(640, 360));
    await tester.tap(find.text('Your own'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Start tournament'));
    await _chooseArena(tester, 'Back');
    expect(progress.tournament, isNull);
    expect(find.text('Start tournament'), findsOneWidget);
  });

  testWidgets('winning keeps the trophy and pays the prize', (tester) async {
    final progress = await pump(tester, const Size(851, 393));
    progress.winTournament(level: 'hard', prize: 900);
    expect(progress.trophies, ['hard']);
    expect(progress.coins, 900);
  });
}
