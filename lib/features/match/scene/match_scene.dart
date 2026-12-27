import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/catalog.dart';
import '../../../core/character.dart';
import '../../../core/graphics_quality.dart';
import '../../../core/phone_power.dart';
import '../../../core/progress.dart';
import '../domain/court.dart';
import '../game/replay.dart';
import 'arena_light.dart';
import 'arena_model.dart';
import 'athlete_model.dart';
import 'ground_shade.dart';
import 'net_model.dart';
import 'scene_camera.dart';
import 'shuttle_model.dart';
import 'solid.dart';

/// Where the shuttle will land, for the player who has to reach it.
typedef LandingSpot = ({double x, bool isIn});

/// Starts the 3D engine once, or finds out that this phone can't run it.
abstract final class Graphics3D {
  static Future<bool>? _start;

  /// Tests draw without a screen, so there is no first picture to wait for.
  @visibleForTesting
  static bool hasScreen = true;

  /// Starting before the first picture is on screen would freeze the app.
  static Future<bool> start() => _start ??= _tryStart();

  /// True once 3D can be drawn.
  static final ValueNotifier<bool> isReady = ValueNotifier(false);

  /// What the phone can do. Not known before [isReady].
  static GraphicsProfile _capacity = GraphicsProfile.medium;
  static Progress? _progress;

  /// Keeps what was learned about this phone for the next time it plays.
  static void rememberLimitIn(Progress progress) => _progress = progress;

  /// What Auto draws: as much as the phone can do and has kept up with.
  static GraphicsProfile get suited {
    final limit = _progress?.graphicsLimit;
    return limit != null && limit.index < _capacity.index ? limit : _capacity;
  }

  static GraphicsProfile profileFor(GraphicsQuality quality) =>
      quality.profile(suited: suited);

  /// Remembers that [profile] was too much, so that the next match is smooth.
  static void rememberStruggle(GraphicsProfile profile) {
    final cheaper = profile.cheaper;
    if (cheaper != null) _progress?.limitGraphics(cheaper);
  }

  static Future<bool> _tryStart() async {
    if (kIsWeb) return false;
    try {
      if (hasScreen) {
        await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
      }
      await Scene.initializeStaticResources().timeout(
        const Duration(seconds: 8),
      );
      final power = await PhonePower.read(
        hasSmoothEdges: Scene.isAntiAliasingModeSupported(
          AntiAliasingMode.msaa,
        ),
      );
      _capacity = power.profile;
      isReady.value = true;
      return true;
    } on Object catch (error, stack) {
      debugPrint('No 3D on this phone: $error\n$stack');
      return false;
    }
  }

  static PhysicallyBasedMaterial clothMaterial() => PhysicallyBasedMaterial()
    ..metallicFactor = 0
    ..roughnessFactor = 0.72;

  static void light(
    Scene scene,
    ArenaLight light,
    GraphicsProfile profile, {
    required double reach,
  }) {
    final (x, y, z) = light.direction;
    final color = Solid.linear(light.color);
    scene
      ..environmentIntensity = light.fill
      ..directionalLight = DirectionalLight(
        direction: Vector3(x, y, z),
        color: Vector3(color.x, color.y, color.z),
        intensity: light.strength,
        castsShadow: profile.hasRealShadows,
        shadowCascadeCount: 1,
        shadowMaxDistance: reach,
        shadowMapResolution: math.max(512, profile.shadowSize),
        shadowSoftness: 0.05,
      )
      ..renderQuality.adaptive = true
      ..renderQuality.minRenderScale = profile.lowestScale
      // Without real shadows a frame is cheap enough to keep its smooth edges.
      ..renderQuality.adaptiveTiers = profile.hasRealShadows;
    if (!profile.hasGlow) return;
    scene.postProcess
      ..bloom.enabled = true
      ..bloom.intensity = 0.1
      ..vignette.enabled = true
      ..vignette.intensity = 0.22;
  }
}

/// The whole match in 3D. It only shows what it is given, so the rules, the
/// controls and two-phone matches work the same with or without it.
class MatchScene {
  MatchScene._({
    required Arena arena,
    required AthleteLook left,
    required AthleteLook right,
    required Color shuttleColor,
    required GraphicsQuality quality,
  }) : _profile = Graphics3D.profileFor(quality),
       _mayLighten = quality == GraphicsQuality.auto {
    final material = Graphics3D.clothMaterial();
    _arena = ArenaModel(arena, _profile, floor: material);
    _net = NetModel(material, isThick: _profile.hasThickLines);
    _shuttle = ShuttleModel(color: shuttleColor);
    _left = AthleteModel(left, material, _profile);
    _right = AthleteModel(right, material, _profile);
    _marker = _buildMarker();
    _aura = _buildAura();
    _scene
      ..add(_arena.node)
      ..add(_net.node)
      ..add(_shuttle.node)
      ..add(_left.node)
      ..add(_right.node)
      ..add(_marker);
    for (final ring in _aura) {
      _scene.add(ring);
    }
    for (final shade in _shades) {
      _scene.add(shade.node..visible = false);
    }
    Graphics3D.light(_scene, ArenaLight.of(arena), _profile, reach: 32);
    if (!_profile.hasRealShadows) _lighten();
  }

  /// Null when this phone can't show 3D.
  static Future<MatchScene?> load({
    required Arena arena,
    required AthleteLook left,
    required AthleteLook right,
    required Color shuttleColor,
    GraphicsQuality quality = GraphicsQuality.auto,
  }) async {
    if (!await Graphics3D.start()) return null;
    try {
      final match = MatchScene._(
        arena: arena,
        left: left,
        right: right,
        shuttleColor: shuttleColor,
        quality: quality,
      );
      await match._scene.warmUp([RenderView(camera: match.camera.camera)]);
      return match;
    } on Object catch (error, stack) {
      debugPrint('The 3D match failed to load: $error\n$stack');
      return null;
    }
  }

  /// A picture this much smaller means that the phone can't keep up.
  static const double _strugglingScale = 0.7;

  final GraphicsProfile _profile;

  /// Whoever asks for real shadows keeps them, even on a slow phone.
  final bool _mayLighten;
  final Scene _scene = Scene();
  final SceneCamera camera = SceneCamera();
  late final ArenaModel _arena;
  late final NetModel _net;
  late final ShuttleModel _shuttle;
  late final AthleteModel _left;
  late final AthleteModel _right;
  late final Node _marker;
  late final List<Node> _aura;
  final GroundShade _leftShade = GroundShade(length: 1.3, width: 0.75);
  final GroundShade _rightShade = GroundShade(length: 1.3, width: 0.75);
  final GroundShade _shuttleShade = GroundShade(
    length: 0.3,
    width: 0.24,
    height: 0.013,
  );
  late final List<GroundShade> _shades = [
    _leftShade,
    _rightShade,
    _shuttleShade,
  ];
  bool _hasStruggled = false;
  final UnlitMaterial _markerPaint = UnlitMaterial();
  double _time = 0;

  /// Swaps the real shadows for soft patches on the floor.
  void _lighten() {
    _scene.directionalLight?.castsShadow = false;
    for (final shade in _shades) {
      shade.node.visible = true;
    }
  }

  void _lightenWhenSlow() {
    if (!_mayLighten || _hasStruggled) return;
    final smallest = math.max(_strugglingScale, _profile.lowestScale + 0.01);
    if (_scene.adaptiveRenderScale >= smallest) return;
    _hasStruggled = true;
    Graphics3D.rememberStruggle(_profile);
    if (_profile.hasRealShadows) _lighten();
  }

  Node _buildMarker() {
    Node ring(double inner, double outer) => Node(
      mesh: Mesh(
        RingGeometry(innerRadius: inner, outerRadius: outer),
        _markerPaint,
      ),
    )..shadowCastingMode = ShadowCastingMode.off;
    return Node(name: 'landing')
      ..add(ring(0.2, 0.24))
      ..add(ring(0.38, 0.43));
  }

  List<Node> _buildAura() => [
    for (var i = 0; i < 2; i++)
      Node(
        mesh: Mesh(
          RingGeometry(innerRadius: 0.52, outerRadius: 0.6),
          UnlitMaterial()
            ..baseColorFactor = Solid.linear(const Color(0xFFFFB02E)),
        ),
      )..shadowCastingMode = ShadowCastingMode.off,
  ];

  /// The shuttle hit the net at height [y], coming at [speed].
  void hitNet(double y, double speed) => _net.cloth.push(y, speed);

  void show({
    required PlayerFrame left,
    required PlayerFrame right,
    required ShuttleFrame shuttle,
    required LandingSpot? landing,
    required double excitement,
    required double dt,
  }) {
    _time += dt;
    _place(_left, left, isLeft: true);
    _place(_right, right, isLeft: false);
    _shuttle.apply(shuttle);
    _shuttleShade.place(shuttle.position.dx, 0, shuttle.position.dy);
    _net.update(dt);
    _arena.update(dt, excitement);

    _marker.visible = landing != null;
    if (landing != null) {
      final pulse = 1 + 0.12 * math.sin(_time * 10);
      _markerPaint.baseColorFactor = Solid.linear(
        landing.isIn ? const Color(0xFFFFE04A) : const Color(0xFFFF4F5E),
      );
      _marker.localTransform = Matrix4.translation(Vector3(landing.x, 0.016, 0))
        ..scaleByVector3(Vector3(pulse, 1, pulse));
    }
    for (final (i, frame) in [left, right].indexed) {
      final pulse = 1 + 0.1 * math.sin(_time * 7);
      _aura[i]
        ..visible = frame.isCharged
        ..localTransform = (Matrix4.translation(Vector3(frame.x, 0.02, 0))
          ..scaleByVector3(Vector3(pulse, 1, pulse)));
    }
  }

  void _place(AthleteModel model, PlayerFrame frame, {required bool isLeft}) {
    // Stands to one side, so that the racket meets the shuttle in the middle.
    const aside = AthleteModel.racketSide;
    final facing = isLeft ? Side.left.facing : Side.right.facing;
    (isLeft ? _leftShade : _rightShade).place(
      frame.x + frame.pose.pelvis.dx * facing,
      aside * facing,
      frame.height,
    );
    model
      ..place(
        frame.x,
        frame.height,
        (isLeft ? 0 : math.pi) + frame.spin,
        side: aside * facing,
      )
      ..apply(frame.pose);
  }

  void render(Canvas canvas, Size size, double pixelRatio) {
    camera.size = size;
    _lightenWhenSlow();
    _scene.render(
      camera.camera,
      canvas,
      viewport: Offset.zero & size,
      pixelRatio: math.min(pixelRatio, _profile.pixelRatio),
    );
  }

  /// Also gives back the pictures that the 3D engine keeps for the next frame.
  void dispose() {
    _scene.dispose();
    releaseTransientRenderTargets();
  }
}
