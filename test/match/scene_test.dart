import 'dart:ui';

import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/domain/athlete.dart';
import 'package:badminton/features/match/domain/court.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton/features/match/scene/arena_model.dart';
import 'package:badminton/features/match/scene/net_model.dart';
import 'package:badminton/features/match/scene/scene_camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart';

void main() {
  test('the net bulges where it is hit and then hangs still again', () {
    final cloth = NetCloth()..push(1.2, 12);
    var bulge = 0.0;
    for (var i = 0; i < 60 * 12 && cloth.isMoving; i++) {
      cloth.update(1 / 60);
      for (var p = 0; p < cloth.points.length; p += 3) {
        expect(cloth.points[p].isFinite, isTrue);
        if (cloth.points[p] > bulge) bulge = cloth.points[p];
      }
    }
    expect(bulge, inInclusiveRange(0.03, 0.6));
    expect(cloth.isMoving, isFalse);
    // The top row is tied to the tape.
    for (var p = 0; p < NetCloth.columns * 3; p++) {
      expect(cloth.points[p], cloth.rest[p]);
    }
  });

  test('painted light is brightest on top and never goes dark', () {
    for (final arena in Arena.values) {
      final light = ArenaLight.of(arena);
      final top = light.on(Vector3(0, 1, 0));
      final below = light.on(Vector3(0, -1, 0));
      expect(top.y, greaterThan(below.y * 2));
      expect(below.y, greaterThan(0));
    }
  });

  test('the camera keeps both players and the shuttle in the picture', () {
    final camera = SceneCamera()..size = const Size(851, 393);
    final engine = MatchEngine()..phase = MatchPhase.rally;
    for (final side in Side.values) {
      engine.athlete(side).x = side.sign * Court.playerMaxX;
    }
    engine.shuttle
      ..x = 0
      ..y = Court.ceiling;
    for (var i = 0; i < 300; i++) {
      camera.follow(engine, 1 / 60);
    }
    final screen = Offset.zero & camera.size;
    for (final Athlete player in [engine.left, engine.right]) {
      expect(screen.contains(camera.view.at(player.x, 0)), isTrue);
      expect(screen.contains(camera.view.at(player.x, 1.8)), isTrue);
    }
    // Below the scoreboard at the top.
    final shuttle = camera.view.at(0, Court.ceiling);
    expect(shuttle.dy, greaterThan(393 * 0.13));
    expect(camera.view.at(0, 0).dy, lessThan(393 * 0.85));
  });

  test(
    '3D turns itself off after two failed starts, until asked for',
    () async {
      SharedPreferences.setMockInitialValues({});
      final progress = Progress(await SharedPreferences.getInstance());
      expect(progress.is3D, isTrue);
      await progress.begin3DStart();
      expect(progress.is3D, isTrue);
      await progress.finish3DStart();
      await progress.begin3DStart();
      await progress.begin3DStart();
      expect(progress.is3D, isFalse);
      progress.set3D(true);
      expect(progress.is3D, isTrue);
    },
  );
}
