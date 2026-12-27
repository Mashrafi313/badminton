import 'dart:ui';

import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/graphics_quality.dart';
import 'package:badminton/core/phone_power.dart';
import 'package:badminton/core/progress.dart';
import 'package:badminton/features/match/scene/arena_light.dart';
import 'package:badminton/features/match/scene/match_scene.dart';
import 'package:badminton/features/match/scene/nature.dart';
import 'package:badminton/features/match/scene/solid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart';

const _green = Color(0xFF4C8F3F);

void main() {
  test('auto draws what suits the phone, and any other choice is kept', () {
    const suited = GraphicsProfile.low;
    expect(GraphicsQuality.auto.profile(suited: suited), suited);
    expect(GraphicsQuality.high.profile(suited: suited), GraphicsProfile.high);
  });

  test('stronger phones get better graphics', () {
    GraphicsProfile android(int memory, {int tested = 0, int chip = 0}) =>
        PhonePower(
          hasSmoothEdges: true,
          memoryMb: memory,
          performanceClass: tested,
          vulkanLevel: chip,
        ).profile;
    expect(android(1900), GraphicsProfile.low);
    expect(android(3600, chip: 1), GraphicsProfile.medium);
    expect(android(7600), GraphicsProfile.medium);
    expect(android(7600, chip: 1), GraphicsProfile.high);
    expect(android(5600, tested: 33, chip: 1), GraphicsProfile.high);
    expect(android(11500, tested: 34, chip: 1), GraphicsProfile.ultra);

    GraphicsProfile iPhone(int memory) =>
        PhonePower(hasSmoothEdges: true, memoryMb: memory).profile;
    expect(iPhone(2900), GraphicsProfile.medium);
    expect(iPhone(5700), GraphicsProfile.high);
    expect(iPhone(7600), GraphicsProfile.ultra);
  });

  test('a phone without modern graphics never gets real shadows', () {
    for (final memory in [null, 3000, 12000]) {
      final power = PhonePower(hasSmoothEdges: false, memoryMb: memory);
      expect(power.profile, GraphicsProfile.medium);
    }
    expect(
      const PhonePower(hasSmoothEdges: true, isLowMemory: true).profile,
      GraphicsProfile.low,
    );
  });

  test('a phone that says nothing is judged by its graphics alone', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final power = await PhonePower.read(hasSmoothEdges: true);
    expect(power.memoryMb, isNull);
    expect(power.profile, GraphicsProfile.high);
  });

  test('a struggle lowers auto until it is chosen again', () async {
    SharedPreferences.setMockInitialValues({});
    final progress = Progress(await SharedPreferences.getInstance());
    Graphics3D.rememberLimitIn(progress);
    Graphics3D.rememberStruggle(GraphicsProfile.medium);
    expect(progress.graphicsLimit, GraphicsProfile.low);
    expect(Graphics3D.profileFor(GraphicsQuality.auto), GraphicsProfile.low);
    progress.setGraphics(GraphicsQuality.auto);
    expect(progress.graphicsLimit, isNull);
    expect(Graphics3D.suited, GraphicsProfile.medium);
  });

  test('the chosen quality is remembered, and nonsense means auto', () async {
    SharedPreferences.setMockInitialValues({'graphics': 'gone'});
    final prefs = await SharedPreferences.getInstance();
    expect(Progress(prefs).graphics, GraphicsQuality.auto);
    Progress(prefs).setGraphics(GraphicsQuality.ultra);
    expect(Progress(prefs).graphics, GraphicsQuality.ultra);
  });

  test('every step up in quality grows more', () {
    var before = 0;
    for (final profile in GraphicsProfile.values) {
      final nature = Nature(ArenaLight.of(Arena.village), profile)
        ..tree(0, 12, 1.2)
        ..grass((_, _) => _green);
      final now = nature.crowns.triangles + nature.blades.triangles;
      expect(now, greaterThan(before));
      before = now;
    }
  });

  test('grass stays off the court and out of the water', () {
    final nature = Nature(ArenaLight.of(Arena.village), GraphicsProfile.high)
      ..pond(5, 10, 3, 2);
    nature.grass((x, z) {
      expect(x.abs() > 8.3 || z.abs() > 4, isTrue);
      expect(nature.isWet(x, z), isFalse);
      return _green;
    });
  });

  test('cutting a shape into strips loses nothing', () {
    final solid = Solid()
      ..box(Vector3(-20, 0, 0), Vector3(-18, 1, 1), _green)
      ..box(Vector3(0, 0, 0), Vector3(1, 1, 1), _green)
      ..blob(Vector3(20, 0, 0), Vector3.all(2), _green);
    final strips = solid.strips(9);
    expect(strips.length, greaterThan(2));
    expect(strips.fold(0, (sum, s) => sum + s.triangles), solid.triangles);
  });

  test('only the village and the tea garden are open from the start', () async {
    SharedPreferences.setMockInitialValues({});
    final progress = Progress(await SharedPreferences.getInstance());
    expect(Arena.values.where(progress.ownsArena), [
      Arena.village,
      Arena.teaGarden,
    ]);
    expect(
      opponents.map((o) => o.arena).toSet(),
      everyElement(predicate(progress.ownsArena)),
    );
  });
}
