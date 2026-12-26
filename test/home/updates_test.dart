import 'package:badminton/app/app_scope.dart';
import 'package:badminton/app/scaling.dart';
import 'package:badminton/core/game_audio.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/core/updates.dart';
import 'package:badminton/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSource implements ReleaseSource {
  int latestBuild = 9;
  bool isOffline = false;
  bool isDamaged = false;
  int downloads = 0;
  int installs = 0;

  void _connect() {
    if (isOffline) throw Exception('offline');
  }

  @override
  Future<Installed> installed() async => (build: 8, version: '1.4.0');

  @override
  Future<Release> latest() async {
    _connect();
    return Release(
      build: latestBuild,
      version: '1.5.0',
      notes: 'New things',
      sha256: '',
    );
  }

  @override
  Future<void> download(Release release, void Function(double) report) async {
    _connect();
    downloads++;
    report(1);
  }

  @override
  Future<bool> install(Release release) async {
    installs++;
    return !isDamaged;
  }
}

void main() {
  late _FakeSource source;
  late Updates updates;

  setUp(() {
    source = _FakeSource();
    updates = Updates(source);
  });

  test('offers only newer builds', () async {
    for (final build in [7, 8]) {
      source.latestBuild = build;
      await updates.check();
      expect(updates.stage, UpdateStage.current);
      expect(updates.release, isNull);
    }
    source.latestBuild = 9;
    await updates.check();
    expect(updates.stage, UpdateStage.available);
  });

  test('can check again after being offline', () async {
    source.isOffline = true;
    await updates.check();
    expect(updates.hasFailed, isTrue);
    expect(updates.installed!.version, '1.4.0');
    source.isOffline = false;
    await updates.check();
    expect(updates.stage, UpdateStage.available);
    expect(updates.hasFailed, isFalse);
  });

  test('installs again without a second download', () async {
    await updates.check();
    await updates.install();
    expect(updates.stage, UpdateStage.ready);
    await updates.install();
    expect((source.downloads, source.installs), (1, 2));
  });

  test('downloads again when the file was damaged', () async {
    source.isDamaged = true;
    await updates.check();
    await updates.install();
    expect(updates.hasFailed, isTrue);
    source.isDamaged = false;
    await updates.install();
    expect(updates.stage, UpdateStage.ready);
    expect(source.downloads, 2);
  });

  for (final size in const [Size(640, 360), Size(851, 393)]) {
    testWidgets('home offers the update at $size', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final progress = Progress(await SharedPreferences.getInstance());
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          progress: progress,
          audio: const SilentAudio(),
          updates: updates,
          child: ScreenUtilInit(
            designSize: designSize,
            fontSizeResolver: scaleText,
            builder: (_, _) => const MaterialApp(home: HomeScreen()),
          ),
        ),
      );
      expect(find.text('Update'), findsNothing);
      await updates.check();
      await tester.pump();
      expect(find.text('Version 1.4.0'), findsOneWidget);
      await tester.tap(find.text('Update'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Version 1.5.0 is here'), findsOneWidget);
      await tester.tap(find.text('Update now'));
      await tester.pump();
      expect(source.installs, 1);
      await tester.tap(find.text('Later'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip('Settings'));
      await tester.pump(const Duration(seconds: 1));
      // On the home screen and in the settings.
      expect(find.text('Version 1.4.0', skipOffstage: false), findsNWidgets(2));
    });
  }
}
