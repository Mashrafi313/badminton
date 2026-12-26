import 'dart:math' as math;
import 'dart:ui';

import '../domain/court.dart';
import '../domain/match_engine.dart';
import 'court_view.dart';

/// Pulls back for high shots and moves in when the play is low, like a TV
/// camera. The floor stays at the same height on screen.
class MatchCamera {
  static const double minZoom = 0.8;
  static const double _maxZoom = 1.12;
  static const double _replayZoom = 1.4;

  double _zoom = 1;
  double _focusX = 0;

  /// How much further than the screen the scenery has to reach.
  static double overscan(double length) => length * (1 / minZoom - 1);

  void follow(MatchEngine engine, CourtView view, double dt) {
    final shuttle = engine.shuttle;
    final isRally = engine.phase == MatchPhase.rally;
    // Looks a little ahead, so the camera is ready when the shuttle peaks.
    final rise = math.max(0.0, shuttle.vy);
    final top = isRally ? shuttle.y + math.min(rise * 0.12, 1.2) : 2.5;
    final widest = [
      engine.left.x.abs(),
      engine.right.x.abs(),
      if (isRally) math.min(shuttle.x.abs(), Court.halfLength),
    ].reduce(math.max);
    final target = math.min(
      view.roomAbove / (top + 0.45),
      view.size.width / 2 / view.scale / (widest + 0.9),
    );
    _move(target.clamp(minZoom, _maxZoom), 0, dt, isRally ? 2.6 : 1.5);
  }

  /// Moves in close on the shuttle.
  void followReplay(double x, double y, CourtView view, double dt) {
    final zoom = math.min(_replayZoom, view.roomAbove / (y + 0.6));
    final reach = view.size.width / 2 / view.scale * (1 - 1 / zoom);
    _move(
      math.max(minZoom, zoom),
      (x * 0.7).clamp(-reach.abs(), reach.abs()),
      dt,
      5,
    );
  }

  void _move(double zoom, double focusX, double dt, double rate) {
    final ease = 1 - math.exp(-dt * rate);
    _zoom += (zoom - _zoom) * ease;
    _focusX += (focusX - _focusX) * ease;
  }

  void apply(Canvas canvas, CourtView view) {
    final center = view.size.width / 2;
    canvas
      ..translate(center, view.groundY)
      ..scale(_zoom)
      ..translate(-center - _focusX * view.scale, -view.groundY);
  }
}
