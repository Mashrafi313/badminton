import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// A soft dark patch on the floor. It stands in for a real shadow on phones
/// that are too slow to work one out for every pixel.
class GroundShade {
  GroundShade({required this.length, required this.width, this.height = 0.01});

  static const int _sides = 24;
  static const double _darkness = 0.72;

  /// How much smaller the patch gets with every metre above the floor.
  static const double _shrink = 0.35;

  final double length;
  final double width;

  /// Just above the lines of the court. Patches that meet need their own.
  final double height;

  late final Node node = Node(name: 'shade', mesh: Mesh(_disc(), _paint()))
    ..shadowCastingMode = ShadowCastingMode.off;

  /// Shows the shadow of something [lift] metres above ([x], [z]).
  void place(double x, double z, double lift) {
    final size = sizeAt(lift);
    node.localTransform = Matrix4.translation(Vector3(x, height, z))
      ..scaleByVector3(Vector3(length / 2 * size, 1, width / 2 * size));
  }

  static double sizeAt(double lift) => (1 - lift * _shrink).clamp(0.4, 1.0);

  static Material _paint() => UnlitMaterial()
    ..alphaMode = AlphaMode.blend
    ..doubleSided = true;

  /// Dark in the middle and clear at the edge.
  static MeshGeometry _disc() {
    final positions = Float32List((_sides + 1) * 3);
    final colors = Float32List((_sides + 1) * 4);
    colors[3] = _darkness;
    for (var i = 1; i <= _sides; i++) {
      final angle = i / _sides * math.pi * 2;
      positions[i * 3] = math.cos(angle);
      positions[i * 3 + 2] = math.sin(angle);
    }
    return MeshGeometry.fromArrays(
      positions: positions,
      colors: colors,
      normals: Float32List.fromList([
        for (var i = 0; i <= _sides; i++) ...[0, 1, 0],
      ]),
      indices: [
        for (var i = 1; i <= _sides; i++) ...[0, i % _sides + 1, i],
      ],
      retainCpuData: false,
    );
  }
}
