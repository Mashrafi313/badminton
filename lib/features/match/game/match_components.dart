import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

import '../../../core/catalog.dart';
import '../../../core/character.dart';
import '../domain/athlete.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import 'arena_painter.dart';
import 'athlete_painter.dart';
import 'court_view.dart';

typedef ViewGetter = CourtView Function();

/// The scenery, painted once per screen size and then drawn as an image.
class ArenaComponent extends Component {
  ArenaComponent(this._view, this.arena) : super(priority: 0);

  /// Extra border so camera shake never shows an edge.
  static const double _bleed = 16;

  final ViewGetter _view;
  final Arena arena;
  final Paint _paint = Paint()..filterQuality = FilterQuality.low;
  ui.Image? _image;
  CourtView? _painted;

  @override
  void render(Canvas canvas) {
    final view = _view();
    if (!identical(view, _painted)) _bake(view);
    final image = _image;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      (Offset.zero & view.size).inflate(_bleed),
      _paint,
    );
  }

  void _bake(CourtView view) {
    _painted = view;
    _image?.dispose();
    final ratio = math.min(
      2.0,
      ui.PlatformDispatcher.instance.views.first.devicePixelRatio,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(ratio)
      ..translate(_bleed, _bleed);
    paintArena(canvas, view, arena);
    final picture = recorder.endRecording();
    _image = picture.toImageSync(
      ((view.size.width + _bleed * 2) * ratio).ceil(),
      ((view.size.height + _bleed * 2) * ratio).ceil(),
    );
    picture.dispose();
  }

  @override
  void onRemove() {
    _image?.dispose();
    _image = null;
    super.onRemove();
  }
}

class NetComponent extends Component {
  NetComponent(this._view) : super(priority: 3);

  final ViewGetter _view;
  final Paint _mesh = Paint()..color = const Color(0x80FFFFFF);
  final Paint _solid = Paint()..strokeCap = StrokeCap.round;
  double _wobble = 0;
  double _time = 0;

  void shake() => _wobble = 1;

  @override
  void update(double dt) {
    _time += dt;
    _wobble = math.max(0, _wobble - dt * 1.8);
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    final s = view.scale;
    final sway = math.sin(_time * 38) * _wobble * 0.08;
    Offset point(double z, double y) {
      final base = view.floor(0, z);
      final give = sway * (1 - z * z) * (y / Court.netHeight);
      return base + Offset(give * s, -y * s);
    }

    _solid
      ..color = const Color(0xFF2A3442)
      ..strokeWidth = s * 0.09;
    canvas.drawLine(point(-1, 0), point(-1, Court.netHeight), _solid);

    _mesh.strokeWidth = math.max(1, s * 0.014);
    for (var i = 0; i <= 6; i++) {
      final y = Court.netHeight * (0.5 + i / 12);
      canvas.drawLine(point(-1, y), point(0, y), _mesh);
      canvas.drawLine(point(0, y), point(1, y), _mesh);
    }
    for (var i = -5; i <= 5; i++) {
      final z = i / 5;
      canvas.drawLine(
        point(z, Court.netHeight * 0.5),
        point(z, Court.netHeight),
        _mesh,
      );
    }
    _solid
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = s * 0.08;
    canvas.drawLine(
      point(-1, Court.netHeight),
      point(0, Court.netHeight),
      _solid,
    );
    canvas.drawLine(
      point(0, Court.netHeight),
      point(1, Court.netHeight),
      _solid,
    );
    _solid
      ..color = const Color(0xFF3B4859)
      ..strokeWidth = s * 0.11;
    canvas.drawLine(point(1, 0), point(1, Court.netHeight + 0.04), _solid);
  }
}

class PlayerComponent extends Component {
  PlayerComponent(this._view, this._engine, this.side, AthleteLook look)
    : _painter = AthletePainter(look),
      super(priority: 5);

  final ViewGetter _view;
  final MatchEngine _engine;
  final Side side;
  final AthletePainter _painter;
  final AthletePose _pose = AthletePose();
  final Paint _shadow = Paint()..color = const Color(0x47000000);
  final Paint _aura = Paint()..style = PaintingStyle.stroke;
  double _time = 0;
  double _spin = 1;

  /// Turns once on the spot after a trick shot.
  void spin() => _spin = 0;

  Athlete get _me => _engine.athlete(side);

  @override
  void update(double dt) {
    _time += dt;
    _spin = math.min(1, _spin + dt / 0.42);
    final me = _me;
    final ease = 1 - math.exp(-dt * 12);
    final run = (me.vx * side.facing / Athlete.runSpeed).clamp(-1.0, 1.0);
    _pose
      ..breath = _time
      ..run += (run - _pose.run) * ease
      ..runPhase += me.vx.abs() * dt * 3.1
      ..airborne = me.airborne;

    final over =
        _engine.phase == MatchPhase.pointOver ||
        _engine.phase == MatchPhase.finished;
    final won = _engine.lastPointWinner == side;
    _pose.cheer += ((over && won ? 1 : 0) - _pose.cheer) * ease;
    _pose.sad += ((over && !won ? 1 : 0) - _pose.sad) * ease;
    _updateArm(me, dt);
  }

  void _updateArm(Athlete me, double dt) {
    const followThrough = 0.2;
    if (me.sinceHit < followThrough) {
      final t = Curves.easeOut.transform(me.sinceHit / followThrough);
      _pose.armAngle = me.lastHitOverhead ? 105 - 135 * t : -75 + 150 * t;
      return;
    }
    final serving =
        _engine.phase == MatchPhase.serving && _engine.server == side;
    final double target;
    if (me.swing != null) {
      final overhead = _engine.shuttle.y - me.height > 1.55;
      target = overhead ? 142 : -105;
    } else {
      target = serving ? -55 : 38;
    }
    final rate = me.swing != null ? 30 : 11;
    _pose.armAngle += (target - _pose.armAngle) * (1 - math.exp(-dt * rate));
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    final s = view.scale;
    final me = _me;
    final lift = 1 - me.height * 0.35;
    canvas.drawOval(
      Rect.fromCenter(
        center: view.at(me.x, -0.02),
        width: s * 0.95 * lift,
        height: s * 0.2 * lift,
      ),
      _shadow,
    );
    if (me.energy >= 1) {
      final pulse = 0.5 + 0.5 * math.sin(_time * 7);
      canvas.drawOval(
        Rect.fromCenter(
          center: view.at(me.x, -0.02),
          width: s * (1.1 + pulse * 0.25),
          height: s * (0.26 + pulse * 0.06),
        ),
        _aura
          ..strokeWidth = s * 0.06
          ..color = Color.fromRGBO(255, 176, 46, 0.55 + pulse * 0.45),
      );
    }
    final hop = _pose.cheer * (math.sin(_time * 11)).abs() * 0.22;
    final feet = view.at(me.x, me.height + hop);
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    var turn = math.cos(_spin * math.pi * 2);
    if (turn.abs() < 0.12) turn = 0.12;
    canvas.scale(s * side.facing * turn, -s);
    _painter.paint(canvas, _pose);
    canvas.restore();
  }
}

/// Shows where the shuttle will land on a human player's side.
class LandingMarker extends Component {
  LandingMarker(this._view, this._engine, this._humans) : super(priority: 2);

  final ViewGetter _view;
  final MatchEngine _engine;
  final Set<Side> _humans;
  final Paint _paint = Paint()..style = PaintingStyle.stroke;
  double _time = 0;

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final x = _engine.landingX;
    final hitter = _engine.lastHitter;
    if (x == null || hitter == null || _engine.phase != MatchPhase.rally) {
      return;
    }
    final receiver = hitter.opponent;
    if (!_humans.contains(receiver) || x * receiver.sign < 0) return;
    final view = _view();
    final isIn = x.abs() <= Court.halfLength;
    final pulse = 0.5 + 0.5 * math.sin(_time * 10);
    final color = isIn ? const Color(0xFFFFE04A) : const Color(0xFFFF4F5E);
    for (final size in [0.5, 0.9 + pulse * 0.2]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: view.at(x, 0),
          width: view.scale * size,
          height: view.scale * size * 0.26,
        ),
        _paint
          ..strokeWidth = view.scale * 0.05
          ..color = color,
      );
    }
  }
}

class ShuttleComponent extends Component {
  ShuttleComponent(this._view, this._engine) : super(priority: 6);

  static const int _trailLength = 16;

  final ViewGetter _view;
  final MatchEngine _engine;
  final List<Offset> _trail = [];
  final Paint _shadow = Paint()..color = const Color(0x40000000);
  final Paint _line = Paint()..strokeCap = StrokeCap.round;
  final Paint _fill = Paint();
  final Paint _edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.05
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xB3102038);
  double _angle = -math.pi / 2;

  /// 0 is a normal shot, 1 a smash and 2 a super smash.
  int heat = 0;
  bool isTrick = false;

  static const _trickColor = Color(0xFFC77DFF);

  static const _heatColors = [
    Color(0xFFFFFFFF),
    Color(0xFFFFA63D),
    Color(0xFFFF4B3E),
  ];

  static final Path _feathers = Path()
    ..moveTo(-0.03, -0.055)
    ..lineTo(-0.27, -0.14)
    ..quadraticBezierTo(-0.31, 0, -0.27, 0.14)
    ..lineTo(-0.03, 0.055)
    ..close();

  @override
  void update(double dt) {
    final s = _engine.shuttle;
    if (_engine.phase == MatchPhase.rally) {
      _trail.add(Offset(s.x, s.y));
      if (_trail.length > _trailLength) _trail.removeAt(0);
      final target = math.atan2(s.vy, s.vx);
      var turn = target - _angle;
      turn = math.atan2(math.sin(turn), math.cos(turn));
      _angle += turn * (1 - math.exp(-dt * 26));
    } else {
      if (_trail.isNotEmpty) _trail.removeAt(0);
      if (_engine.phase == MatchPhase.serving) _angle = -math.pi / 2;
    }
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    final scale = view.scale;
    final s = _engine.shuttle;
    final color = isTrick ? _trickColor : _heatColors[heat];

    for (var i = 1; i < _trail.length; i++) {
      final t = i / _trail.length;
      canvas.drawLine(
        view.at(_trail[i - 1].dx, _trail[i - 1].dy),
        view.at(_trail[i].dx, _trail[i].dy),
        _line
          ..strokeWidth = scale * (0.08 + heat * 0.07) * t * 1.6
          ..color = color.withValues(
            alpha: t * (isTrick ? 0.8 : 0.5 + heat * 0.2),
          ),
      );
    }
    final near = (1 - s.y / 7).clamp(0.3, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: view.at(s.x, 0),
        width: scale * 0.34 * near,
        height: scale * 0.09 * near,
      ),
      _shadow,
    );

    final at = view.at(s.x, s.y);
    if (at.dy < 0) {
      _offscreenArrow(canvas, at.dx, scale);
      return;
    }
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (heat > 0) {
      canvas.drawCircle(
        Offset.zero,
        scale * (0.2 + heat * 0.08),
        _fill..color = color.withValues(alpha: 0.35),
      );
    }
    canvas.scale(scale * 1.55, -scale * 1.55);
    canvas.rotate(_angle);
    // A dark edge keeps it visible against any sky.
    canvas.drawPath(_feathers, _edge);
    canvas.drawCircle(const Offset(0.02, 0), 0.075, _edge);
    canvas.drawPath(_feathers, _fill..color = const Color(0xFFFFFFFF));
    _line
      ..strokeWidth = 0.014
      ..color = const Color(0xFF9FB2C6);
    for (final y in const [-0.08, 0.0, 0.08]) {
      canvas.drawLine(Offset(-0.03, y * 0.4), Offset(-0.27, y), _line);
    }
    canvas.drawLine(
      const Offset(-0.15, -0.09),
      const Offset(-0.15, 0.09),
      _line,
    );
    canvas.drawCircle(
      const Offset(0.02, 0),
      0.075,
      _fill..color = const Color(0xFFE94F4F),
    );
    canvas.drawRect(
      const Rect.fromLTRB(-0.045, -0.072, 0, 0.072),
      _fill..color = const Color(0xFFFFF4DE),
    );
    canvas.restore();
  }

  void _offscreenArrow(Canvas canvas, double x, double scale) {
    // Just below the scoreboard.
    const top = 72.0;
    final size = scale * 0.2;
    canvas.drawPath(
      Path()
        ..moveTo(x, top)
        ..lineTo(x - size, top + size * 1.4)
        ..lineTo(x + size, top + size * 1.4)
        ..close(),
      _fill..color = const Color(0xFFFFE04A),
    );
  }
}
