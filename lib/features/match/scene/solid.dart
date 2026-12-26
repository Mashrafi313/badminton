import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// One cut through a rounded shape: an ellipse at height [y].
class Slice {
  const Slice(this.y, this.rx, this.rz, {this.x = 0, this.z = 0});
  const Slice.round(this.y, double r, {this.x = 0, this.z = 0})
    : rx = r,
      rz = r;

  final double y;
  final double rx;
  final double rz;
  final double x;
  final double z;
}

/// Collects simple coloured shapes into one mesh, so that a whole body part or
/// building is drawn in a single go.
class Solid {
  final List<double> _positions = [];
  final List<double> _colors = [];
  final List<int> _indices = [];

  int get _count => _positions.length ~/ 3;
  bool get isEmpty => _indices.isEmpty;

  /// Screen colours are stored brighter than light really is, so undo that.
  static Vector4 linear(Color c, [double alpha = 1]) {
    double open(double v) => math.pow(v, 2.2).toDouble();
    return Vector4(open(c.r), open(c.g), open(c.b), alpha);
  }

  int _add(Vector3 p, Vector4 color, Matrix4? at) {
    final placed = at == null ? p : at.transformed3(p);
    _positions.addAll([placed.x, placed.y, placed.z]);
    _colors.addAll([color.x, color.y, color.z, color.w]);
    return _count - 1;
  }

  /// A rounded shape through [slices], listed from the bottom up.
  void loft(
    List<Slice> slices,
    Color color, {
    Matrix4? at,
    int sides = 12,
    bool isClosed = true,
  }) {
    final paint = linear(color);
    final rings = [
      for (final s in slices)
        [
          for (var i = 0; i < sides; i++)
            _add(
              Vector3(
                s.x + math.cos(i / sides * math.pi * 2) * s.rx,
                s.y,
                s.z + math.sin(i / sides * math.pi * 2) * s.rz,
              ),
              paint,
              at,
            ),
        ],
    ];
    _join(rings);
    if (!isClosed) return;
    final first = slices.first;
    final last = slices.last;
    _cap(rings.first, _add(Vector3(first.x, first.y, first.z), paint, at));
    _cap(
      rings.last.reversed.toList(),
      _add(Vector3(last.x, last.y, last.z), paint, at),
    );
  }

  void _join(List<List<int>> rings) {
    for (var r = 1; r < rings.length; r++) {
      final below = rings[r - 1];
      final above = rings[r];
      for (var i = 0; i < below.length; i++) {
        final next = (i + 1) % below.length;
        _indices
          ..addAll([below[i], above[i], below[next]])
          ..addAll([below[next], above[i], above[next]]);
      }
    }
  }

  void _cap(List<int> ring, int center) {
    for (var i = 0; i < ring.length; i++) {
      _indices.addAll([center, ring[i], ring[(i + 1) % ring.length]]);
    }
  }

  void ball(
    Vector3 center,
    Vector3 radii,
    Color color, {
    Matrix4? at,
    int sides = 12,
    int rows = 7,
  }) {
    loft(
      [
        for (var i = 0; i <= rows; i++)
          () {
            final angle = (i / rows - 0.5) * math.pi * 0.96;
            return Slice(
              center.y + math.sin(angle) * radii.y,
              math.cos(angle) * radii.x,
              math.cos(angle) * radii.z,
              x: center.x,
              z: center.z,
            );
          }(),
      ],
      color,
      at: at,
      sides: sides,
    );
  }

  void box(Vector3 low, Vector3 high, Color color, {Matrix4? at}) {
    final paint = linear(color);
    void face(List<Vector3> corners) {
      final i = [for (final c in corners) _add(c, paint, at)];
      _indices.addAll([i[0], i[1], i[2], i[0], i[2], i[3]]);
    }

    Vector3 p(int x, int y, int z) => Vector3(
      x == 0 ? low.x : high.x,
      y == 0 ? low.y : high.y,
      z == 0 ? low.z : high.z,
    );
    face([p(1, 0, 0), p(1, 1, 0), p(1, 1, 1), p(1, 0, 1)]);
    face([p(0, 0, 0), p(0, 0, 1), p(0, 1, 1), p(0, 1, 0)]);
    face([p(0, 1, 0), p(0, 1, 1), p(1, 1, 1), p(1, 1, 0)]);
    face([p(0, 0, 0), p(1, 0, 0), p(1, 0, 1), p(0, 0, 1)]);
    face([p(0, 0, 1), p(1, 0, 1), p(1, 1, 1), p(0, 1, 1)]);
    face([p(0, 0, 0), p(0, 1, 0), p(1, 1, 0), p(1, 0, 0)]);
  }

  /// A flat piece of floor, seen from above.
  void floor(
    double left,
    double right,
    double near,
    double far,
    double y,
    Color color,
  ) => sheet(
    [
      Vector3(left, y, near),
      Vector3(left, y, far),
      Vector3(right, y, far),
      Vector3(right, y, near),
    ],
    [color, color, color, color],
  );

  /// Four corners going round, each with its own colour.
  void sheet(List<Vector3> corners, List<Color> colors) {
    final i = [
      for (var c = 0; c < 4; c++) _add(corners[c], linear(colors[c]), null),
    ];
    _indices.addAll([i[0], i[1], i[2], i[0], i[2], i[3]]);
  }

  /// A round cord through [points].
  void cord(
    List<Vector3> points,
    double radius,
    Color color, {
    bool isLoop = false,
    int sides = 6,
    double? endRadius,
  }) {
    final paint = linear(color);
    final last = points.length - 1;
    final rings = <List<int>>[];
    for (var i = 0; i <= last; i++) {
      final before = points[i == 0 ? (isLoop ? last : 0) : i - 1];
      final after = points[i == last ? (isLoop ? 0 : last) : i + 1];
      final along = (after - before).normalized();
      final side = along.x.abs() > 0.9 ? Vector3(0, 1, 0) : Vector3(1, 0, 0);
      final u = (side - along * side.dot(along)).normalized();
      final w = u.cross(along);
      final r = radius + ((endRadius ?? radius) - radius) * i / last;
      rings.add([
        for (var k = 0; k < sides; k++)
          _add(
            points[i] +
                u * (math.cos(k / sides * math.pi * 2) * r) +
                w * (math.sin(k / sides * math.pi * 2) * r),
            paint,
            null,
          ),
      ]);
    }
    _join([...rings, if (isLoop) rings.first]);
    if (isLoop) return;
    _cap(rings.first, _add(points.first, paint, null));
    _cap(rings.last.reversed.toList(), _add(points.last, paint, null));
  }

  MeshGeometry build() => MeshGeometry.fromArrays(
    positions: Float32List.fromList(_positions),
    colors: Float32List.fromList(_colors),
    indices: _indices,
    retainCpuData: false,
  );

  Node node(Material material, {String name = ''}) =>
      Node(name: name, mesh: Mesh(build(), material));
}

/// Stretches a part built along y so that it runs from [from] to [to].
/// [front] is where its +x side should look.
Matrix4 spanning(
  Vector3 from,
  Vector3 to,
  double length, {
  required Vector3 front,
}) {
  final gap = to - from;
  final distance = math.max(1e-4, gap.length);
  final along = gap / distance;
  var x = front - along * front.dot(along);
  if (x.length2 < 1e-6) x = Vector3(-along.y, along.x, 0);
  x = x.normalized();
  final z = x.cross(along);
  return Matrix4.columns(
    Vector4(x.x, x.y, x.z, 0),
    Vector4(along.x, along.y, along.z, 0) * (distance / length),
    Vector4(z.x, z.y, z.z, 0),
    Vector4(from.x, from.y, from.z, 1),
  );
}
