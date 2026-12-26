import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../../core/catalog.dart';
import '../../../core/character.dart';
import '../../../core/game_audio.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import 'arena_painter.dart';
import 'athlete_animator.dart';
import 'athlete_painter.dart';
import 'athlete_pose.dart';
import 'court_view.dart';
import 'match_camera.dart';
import 'replay.dart';
import 'soft_shadow.dart';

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
      _margin(view).inflateRect(Offset.zero & view.size),
      _paint,
    );
  }

  /// Room for the camera to pull back, plus a border for its shaking.
  static EdgeInsets _margin(CourtView view) {
    final side = MatchCamera.overscan(view.size.width / 2) + _bleed;
    return EdgeInsets.fromLTRB(
      side,
      MatchCamera.overscan(view.groundY) + _bleed,
      side,
      MatchCamera.overscan(view.size.height - view.groundY) + _bleed,
    );
  }

  void _bake(CourtView view) {
    _painted = view;
    _image?.dispose();
    final ratio = math.min(
      2.0,
      ui.PlatformDispatcher.instance.views.first.devicePixelRatio,
    );
    final margin = _margin(view);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(ratio)
      ..translate(margin.left, margin.top);
    paintArena(canvas, view, arena, margin: margin);
    final picture = recorder.endRecording();
    _image = picture.toImageSync(
      ((view.size.width + margin.horizontal) * ratio).ceil(),
      ((view.size.height + margin.vertical) * ratio).ceil(),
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
  PlayerComponent(
    this._view,
    this._engine,
    this.side,
    AthleteLook look, {
    required this.isFloorShiny,
    required this.onSound,
  }) : _painter = AthletePainter(look),
       _animator = AthleteAnimator(_engine, side),
       super(priority: 5);

  final ViewGetter _view;
  final MatchEngine _engine;
  final Side side;
  final bool isFloorShiny;
  final void Function(Sfx sound, double volume) onSound;
  final AthletePainter _painter;
  final AthleteAnimator _animator;
  final SoftShadow _shadow = SoftShadow(0.42);
  final Paint _reflection = Paint()..color = const Color(0x26000000);
  final Paint _aura = Paint()..style = PaintingStyle.stroke;
  final Paint _swing = Paint();
  double _time = 0;
  double _spin = 1;

  /// A moment to show instead of the live match.
  PlayerFrame? replay;

  /// Turns once on the spot after a trick shot.
  void spin() => _spin = 0;

  /// Swings the racket through the point where it met the shuttle.
  void strike(double x, double y) => _animator.strike(x, y);

  @override
  void update(double dt) {
    _time += dt;
    if (replay != null) return;
    _spin = math.min(1, _spin + dt / 0.42);
    _animator.update(dt);
    if (_animator.hasStepped) onSound(Sfx.step, 0.3);
    // Only a polished floor squeaks.
    if (_animator.hasSqueaked && isFloorShiny) onSound(Sfx.squeak, 0.4);
  }

  PlayerFrame get frame {
    final me = _engine.athlete(side);
    final pose = _animator.pose;
    final hop = pose.cheer * math.sin(_time * 11).abs() * 0.22;
    final turn = math.cos(_spin * math.pi * 2);
    return PlayerFrame(
      x: me.x,
      height: me.height + hop,
      turn: turn.abs() < 0.12 ? 0.12 : turn,
      spin: _spin * math.pi * 2,
      isCharged: me.energy >= 1,
      pose: pose,
    );
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    final s = view.scale;
    final frame = replay ?? this.frame;
    if (isFloorShiny) _reflect(canvas, view, frame);
    _shade(canvas, view, frame);
    if (frame.isCharged) {
      final pulse = 0.5 + 0.5 * math.sin(_time * 7);
      canvas.drawOval(
        Rect.fromCenter(
          center: view.at(frame.x, -0.02),
          width: s * (1.1 + pulse * 0.25),
          height: s * (0.26 + pulse * 0.06),
        ),
        _aura
          ..strokeWidth = s * 0.06
          ..color = Color.fromRGBO(255, 176, 46, 0.55 + pulse * 0.45),
      );
    }
    final feet = view.at(frame.x, frame.height);
    canvas
      ..save()
      ..translate(feet.dx, feet.dy)
      ..scale(s * side.facing * frame.turn, -s);
    _painter.paint(canvas, frame.pose);
    canvas.restore();
  }

  /// The blur a fast racket leaves behind, for the 3D picture.
  void paintSwing(Canvas canvas, CourtView view) {
    final frame = replay ?? this.frame;
    final trail = frame.pose.racketTrail;
    if (trail.length < 3) return;
    final points = [
      for (final p in trail)
        view.at(frame.x + p.dx * side.facing, frame.height + p.dy),
    ];
    // One ribbon that widens and brightens towards the racket.
    final near = <Offset>[];
    final far = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final before = points[math.max(0, i - 1)];
      final after = points[math.min(points.length - 1, i + 1)];
      final along = after - before;
      final wide = view.scale * 0.13 * i / (points.length - 1);
      final out = along.distance < 0.01
          ? Offset.zero
          : Offset(-along.dy, along.dx) / along.distance * wide;
      near.add(points[i] + out);
      far.add(points[i] - out);
    }
    canvas.drawPath(
      Path()..addPolygon([...near, ...far.reversed], true),
      _swing
        ..shader = ui.Gradient.linear(points.first, points.last, const [
          Color(0x00FFFFFF),
          Color(0x59FFFFFF),
        ]),
    );
  }

  /// A wide shadow under the body and a small dark one under each foot.
  void _shade(Canvas canvas, CourtView view, PlayerFrame frame) {
    final s = view.scale;
    final pose = frame.pose;
    final lift = (1 - frame.height * 0.35).clamp(0.4, 1.0);
    _shadow.paint(
      canvas,
      view.at(frame.x + pose.pelvis.dx * side.facing, -0.03),
      s * 1.5 * lift,
      s * 0.3 * lift,
    );
    for (final foot in [pose.nearFoot, pose.farFoot]) {
      final gap = foot.ankle.dy - AthletePose.ankleHeight + frame.height;
      final near = (1 - gap * 3).clamp(0.0, 1.0);
      if (near == 0) continue;
      _shadow.paint(
        canvas,
        view.at(frame.x + (foot.ankle.dx + 0.05) * side.facing, -0.01),
        s * 0.46 * near,
        s * 0.12 * near,
      );
    }
  }

  void _reflect(Canvas canvas, CourtView view, PlayerFrame frame) {
    final s = view.scale;
    final feet = view.at(frame.x, 0);
    canvas
      ..saveLayer(
        Rect.fromLTRB(
          feet.dx - s * 1.8,
          feet.dy - s * 0.1,
          feet.dx + s * 1.8,
          feet.dy + s * 1.7,
        ),
        _reflection,
      )
      ..translate(feet.dx, feet.dy)
      ..scale(s * side.facing * frame.turn, s * 0.55)
      ..translate(0, frame.height);
    _painter.paint(canvas, frame.pose);
    canvas.restore();
  }
}

/// Darkens the corners of the screen, like a camera lens.
class VignetteComponent extends Component {
  VignetteComponent(this._view) : super(priority: 20);

  final ViewGetter _view;
  final Paint _paint = Paint();
  CourtView? _prepared;

  @override
  void render(Canvas canvas) {
    final view = _view();
    final screen = Offset.zero & view.size;
    if (!identical(view, _prepared)) {
      _prepared = view;
      _paint.shader = const RadialGradient(
        radius: 1.15,
        colors: [Color(0x00000000), Color(0x00000000), Color(0x73000000)],
        stops: [0, 0.6, 1],
      ).createShader(screen);
    }
    canvas.drawRect(screen, _paint);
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
  ShuttleComponent(this._view, this._engine, {required this.color})
    : super(priority: 6);

  final Color color;

  static const int _trailLength = 16;

  /// Larger than life, so that it can be followed on a phone.
  static const double _size = 0.9;
  static const double _lyingAngle = 0.3;

  final ViewGetter _view;
  final MatchEngine _engine;
  final List<Offset> _trail = [];
  final SoftShadow _shadow = SoftShadow(0.4);
  final Paint _line = Paint()..strokeCap = StrokeCap.round;
  final Paint _fill = Paint();
  final Paint _edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.04
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xB3102038);
  double _angle = -math.pi / 2;
  double _turning = 0;
  double _roll = 0;

  /// A moment to show instead of the live match.
  ShuttleFrame? replay;

  /// 0 is a normal shot, 1 a smash and 2 a super smash.
  int heat = 0;
  bool isTrick = false;

  static const _trickColor = Color(0xFFC77DFF);

  late final _heatColors = [color, Color(0xFFFFA63D), Color(0xFFFF4B3E)];

  static final Path _feathers = Path()
    ..moveTo(-0.03, -0.055)
    ..lineTo(-0.27, -0.14)
    ..quadraticBezierTo(-0.31, 0, -0.27, 0.14)
    ..lineTo(-0.03, 0.055)
    ..close();

  @override
  void update(double dt) {
    if (replay != null) return;
    final s = _engine.shuttle;
    if (_engine.phase == MatchPhase.rally) {
      _trail.add(Offset(s.x, s.y));
      if (_trail.length > _trailLength) _trail.removeAt(0);
      _roll += dt * 14;
      _tumble(math.atan2(s.vy, s.vx), dt);
    } else {
      if (_trail.isNotEmpty) _trail.removeAt(0);
      if (_engine.phase == MatchPhase.serving) {
        _angle = -math.pi / 2;
        _turning = 0;
      } else if (s.isOnFloor && s.vy <= 0) {
        // Tips over and lies on its side, with the cork touching the floor.
        final isRight = math.cos(_angle) >= 0;
        _tumble(isRight ? -_lyingAngle : math.pi + _lyingAngle, dt);
      } else if (s.speed > 0.5) {
        _tumble(math.atan2(s.vy, s.vx), dt);
      }
    }
  }

  /// The cork always wants to lead. After a hit the shuttle flips over, swings
  /// past and settles, as the feathers drag behind.
  void _tumble(double heading, double dt) {
    const steps = 4;
    final step = math.min(dt, 1 / 20) / steps;
    for (var i = 0; i < steps; i++) {
      final gap = heading - _angle;
      final turn = math.atan2(math.sin(gap), math.cos(gap));
      _turning += (turn * 1100 - _turning * 24) * step;
      _angle += _turning * step;
    }
  }

  ShuttleFrame get frame {
    final s = _engine.shuttle;
    return ShuttleFrame(
      position: Offset(s.x, s.y),
      speed: _engine.phase == MatchPhase.rally ? s.speed : 0,
      angle: _angle,
      roll: _roll,
      heat: heat,
      isTrick: isTrick,
      trail: _trail,
    );
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    final scale = view.scale;
    final frame = replay ?? this.frame;
    final color = frame.isTrick ? _trickColor : _heatColors[frame.heat];
    paintTrail(canvas, view);

    final height = frame.position.dy;
    final near = (1 - height / 7).clamp(0.3, 1.0);
    _shadow.paint(
      canvas,
      view.at(frame.position.dx, 0),
      scale * 0.5 * near,
      scale * 0.13 * near,
    );

    final at = view.at(frame.position.dx, height);
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    if (frame.heat > 0) {
      canvas.drawCircle(
        Offset.zero,
        scale * (0.12 + frame.heat * 0.06),
        _fill..color = color.withValues(alpha: 0.3),
      );
    }
    canvas
      ..scale(scale * _size, -scale * _size)
      ..rotate(frame.angle);
    _blur(canvas, frame.speed);
    _paintShuttle(canvas, frame.roll);
    canvas.restore();
  }

  void paintTrail(Canvas canvas, CourtView view) {
    final frame = replay ?? this.frame;
    final color = frame.isTrick ? _trickColor : _heatColors[frame.heat];
    final trail = frame.trail;
    for (var i = 1; i < trail.length; i++) {
      final t = i / trail.length;
      canvas.drawLine(
        view.at(trail[i - 1].dx, trail[i - 1].dy),
        view.at(trail[i].dx, trail[i].dy),
        _line
          ..strokeWidth = view.scale * (0.07 + frame.heat * 0.05) * t * 1.5
          ..color = color.withValues(
            alpha: t * (frame.isTrick ? 0.7 : 0.4 + frame.heat * 0.2),
          ),
      );
    }
  }

  /// Faint copies behind a fast shuttle, as a camera would catch it.
  void _blur(Canvas canvas, double speed) {
    if (speed < 12) return;
    _fill.color = const Color(0x2EFFFFFF);
    for (var i = 3; i > 0; i--) {
      canvas.drawPath(_feathers.shift(Offset(-i * speed * 0.0065, 0)), _fill);
    }
  }

  void _paintShuttle(Canvas canvas, double roll) {
    // A dark edge keeps it visible against any sky.
    canvas
      ..drawPath(_feathers, _edge)
      ..drawCircle(const Offset(0.02, 0), 0.075, _edge)
      ..drawPath(_feathers, _fill..color = color);
    // The quills go round as the shuttle spins.
    _line
      ..strokeWidth = 0.014
      ..color = Color.lerp(color, const Color(0xFF3F658D), 0.5)!;
    for (var i = 0; i < 4; i++) {
      final y = math.cos((roll + i * math.pi / 4) % math.pi) * 0.13;
      canvas.drawLine(Offset(-0.03, y * 0.4), Offset(-0.27, y), _line);
    }
    canvas
      ..drawLine(const Offset(-0.15, -0.09), const Offset(-0.15, 0.09), _line)
      ..drawCircle(
        const Offset(0.02, 0),
        0.075,
        _fill..color = const Color(0xFFE94F4F),
      )
      ..drawRect(
        const Rect.fromLTRB(-0.045, -0.072, 0, 0.072),
        _fill..color = const Color(0xFFFFF4DE),
      );
  }
}
