import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/internet_link.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/bluetooth/lobby_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Run with --dart-define=RELAY_URL=ws://localhost:1 to include these.
void main() {
  for (final size in const [Size(640, 360), Size(1280, 800)]) {
    testWidgets('internet play is offered and fits $size', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final name in const ['badminton/wifi', 'badminton/wifi/events']) {
        messenger.setMockMethodCallHandler(
          MethodChannel(name),
          (_) async => null,
        );
      }
      SharedPreferences.setMockInitialValues({'is3D': false});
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
                MaterialApp(theme: buildTheme(), home: const LobbyScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Play anyone'), findsNothing);
      await tester.tap(find.text('Internet'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Play anyone'), findsOneWidget);
      await tester.tap(find.text('Join'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), 'abcde');
      await tester.tap(find.widgetWithText(TextButton, 'Join'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TextField), findsNothing);
      // Nothing answers in a test, so it gives up.
      await tester.pump(const Duration(seconds: 16));
      expect(find.text('Could not connect'), findsOneWidget);
    }, skip: !InternetLink.isAvailable);
  }
}
