import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/palette.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/app/widgets.dart';
import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/graphics_quality.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/home/match_options_screen.dart';
import 'package:badminton/features/home/settings_dialog.dart';
import 'package:badminton/features/match/application/match_setups.dart';
import 'package:badminton/features/match/ui/match_screen.dart';
import 'package:badminton/features/shop/shop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Progress> _open(
  WidgetTester tester,
  Size size,
  Widget Function(Progress) page, {
  int coins = 0,
}) async {
  SharedPreferences.setMockInitialValues({
    'coins': coins,
    'wear:classic': rackets.first.matches,
    'wheelTutorialSeen': true,
    'is3D': false,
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
            MaterialApp(theme: buildTheme(), home: page(progress)),
      ),
    ),
  );
  await _settle(tester);
  return progress;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final size in const [Size(640, 360), Size(851, 393), Size(1280, 800)]) {
    testWidgets('each section shows only its own items at $size', (
      tester,
    ) async {
      final progress = await _open(
        tester,
        size,
        (_) => const ShopScreen(),
        coins: 500,
      );
      expect(find.text(rackets.first.name), findsNothing);

      await tester.tap(find.text('Rackets'));
      await _settle(tester);
      expect(find.text('Worn out'), findsOneWidget);
      expect(find.text(allShoes[1].name), findsNothing);
      final repair = rackets.first.repairPrice;
      await tester.tap(find.text('Repair $repair'));
      await _settle(tester);
      expect(progress.isRacketWorn, isFalse);
      expect(progress.coins, 500 - repair);
      expect(find.text('Repair $repair'), findsNothing);

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      await tester.tap(find.text('Dress'));
      await _settle(tester);
      expect(find.text(outfits[1].name), findsOneWidget);
      expect(find.text(rackets.first.name), findsNothing);

      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      await tester.tap(find.text('Shoes'));
      await _settle(tester);
      await tester.tap(find.text('${allShoes[1].price}'));
      await _settle(tester);
      expect(progress.shoes, allShoes[1]);
    });

    testWidgets('an arena is unlocked before a match at $size', (tester) async {
      final progress = await _open(
        tester,
        size,
        (_) => const MatchOptionsScreen(),
        coins: 520,
      );
      final locked = find.textContaining('Pine forest');
      await tester.ensureVisible(locked);
      await _settle(tester);
      await tester.tap(locked);
      await _settle(tester);
      await tester.tap(find.text('Unlock'));
      await _settle(tester);
      expect(progress.ownsArena(Arena.forest), isTrue);
      expect(progress.coins, 20);
      final dear = find.textContaining('Snowy peaks');
      await tester.ensureVisible(dear);
      await _settle(tester);
      await tester.tap(dear);
      await _settle(tester);
      await tester.tap(find.text('Unlock'));
      await _settle(tester);
      expect(progress.ownsArena(Arena.snow), isFalse);
      expect(find.textContaining('Not enough coins'), findsOneWidget);
    });

    testWidgets('the shop sells arenas at $size', (tester) async {
      final progress = await _open(
        tester,
        size,
        (_) => const ShopScreen(),
        coins: 500,
      );
      await tester.tap(find.text('Arenas'));
      await _settle(tester);
      expect(find.text('Village gully'), findsNothing);
      expect(find.text('Tea garden'), findsNothing);
      await tester.tap(find.widgetWithText(PillButton, '500'));
      await _settle(tester);
      expect(progress.ownsArena(Arena.forest), isTrue);
      expect(find.text('Unlocked'), findsOneWidget);
    });

    testWidgets('the graphics quality is picked in the settings at $size', (
      tester,
    ) async {
      final progress = await _open(tester, size, (_) => const SettingsDialog());
      expect(progress.graphics, GraphicsQuality.auto);
      final low = find.text('Low');
      await tester.ensureVisible(low);
      await tester.tap(low);
      await _settle(tester);
      expect(progress.graphics, GraphicsQuality.low);
      expect(find.textContaining('Fastest'), findsOneWidget);
    });

    testWidgets('a shuttle colour is picked in the settings at $size', (
      tester,
    ) async {
      final progress = await _open(tester, size, (_) => const SettingsDialog());
      final yellow = find.bySemanticsLabel('Shuttle 2');
      await tester.ensureVisible(yellow);
      await tester.tap(yellow);
      await _settle(tester);
      expect(progress.shuttleColor, shuttleColors[1]);
    });

    testWidgets('a worn racket is repaired before a match at $size', (
      tester,
    ) async {
      final progress = await _open(
        tester,
        size,
        (progress) => MatchScreen(setup: tourSetup(progress, 0)),
        coins: 40,
      );
      expect(find.text('Your racket is worn out'), findsOneWidget);
      await tester.tap(find.text('Repair ${rackets.first.repairPrice}'));
      await _settle(tester);
      expect(progress.isRacketWorn, isFalse);
      expect(find.text('Your racket is worn out'), findsNothing);
    });
  }

  testWidgets('without coins the match can still be played', (tester) async {
    final progress = await _open(
      tester,
      const Size(851, 393),
      (progress) => MatchScreen(setup: tourSetup(progress, 0)),
    );
    await tester.tap(find.text('Repair ${rackets.first.repairPrice}'));
    await _settle(tester);
    expect(find.textContaining('Not enough coins'), findsOneWidget);
    await tester.tap(find.text('Play anyway'));
    await _settle(tester);
    expect(find.text('Your racket is worn out'), findsNothing);
    expect(progress.isRacketWorn, isTrue);
  });
}
