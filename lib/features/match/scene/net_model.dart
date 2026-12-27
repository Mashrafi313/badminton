import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../domain/court.dart';
import '../domain/net.dart';
import '../domain/shuttle.dart';
import 'solid.dart';

/// Hanging cloth: points with weight, held together by threads. The top row is
/// tied to the tape, which stays tight between the posts.
class NetCloth {
  NetCloth() {
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final i = _index(row, column);
        rest[i * 3 + 1] = Court.netHeight - 0.03 - row * _rowGap;
        rest[i * 3 + 2] = -halfWidth + column * _columnGap;
      }
    }
    points.setAll(0, rest);
    _before.setAll(0, rest);
  }

  static const int columns = 25;
  static const int rows = 7;
  static const double halfWidth = 3.05;
  static const double _columnGap = 2 * halfWidth / (columns - 1);
  static const double _rowGap = (Net.depth - 0.03) / (rows - 1);
  static const double _step = 1 / 120;
  static const double _airDrag = 1.6;
  static const int _tightness = 6;

  final Float32List rest = Float32List(columns * rows * 3);
  final Float32List points = Float32List(columns * rows * 3);
  final Float32List _before = Float32List(columns * rows * 3);
  double _waiting = 0;
  bool isMoving = false;

  static int _index(int row, int column) => row * columns + column;

  /// Something hit the net at height [y], moving at [speed] along the court.
  void push(double y, double speed) {
    isMoving = true;
    for (var row = 1; row < rows; row++) {
      for (var column = 1; column < columns - 1; column++) {
        final i = _index(row, column) * 3;
        final up = points[i + 1] - y;
        final across = points[i + 2];
        final near = math.exp(-(up * up + across * across) * 9);
        _before[i] -= speed * near * _step;
      }
    }
  }

  void update(double dt) {
    if (!isMoving) return;
    _waiting = math.min(_waiting + dt, 0.05);
    while (_waiting >= _step) {
      _waiting -= _step;
      _move();
      for (var i = 0; i < _tightness; i++) {
        _pullThreads();
      }
    }
    var motion = 0.0;
    for (var i = 0; i < points.length; i += 3) {
      motion += (points[i] - _before[i]).abs() + (points[i] - rest[i]).abs();
    }
    if (motion < 0.02) isMoving = false;
  }

  void _move() {
    const keep = 1 - _airDrag * _step;
    for (var i = columns * 3; i < points.length; i++) {
      final now = points[i];
      final fall = i % 3 == 1 ? Shuttle.gravity * _step * _step : 0.0;
      points[i] = now + (now - _before[i]) * keep - fall;
      _before[i] = now;
    }
  }

  void _pullThreads() {
    for (var row = 1; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final i = _index(row, column);
        _pull(i - columns, i, _rowGap, isTied: row == 1);
        if (column > 0) _pull(i - 1, i, _columnGap);
      }
      // The sides are tied to the posts.
      for (final column in const [0, columns - 1]) {
        final i = _index(row, column) * 3;
        points.setRange(i, i + 3, rest, i);
      }
    }
  }

  /// Threads only pull. They go slack instead of pushing.
  void _pull(int a, int b, double length, {bool isTied = false}) {
    final i = a * 3;
    final j = b * 3;
    final x = points[j] - points[i];
    final y = points[j + 1] - points[i + 1];
    final z = points[j + 2] - points[i + 2];
    final distance = math.sqrt(x * x + y * y + z * z);
    if (distance <= length) return;
    final share = (distance - length) / distance * (isTied ? 1 : 0.5);
    points[j] -= x * share;
    points[j + 1] -= y * share;
    points[j + 2] -= z * share;
    if (isTied) return;
    points[i] += x * share;
    points[i + 1] += y * share;
    points[i + 2] += z * share;
  }
}

/// Draws the cloth as threads, with its tape and posts.
class NetModel {
  NetModel(Material solidMaterial, {bool isThick = false})
    : _thickness = isThick ? 0.0065 : 0.0035 {
    const wide = NetCloth.halfWidth;
    const top = Court.netHeight;
    final frame = Solid();
    for (final z in const [-wide, wide]) {
      frame
        ..loft(
          const [Slice.round(0, 0.032), Slice.round(top + 0.02, 0.026)],
          const Color(0xFF39465A),
          at: Matrix4.translation(Vector3(0, 0, z)),
        )
        ..loft(
          const [Slice.round(0, 0.2), Slice.round(0.05, 0.17)],
          const Color(0xFF222B38),
          at: Matrix4.translation(Vector3(0, 0, z)),
          sides: 18,
        );
    }
    frame.box(
      Vector3(-0.011, top - 0.07, -wide),
      Vector3(0.011, top, wide),
      const Color(0xFFFFFFFF),
    );
    node.add(frame.node(solidMaterial));

    _placeThreads();
    _threads = MeshGeometry.fromArrays(
      positions: _positions,
      normals: Float32List(_positions.length)..fillRange(0, 1, 1),
      indices: [
        for (var i = 0; i < _positions.length ~/ 3; i += 4) ...[
          i,
          i + 1,
          i + 2,
          i,
          i + 2,
          i + 3,
        ],
      ],
      storage: GeometryStorage.updatable,
    );
    final thread = UnlitMaterial()
      ..baseColorFactor = Vector4(0.62, 0.66, 0.7, 1)
      ..doubleSided = true;
    node.add(
      Node(mesh: Mesh(_threads, thread))
        ..shadowCastingMode = ShadowCastingMode.off,
    );
  }

  static const int _acrossPerCell = 3;
  static const int _downPerCell = 2;
  static const int _uprights = (NetCloth.columns - 1) * _acrossPerCell + 1;
  static const int _levels = (NetCloth.rows - 1) * _downPerCell + 1;
  static const int _pieces =
      _uprights * (NetCloth.rows - 1) + _levels * (NetCloth.columns - 1);

  /// Half the width of a thread.
  final double _thickness;
  final Node node = Node(name: 'net');
  final NetCloth cloth = NetCloth();
  final Float32List _positions = Float32List(_pieces * 4 * 3);
  late final MeshGeometry _threads;

  void update(double dt) {
    if (!cloth.isMoving) return;
    cloth.update(dt);
    _placeThreads();
    _threads.updatePositions(_positions);
  }

  Vector3 _pointAt(double row, double column) {
    final r = math.min(row.floor(), NetCloth.rows - 2);
    final c = math.min(column.floor(), NetCloth.columns - 2);
    Vector3 corner(int down, int across) {
      final i = ((r + down) * NetCloth.columns + c + across) * 3;
      return Vector3(cloth.points[i], cloth.points[i + 1], cloth.points[i + 2]);
    }

    final v = row - r;
    final u = column - c;
    return corner(0, 0) * ((1 - v) * (1 - u)) +
        corner(0, 1) * ((1 - v) * u) +
        corner(1, 0) * (v * (1 - u)) +
        corner(1, 1) * (v * u);
  }

  void _placeThreads() {
    var next = 0;
    void piece(Vector3 a, Vector3 b, Vector3 wide) {
      for (final p in [a - wide, a + wide, b + wide, b - wide]) {
        _positions[next++] = p.x;
        _positions[next++] = p.y;
        _positions[next++] = p.z;
      }
    }

    final across = Vector3(0, 0, _thickness);
    final down = Vector3(0, _thickness, 0);
    for (var i = 0; i < _uprights; i++) {
      final column = i / _acrossPerCell;
      for (var row = 0; row < NetCloth.rows - 1; row++) {
        piece(
          _pointAt(row.toDouble(), column),
          _pointAt(row + 1.0, column),
          across,
        );
      }
    }
    for (var i = 0; i < _levels; i++) {
      final row = i / _downPerCell;
      for (var column = 0; column < NetCloth.columns - 1; column++) {
        piece(
          _pointAt(row, column.toDouble()),
          _pointAt(row, column + 1.0),
          down,
        );
      }
    }
  }
}
