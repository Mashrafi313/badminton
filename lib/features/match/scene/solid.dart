import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;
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

  /// Adds slices so that the outline curves through [slices], with [pieces]
  /// between each two. It never bulges out further than the given ones.
  static List<Slice> smooth(List<Slice> slices, int pieces) {
    if (pieces < 2 || slices.length < 3) return slices;
    final curves = [
      for (final of in <double Function(Slice)>[
        (s) => s.rx,
        (s) => s.rz,
        (s) => s.x,
        (s) => s.z,
      ])
        _curve(slices, of, pieces),
    ];
    final last = slices.length - 1;
    return [
      for (var i = 0; i <= last * pieces; i++)
        Slice(
          _between(slices, i / pieces),
          curves[0][i],
          curves[1][i],
          x: curves[2][i],
          z: curves[3][i],
        ),
    ];
  }

  static double _between(List<Slice> slices, double place) {
    final i = math.min(place.floor(), slices.length - 2);
    return slices[i].y + (slices[i + 1].y - slices[i].y) * (place - i);
  }

  /// A monotone cubic curve (Fritsch and Carlson) through one measure.
  static List<double> _curve(
    List<Slice> slices,
    double Function(Slice) of,
    int pieces,
  ) {
    final last = slices.length - 1;
    final steep = [
      for (var i = 0; i < last; i++)
        (of(slices[i + 1]) - of(slices[i])) / (slices[i + 1].y - slices[i].y),
    ];
    final slopes = [
      steep.first,
      for (var i = 1; i < last; i++)
        steep[i - 1] * steep[i] <= 0
            ? 0.0
            : 2 * steep[i - 1] * steep[i] / (steep[i - 1] + steep[i]),
      steep.last,
    ];
    return [
      for (var i = 0; i < last; i++)
        for (var k = 0; k < pieces; k++)
          () {
            final t = k / pieces;
            final gap = slices[i + 1].y - slices[i].y;
            final a = t * t * (3 - 2 * t);
            return of(slices[i]) * (1 - a) +
                of(slices[i + 1]) * a +
                gap * slopes[i] * t * (1 - t) * (1 - t) -
                gap * slopes[i + 1] * t * t * (1 - t);
          }(),
      of(slices.last),
    ];
  }
}

/// Collects simple coloured shapes into one mesh, so that a whole body part or
/// building is drawn in a single go.
class Solid {
  final _Floats _positions = _Floats();
  final _Floats _colors = _Floats();
  final _Whole _indices = _Whole();

  int get _count => _positions.length ~/ 3;
  bool get isEmpty => _indices.isEmpty;

  /// Screen colours are stored brighter than light really is, so undo that.
  static Vector4 linear(Color c, [double alpha = 1]) {
    double open(double v) => math.pow(v, 2.2).toDouble();
    return Vector4(open(c.r), open(c.g), open(c.b), alpha);
  }

  int _add(Vector3 p, Vector4 color, Matrix4? at) {
    final placed = at == null ? p : at.transformed3(p);
    _positions
      ..add(placed.x)
      ..add(placed.y)
      ..add(placed.z);
    _colors
      ..add(color.x)
      ..add(color.y)
      ..add(color.z)
      ..add(color.w);
    return _count - 1;
  }

  void _triangle(int a, int b, int c) => _indices
    ..add(a)
    ..add(b)
    ..add(c);

  /// A rounded shape through [slices], listed from the bottom up. With [top],
  /// the colour changes on the way there. [paint] gives every point its own
  /// colour instead, by its angle around the shape and its height.
  void loft(
    List<Slice> slices,
    Color color, {
    Color? top,
    Color Function(double around, double y)? paint,
    Matrix4? at,
    int sides = 12,
    bool isClosed = true,
  }) {
    final last = slices.length - 1;
    final paints = _fade(color, top, slices.length);
    final rings = [
      for (final (row, s) in slices.indexed)
        [
          for (var i = 0; i < sides; i++)
            _add(
              Vector3(
                s.x + math.cos(i / sides * math.pi * 2) * s.rx,
                s.y,
                s.z + math.sin(i / sides * math.pi * 2) * s.rz,
              ),
              paint == null
                  ? paints[row]
                  : linear(paint(i / sides * math.pi * 2, s.y)),
              at,
            ),
        ],
    ];
    _join(rings);
    if (!isClosed) return;
    int middle(int row) => _add(
      Vector3(slices[row].x, slices[row].y, slices[row].z),
      paints[row],
      at,
    );
    _cap(rings.first, middle(0));
    _cap(rings.last.reversed.toList(), middle(last));
  }

  static List<Vector4> _fade(Color from, Color? to, int steps) {
    final low = linear(from);
    if (to == null) return List.filled(steps, low);
    final high = linear(to);
    return [
      for (var i = 0; i < steps; i++) low + (high - low) * (i / (steps - 1)),
    ];
  }

  /// A lumpy ball, as nothing that grows is quite round. [bump] is how far it
  /// strays from a real ball, and [seed] makes each one different.
  void blob(
    Vector3 center,
    Vector3 radii,
    Color color, {
    Color? top,
    double bump = 0.14,
    double seed = 0,
    int sides = 10,
    int rows = 6,
  }) {
    final paints = _fade(color, top, rows + 1);
    final rings = <List<int>>[];
    for (var row = 0; row <= rows; row++) {
      final up = (row / rows - 0.5) * math.pi * 0.97;
      rings.add([
        for (var i = 0; i < sides; i++)
          () {
            final around = i / sides * math.pi * 2;
            final lump =
                math.sin(around * 3 + seed + up * 2) * 0.6 +
                math.sin(around * 2 - seed * 1.7 + up * 5) * 0.4;
            final r = 1 + bump * lump * math.cos(up);
            return _add(
              Vector3(
                center.x + math.cos(around) * math.cos(up) * radii.x * r,
                center.y + math.sin(up) * radii.y * r,
                center.z + math.sin(around) * math.cos(up) * radii.z * r,
              ),
              paints[row],
              null,
            );
          }(),
      ]);
    }
    _join(rings);
  }

  /// One triangle in light that is already worked out, seen from the court.
  /// Goes [a], up to [tip] and down to [b], from left to right.
  void blade(Vector3 a, Vector3 tip, Vector3 b, Vector4 low, Vector4 high) =>
      _triangle(_add(a, low, null), _add(tip, high, null), _add(b, low, null));

  /// One triangle, clockwise as seen from its front.
  void facet(List<Vector3> corners, List<Color> colors) => _triangle(
    _add(corners[0], linear(colors[0]), null),
    _add(corners[1], linear(colors[1]), null),
    _add(corners[2], linear(colors[2]), null),
  );

  /// A flat round patch on the ground, such as water.
  void disc(
    Vector3 center,
    double rx,
    double rz,
    Color middle,
    Color edge, {
    int sides = 28,
    double bump = 0,
  }) {
    final hub = _add(center, linear(middle), null);
    final paint = linear(edge);
    final ring = [
      for (var i = 0; i < sides; i++)
        () {
          final around = i / sides * math.pi * 2;
          final r = 1 + bump * math.sin(around * 3 + center.x);
          return _add(
            center +
                Vector3(
                  math.cos(around) * rx * r,
                  0,
                  math.sin(around) * rz * r,
                ),
            paint,
            null,
          );
        }(),
    ];
    for (var i = 0; i < sides; i++) {
      _triangle(hub, ring[(i + 1) % sides], ring[i]);
    }
  }

  /// A floor with a point at every crossing of [xs] and [zs], coloured by
  /// [paint]. Squares for which [has] is false are left out.
  void ground(
    List<double> xs,
    List<double> zs,
    Color Function(double x, double z) paint, {
    bool Function(double x, double z)? has,
  }) {
    final rows = List.generate(zs.length, (_) => List.filled(xs.length, -1));
    int point(int i, int j) => rows[j][i] >= 0
        ? rows[j][i]
        : rows[j][i] = _add(
            Vector3(xs[i], 0, zs[j]),
            linear(paint(xs[i], zs[j])),
            null,
          );
    for (var j = 0; j + 1 < zs.length; j++) {
      for (var i = 0; i + 1 < xs.length; i++) {
        final x = (xs[i] + xs[i + 1]) / 2;
        final z = (zs[j] + zs[j + 1]) / 2;
        if (has != null && !has(x, z)) continue;
        final near = point(i, j);
        final far = point(i + 1, j + 1);
        _triangle(near, point(i, j + 1), far);
        _triangle(near, far, point(i + 1, j));
      }
    }
  }

  void _join(List<List<int>> rings) {
    for (var r = 1; r < rings.length; r++) {
      final below = rings[r - 1];
      final above = rings[r];
      for (var i = 0; i < below.length; i++) {
        final next = (i + 1) % below.length;
        _triangle(below[i], above[i], below[next]);
        _triangle(below[next], above[i], above[next]);
      }
    }
  }

  void _cap(List<int> ring, int center) {
    for (var i = 0; i < ring.length; i++) {
      _triangle(center, ring[i], ring[(i + 1) % ring.length]);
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
      _triangle(i[0], i[1], i[2]);
      _triangle(i[0], i[2], i[3]);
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
    _triangle(i[0], i[1], i[2]);
    _triangle(i[0], i[2], i[3]);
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

  /// Mixes the light into the colours, for shapes that never turn. Drawn with
  /// an [UnlitMaterial], they look lit without any work for each pixel.
  /// [brightness] is the light on a surface that faces the given way.
  void bake(Vector3 Function(Vector3 normal) brightness) {
    final normals = _normals();
    final normal = Vector3.zero();
    final colors = _colors.view;
    for (var i = 0; i < _count; i++) {
      normal
        ..setValues(normals[i * 3], normals[i * 3 + 1], normals[i * 3 + 2])
        ..normalize();
      final light = brightness(normal);
      colors[i * 4] *= light.x;
      colors[i * 4 + 1] *= light.y;
      colors[i * 4 + 2] *= light.z;
    }
  }

  /// Fades what is further than [near] into [air], as distant hills do. At
  /// [far] it has taken on [most] of it.
  void haze(
    Color air, {
    required double near,
    required double far,
    required double most,
  }) {
    final mist = linear(air);
    final colors = _colors.view;
    final positions = _positions.view;
    for (var i = 0; i < _count; i++) {
      final z = positions[i * 3 + 2];
      if (z <= near) continue;
      final away = math.min(1.0, (z - near) / (far - near));
      final share = away * away * most;
      colors[i * 4] += (mist.x - colors[i * 4]) * share;
      colors[i * 4 + 1] += (mist.y - colors[i * 4 + 1]) * share;
      colors[i * 4 + 2] += (mist.z - colors[i * 4 + 2]) * share;
    }
  }

  /// The way each corner faces: the average of the faces that share it. Not
  /// yet one long.
  Float32List _normals() {
    final p = _positions.view;
    final indices = _indices.view;
    final normals = Float32List(p.length);
    for (var t = 0; t < indices.length; t += 3) {
      final a = indices[t] * 3;
      final b = indices[t + 1] * 3;
      final c = indices[t + 2] * 3;
      final ux = p[b] - p[a],
          uy = p[b + 1] - p[a + 1],
          uz = p[b + 2] - p[a + 2];
      final vx = p[c] - p[a],
          vy = p[c + 1] - p[a + 1],
          vz = p[c + 2] - p[a + 2];
      final nx = uy * vz - uz * vy;
      final ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;
      for (final corner in [a, b, c]) {
        normals[corner] += nx;
        normals[corner + 1] += ny;
        normals[corner + 2] += nz;
      }
    }
    return normals;
  }

  /// Takes over everything in [other].
  void absorb(Solid other) {
    final start = _count;
    other._positions.view.forEach(_positions.add);
    other._colors.view.forEach(_colors.add);
    for (final i in other._indices.view) {
      _indices.add(start + i);
    }
    other._forget();
  }

  void _forget() {
    _positions.clear();
    _colors.clear();
    _indices.clear();
  }

  /// Cuts the shape into strips [width] wide, from left to right, so that the
  /// 3D engine can skip those outside the picture.
  List<Solid> strips(double width) {
    final strips = <int, Solid>{};
    final moved = <int, Map<int, int>>{};
    final p = _positions.view;
    final c = _colors.view;
    final indices = _indices.view;
    for (var t = 0; t < indices.length; t += 3) {
      final middle =
          (p[indices[t] * 3] + p[indices[t + 1] * 3] + p[indices[t + 2] * 3]) /
          3;
      final key = (middle / width).floor();
      final strip = strips[key] ??= Solid();
      final places = moved[key] ??= {};
      for (var k = 0; k < 3; k++) {
        final old = indices[t + k];
        strip._indices.add(
          places[old] ??= () {
            for (var i = 0; i < 3; i++) {
              strip._positions.add(p[old * 3 + i]);
            }
            for (var i = 0; i < 4; i++) {
              strip._colors.add(c[old * 4 + i]);
            }
            return strip._count - 1;
          }(),
        );
      }
    }
    return [for (final key in strips.keys.toList()..sort()) strips[key]!];
  }

  @visibleForTesting
  int get triangles => _indices.view.length ~/ 3;

  /// Hands the shape to the graphics chip and forgets it here, so that it
  /// doesn't take up memory twice. [isLit] shapes need to know which way they
  /// face.
  MeshGeometry build({bool isLit = true}) {
    final geometry = MeshGeometry.fromArrays(
      positions: _positions.view,
      colors: _colors.view,
      normals: isLit ? null : Float32List(_positions.view.length),
      indices: _indices.view,
      retainCpuData: false,
    );
    _forget();
    return geometry;
  }

  Node node(Material material, {String name = ''}) => Node(
    name: name,
    mesh: Mesh(build(isLit: material is! UnlitMaterial), material),
  );
}

/// Numbers packed four bytes each, where a normal list needs eight or more.
class _Floats {
  Float32List _data = Float32List(96);
  int _length = 0;

  int get length => _length;
  Float32List get view => Float32List.sublistView(_data, 0, _length);

  void add(double value) {
    if (_length == _data.length) {
      _data = Float32List(math.max(96, _length * 2))..setAll(0, _data);
    }
    _data[_length++] = value;
  }

  void clear() {
    _data = Float32List(0);
    _length = 0;
  }
}

class _Whole {
  Uint32List _data = Uint32List(96);
  int _length = 0;

  bool get isEmpty => _length == 0;
  Uint32List get view => Uint32List.sublistView(_data, 0, _length);

  void add(int value) {
    if (_length == _data.length) {
      _data = Uint32List(math.max(96, _length * 2))..setAll(0, _data);
    }
    _data[_length++] = value;
  }

  void clear() {
    _data = Uint32List(0);
    _length = 0;
  }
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
