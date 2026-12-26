import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in const [Size(640, 360), Size(851, 393), Size(1280, 800)]) {
    testWidgets('the selected character is edited from home at $size', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final progress = Progress(await SharedPreferences.getInstance())
        ..selectCharacter(opponents.first.character);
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
                MaterialApp(theme: buildTheme(), home: const HomeScreen()),
          ),
        ),
      );
      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await tester.tap(find.byTooltip('Edit character'));
      await settle();
      expect(find.byTooltip('Reset'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Captain');
      await tester.tap(find.text('Save'));
      await settle();
      expect(progress.character.name, 'Captain');
      expect(find.text('Captain'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit character'));
      await settle();
      await tester.tap(find.byTooltip('Reset'));
      await settle();
      await tester.tap(find.text('Reset'));
      await settle();
      expect(progress.character.name, opponents.first.name);
    });
  }
}
