import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../domain/court.dart';
import '../domain/match_engine.dart';
import '../game/court_view.dart';

/// A TV camera beside the court. It pulls back for high shots, moves in when
/// the play is low, and leans towards the action.
class SceneCamera {
  static const double _lens = 26 * math.pi / 180;
  static const double _height = 10.5 * math.pi / 180;
  static const double _turn = -10 * math.pi / 180;

  /// The part of the screen between the scoreboard and the floor line.
  static const double _playArea = 0.56;
  static const double _floorLine = 0.24;
  static const double _closest = 5.6;
  static const double _furthest = 10.4;
  static const double _replaySpan = 4.3;

  Size size = const Size(800, 380);

  /// Metres of court between the top and bottom of the screen.
  double _span = 7;
  double _focusX = 0;
  double _swing = 0;
  Offset shake = Offset.zero;
  late PerspectiveCamera camera = _build();

  void follow(MatchEngine engine, double dt) {
    final shuttle = engine.shuttle;
    final isRally = engine.phase == MatchPhase.rally;
    // Looks a little ahead, so the camera is ready when the shuttle peaks.
    final rise = math.min(math.max(0.0, shuttle.vy) * 0.12, 1.2);
    final top = isRally ? shuttle.y + rise : 2.5;
    final widest = [
      engine.left.x.abs(),
      engine.right.x.abs(),
      if (isRally) math.min(shuttle.x.abs(), Court.halfLength),
    ].reduce(math.max);
    final target = math.max(
      (top + 0.5) / _playArea,
      2 * (widest + 1.1) / size.aspectRatio,
    );
    final action = isRally ? shuttle.x : 0.0;
    _move(
      target.clamp(_closest, _furthest),
      action * 0.05,
      action * 0.006,
      dt,
      isRally ? 2.6 : 1.5,
    );
  }

  /// Moves in close on the shuttle and round to the side.
  void followReplay(double x, double y, double dt) {
    final span = math.max(_replaySpan, (y + 0.7) / _playArea);
    _move(span, x * 0.8, -0.32 * x.sign, dt, 4);
  }

  void _move(double span, double focusX, double swing, double dt, double rate) {
    final ease = 1 - math.exp(-dt * rate);
    _span += (span - _span) * ease;
    _focusX += (focusX - _focusX) * ease;
    _swing += (swing - _swing) * ease;
    camera = _build();
  }

  PerspectiveCamera _build() {
    final distance = _span / 2 / math.tan(_lens / 2);
    final target = Vector3(
      _focusX + shake.dx,
      _span * _floorLine + shake.dy,
      0,
    );
    final turn = _turn + _swing;
    final away = Vector3(
      math.sin(turn) * math.cos(_height),
      math.sin(_height),
      -math.cos(turn) * math.cos(_height),
    );
    return PerspectiveCamera(
      fovRadiansY: _lens,
      position: target + away * distance,
      target: target,
      fovNear: 0.5,
      fovFar: 200,
    );
  }

  late final CourtView view = _SceneView(this);
}

/// Lets sparks, rings and words find their place on top of the 3D picture.
class _SceneView implements CourtView {
  _SceneView(this._owner);

  final SceneCamera _owner;

  @override
  Size get size => _owner.size;

  @override
  double get scale => size.height / _owner._span;

  @override
  double get groundY => at(0, 0).dy;

  @override
  double get roomAbove => _owner._span * SceneCamera._playArea;

  Offset _project(double x, double y, double z) =>
      _owner.camera.worldToScreen(Vector3(x, y, z), size) ??
      const Offset(-999, -999);

  @override
  Offset at(double x, double y) => _project(x, y, 0);

  @override
  Offset floor(double x, double z) => _project(x, 0, -z * 2.59);
}
