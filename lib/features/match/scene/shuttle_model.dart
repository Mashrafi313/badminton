import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../game/replay.dart';
import 'solid.dart';

/// The shuttle, built along y with its cork on top, and the dark spot below it
/// that shows how far away it is.
class ShuttleModel {
  ShuttleModel({required Color color}) {
    const cork = Color(0xFFFFF4DE);
    // Keeps it easy to see in the shade.
    final glow = Solid.linear(color) * 0.25;
    final body = Solid()
      ..loft(const [
        Slice.round(-0.035, 0.05),
        Slice.round(0.01, 0.052),
        Slice.round(0.045, 0.045),
        Slice.round(0.068, 0.026),
      ], cork)
      ..loft(const [
        Slice.round(-0.036, 0.0525),
        Slice.round(-0.014, 0.0535),
      ], const Color(0xFFE94F4F))
      ..loft(
        const [Slice.round(-0.13, 0.083), Slice.round(-0.118, 0.079)],
        const Color(0xFF8FA5BC),
        isClosed: false,
        sides: 16,
      );
    for (var i = 0; i < _feathers; i++) {
      _addFeather(body, i / _feathers * math.pi * 2, color);
    }
    _body = body.node(
      PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..roughnessFactor = 0.8
        ..doubleSided = true
        ..emissiveFactor = Vector4(glow.x, glow.y, glow.z, 1),
    );

    final spot = Solid()
      ..loft(
        const [Slice(0, 0.13, 0.13), Slice(0.001, 0.12, 0.12)],
        const Color(0xFF000000),
        sides: 20,
      );
    _spot = spot.node(
      UnlitMaterial()
        ..baseColorFactor = Vector4(0, 0, 0, 0.42)
        ..alphaMode = AlphaMode.blend,
    )..shadowCastingMode = ShadowCastingMode.off;
    node
      ..add(_body)
      ..add(_spot);
  }

  static const int _feathers = 16;

  /// Larger than life, so that it can be followed on a phone.
  static const double _size = 0.95;

  final Node node = Node(name: 'shuttle');
  late final Node _body;
  late final Node _spot;

  /// Each feather overlaps the next one, like in a real shuttle.
  static void _addFeather(Solid solid, double around, Color color) {
    Vector3 point(double y, double radius, double turn) => Vector3(
      math.cos(around + turn) * radius,
      y,
      math.sin(around + turn) * radius,
    );
    final shade = Color.lerp(color, const Color(0xFF33557F), 0.17)!;
    solid
      ..sheet(
        [
          point(-0.12, 0.078, -0.22),
          point(-0.26, 0.128, -0.23),
          point(-0.275, 0.131, 0.1),
          point(-0.12, 0.08, 0.2),
        ],
        [shade, color, color, color],
      )
      ..cord(
        [point(-0.03, 0.044, 0), point(-0.26, 0.129, 0)],
        0.0035,
        Color.lerp(color, const Color(0xFFD9C08A), 0.3)!,
        sides: 4,
      );
  }

  void apply(ShuttleFrame frame) {
    final at = Vector3(frame.position.dx, frame.position.dy, 0);
    final along = Vector3(math.cos(frame.angle), math.sin(frame.angle), 0);
    _body.localTransform =
        spanning(at, at + along * _size, 1, front: Vector3(0, 0, 1))
          ..rotateY(frame.roll)
          ..scaleByVector3(Vector3(_size, 1, _size));
    final near = (1 - at.y / 7).clamp(0.35, 1.0);
    _spot.localTransform = Matrix4.translation(Vector3(at.x, 0.012, 0))
      ..scaleByVector3(Vector3(near, 1, near));
  }
}
