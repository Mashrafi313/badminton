import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/catalog.dart';
import '../../../core/character.dart';
import '../game/athlete_pose.dart';
import 'arena_model.dart';
import 'athlete_model.dart';
import 'match_scene.dart';
import 'scene_camera.dart';
import 'solid.dart';

/// One character standing alone, for the menus.
class PortraitScene {
  PortraitScene(AthleteLook look, {required this.facingLeft})
    : _athlete = AthleteModel(look, Graphics3D.clothMaterial()) {
    final shade = Solid()
      ..loft(
        const [Slice(0, 0.42, 0.24), Slice(0.001, 0.4, 0.22)],
        const Color(0xFF000000),
        sides: 28,
      );
    final shadow = shade.node(
      UnlitMaterial()
        ..baseColorFactor = Vector4(0, 0, 0, 0.3)
        ..alphaMode = AlphaMode.blend,
    )..shadowCastingMode = ShadowCastingMode.off;
    // Turned halfway to the camera, to show the face.
    const towardsUs = 0.75;
    _athlete.place(0, 0, facingLeft ? math.pi - towardsUs : towardsUs, side: 0);
    _scene
      ..add(_athlete.node)
      ..add(shadow);
    Graphics3D.light(
      _scene,
      const ArenaLight(
        color: Color(0xFFFFF4E4),
        strength: 2.6,
        direction: (0.45, -0.8, 0.75),
        fill: 0.65,
      ),
      reach: 14,
    );
  }

  static const double _tall = 2.15;
  static const double _wide = 1.5;
  static const double _lens = 22 * math.pi / 180;

  final bool facingLeft;
  final AthleteModel _athlete;
  final Scene _scene = Scene();
  final AthletePose _pose = AthletePose();

  void render(Canvas canvas, Size size, double time, double pixelRatio) {
    if (size.isEmpty) return;
    _athlete.apply(_pose..breathe(time));
    final span = math.max(_tall, _wide / size.aspectRatio);
    final distance = span / 2 / math.tan(_lens / 2);
    final middle = Vector3(facingLeft ? -0.1 : 0.1, span * 0.46, 0);
    _scene.render(
      PerspectiveCamera(
        fovRadiansY: _lens,
        position: middle + Vector3(0, 0.5, -distance),
        target: middle,
        fovNear: 0.5,
        fovFar: 40,
      ),
      canvas,
      viewport: Offset.zero & size,
      pixelRatio: math.min(pixelRatio, 2),
    );
  }

  void dispose() => _scene.dispose();
}

/// An empty arena, to put behind a menu.
class BackdropScene {
  BackdropScene(Arena arena) {
    _scene.add(ArenaModel(arena, material: Graphics3D.clothMaterial()).node);
    Graphics3D.light(_scene, ArenaLight.of(arena), reach: 40);
  }

  final Scene _scene = Scene();

  void render(Canvas canvas, Size size, double pixelRatio) {
    if (size.isEmpty) return;
    _scene.render(
      (SceneCamera()..size = size).camera,
      canvas,
      viewport: Offset.zero & size,
      pixelRatio: math.min(pixelRatio, 2),
    );
  }

  void dispose() => _scene.dispose();
}
