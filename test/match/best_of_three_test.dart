import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/character.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/domain/match_setup.dart';
import 'package:badminton/features/match/game/badminton_game.dart';
import 'package:badminton/features/match/ui/match_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in const [Size(640, 360), Size(1280, 800)]) {
    testWidgets('the first to two games wins, and counts once at $size', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'wheelTutorialSeen': true,
        'is3D': false,
      });
      final progress = Progress(await SharedPreferences.getInstance());
      final results = <(int, int)>[];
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
            builder: (_, _) => MaterialApp(
              theme: buildTheme(),
              home: MatchScreen(
                setup: const MatchSetup(
                  title: 'Vietnam Open',
                  leftName: 'You',
                  leftLook: AthleteLook(),
                  rightName: 'Lily',
                  rightLook: AthleteLook(),
                  arena: Arena.waterfall,
                  aiSkill: 0.2,
                  bestOf: 3,
                ),
                onResult: (left, right) => results.add((left, right)),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      Future<void> finish(int left, int right) async {
        final game = tester
            .widget<GameWidget<BadmintonGame>>(
              find.byType(GameWidget<BadmintonGame>),
            )
            .game!;
        game.engine.score
          ..left = left
          ..right = right;
        game.onFinished();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 100));
      }

      await finish(7, 4);
      expect(find.text('Game 1 to You'), findsOneWidget);
      await tester.tap(find.text('Play game 2'));
      await tester.pump(const Duration(milliseconds: 100));
      await finish(5, 7);
      expect(find.text('Game 2 to Lily'), findsOneWidget);
      expect(results, isEmpty);
      expect(progress.wins, 0);
      await tester.tap(find.text('Play game 3'));
      await tester.pump(const Duration(milliseconds: 100));
      await finish(7, 3);
      expect(find.text('You win!'), findsOneWidget);
      expect(find.text('7–4   5–7   7–3'), findsOneWidget);
      expect(results, [(2, 1)]);
      expect(progress.wins, 1);
      expect(progress.matchesLeft(rackets.first), rackets.first.matches - 1);
    });
  }
}
