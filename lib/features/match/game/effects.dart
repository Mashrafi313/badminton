import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'court_view.dart';

class _Particle {
  _Particle(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color)
    : maxLife = life;

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double size;
  final Color color;
}

class _Ring {
  _Ring(this.x, this.y, this.color, this.size);

  final double x;
  final double y;
  final Color color;
  final double size;
  double age = 0;
}

class _Label {
  _Label(this.x, this.y, String text, Color color, double size)
    : painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            shadows: const [Shadow(offset: Offset(0, 2), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  final double x;
  final double y;
  final TextPainter painter;
  double age = 0;
}

/// Short-lived sparks, rings and pop-up words, positioned in court metres.
class EffectsComponent extends Component {
  EffectsComponent(this._view) : super(priority: 10);

  static const int _maxParticles = 160;
  static const double _ringLife = 0.3;
  static const double _labelLife = 0.9;

  final CourtView Function() _view;
  final math.Random _random = math.Random();
  final List<_Particle> _particles = [];
  final List<_Ring> _rings = [];
  final List<_Label> _labels = [];
  final Paint _paint = Paint();
  final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;

  void burst(double x, double y, List<Color> colors, int count, double speed) {
    for (var i = 0; i < count && _particles.length < _maxParticles; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final v = speed * (0.3 + _random.nextDouble() * 0.7);
      _particles.add(
        _Particle(
          x,
          y,
          math.cos(angle) * v,
          math.sin(angle) * v,
          0.3 + _random.nextDouble() * 0.4,
          0.03 + _random.nextDouble() * 0.05,
          colors[i % colors.length],
        ),
      );
    }
  }

  void confetti() {
    const colors = [
      Color(0xFFFFCB45),
      Color(0xFFFF4F5E),
      Color(0xFF4CC3FF),
      Color(0xFFC8F03C),
    ];
    for (var i = 0; i < 110 && _particles.length < _maxParticles; i++) {
      _particles.add(
        _Particle(
          _random.nextDouble() * 13 - 6.5,
          4.6 + _random.nextDouble() * 2,
          _random.nextDouble() * 2 - 1,
          _random.nextDouble() * 2,
          1.4 + _random.nextDouble(),
          0.05 + _random.nextDouble() * 0.05,
          colors[i % colors.length],
        ),
      );
    }
  }

  void ring(double x, double y, Color color, double size) =>
      _rings.add(_Ring(x, y, color, size));

  void label(double x, double y, String text, Color color, {double size = 20}) {
    if (_labels.length > 3) _labels.removeAt(0).painter.dispose();
    // Sizes are for a screen 393 high, and follow the real one.
    final scale = _view().size.height / 393;
    _labels.add(_Label(x, y, text, color, size * scale));
  }

  @override
  void update(double dt) {
    for (final p in _particles) {
      p.life -= dt;
      p.vy -= 6 * dt;
      p.x += p.vx * dt;
      p.y = math.max(0.02, p.y + p.vy * dt);
    }
    _particles.removeWhere((p) => p.life <= 0);
    for (final r in _rings) {
      r.age += dt;
    }
    _rings.removeWhere((r) => r.age >= _ringLife);
    for (final l in _labels) {
      l.age += dt;
    }
    _labels.removeWhere((l) {
      if (l.age < _labelLife) return false;
      l.painter.dispose();
      return true;
    });
  }

  @override
  void render(Canvas canvas) {
    final view = _view();
    for (final p in _particles) {
      final fade = p.life / p.maxLife;
      canvas.drawCircle(
        view.at(p.x, p.y),
        p.size * view.scale * (0.4 + 0.6 * fade),
        _paint..color = p.color.withValues(alpha: fade),
      );
    }
    for (final r in _rings) {
      final t = r.age / _ringLife;
      canvas.drawCircle(
        view.at(r.x, r.y),
        view.scale * r.size * (0.25 + 0.75 * t),
        _ringPaint
          ..strokeWidth = view.scale * 0.09 * (1 - t)
          ..color = r.color.withValues(alpha: 1 - t),
      );
    }
    for (final l in _labels) {
      // Pops in, rises, then shrinks away.
      final pop = math.min(1.0, l.age * 9);
      final shrink = math.min(1.0, (_labelLife - l.age) * 7);
      final scale = pop * shrink * (1 + 0.35 * math.max(0, 0.2 - l.age) * 5);
      final at = view.at(l.x, l.y + l.age * 0.5);
      final half = l.painter.width / 2 + 8;
      canvas.save();
      canvas.translate(
        at.dx.clamp(half, math.max(half, view.size.width - half)),
        math.max(70, at.dy),
      );
      canvas.scale(scale);
      l.painter.paint(
        canvas,
        Offset(-l.painter.width / 2, -l.painter.height / 2),
      );
      canvas.restore();
    }
  }

  @override
  void onRemove() {
    for (final l in _labels) {
      l.painter.dispose();
    }
    _labels.clear();
    super.onRemove();
  }
}
