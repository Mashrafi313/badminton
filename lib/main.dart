import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_scope.dart';
import 'app/palette.dart';
import 'app/scaling.dart';
import 'core/game_audio.dart';
import 'core/progress.dart';
import 'core/updates.dart';
import 'features/home/home_screen.dart';
import 'features/match/scene/match_scene.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final progress = Progress(await SharedPreferences.getInstance());
  final audio = PooledAudio(isEnabled: () => progress.sound);
  final updates = GitHubReleases.isAvailable ? Updates(GitHubReleases()) : null;
  Graphics3D.rememberLimitIn(progress);
  runApp(BadmintonApp(progress: progress, audio: audio, updates: updates));
  unawaited(updates?.check());
  if (progress.is3D) unawaited(_warmUp3D(progress));
  // Sounds load behind the menu so they don't delay the first frame.
  await audio.load();
}

/// A phone that can't cope with 3D gets the 2D game after two failed starts.
Future<void> _warmUp3D(Progress progress) async {
  await progress.begin3DStart();
  await Graphics3D.start();
  await Future<void>.delayed(const Duration(seconds: 3));
  await progress.finish3DStart();
}

class BadmintonApp extends StatelessWidget {
  const BadmintonApp({
    required this.progress,
    required this.audio,
    this.updates,
    super.key,
  });

  final Progress progress;
  final GameAudio audio;
  final Updates? updates;

  @override
  Widget build(BuildContext context) => AppScope(
    progress: progress,
    audio: audio,
    updates: updates,
    child: ScreenUtilInit(
      designSize: designSize,
      fontSizeResolver: scaleText,
      builder: (_, _) => MaterialApp(
        title: 'Badminton',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        // Large system text is respected up to what the screens can hold.
        builder: (_, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: child!,
        ),
        home: const HomeScreen(),
      ),
    ),
  );
}
