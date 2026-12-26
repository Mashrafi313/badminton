import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/palette.dart';
import '../domain/court.dart';

/// A circle with one quarter per shot. A shot is played on touch down, and
/// again whenever the finger slides into another quarter.
class ShotWheel extends StatefulWidget {
  const ShotWheel({required this.diameter, required this.onShot, super.key});

  final double diameter;
  final ValueChanged<ShotType> onShot;

  /// Clockwise from the top.
  static const shots = [
    ShotType.smash,
    ShotType.clear,
    ShotType.drop,
    ShotType.trick,
  ];

  /// Radius of the neutral centre as a share of the wheel's radius.
  static const double hub = 0.24;

  @override
  State<ShotWheel> createState() => _ShotWheelState();
}

class _ShotWheelState extends State<ShotWheel> {
  /// How far past an edge, in quarters, a sliding finger must go to switch.
  static const double _stickiness = 0.08;

  final ValueNotifier<Offset?> _thumb = ValueNotifier(null);
  int? _pointer;
  ShotType? _active;

  @override
  void dispose() {
    _thumb.dispose();
    super.dispose();
  }

  void _update(Offset position) {
    final radius = widget.diameter / 2;
    final offset = position - Offset(radius, radius);
    _thumb.value = offset;
    if (offset.distance < radius * ShotWheel.hub) return;
    // 0 is the top, counted clockwise in quarters.
    final turn = (math.atan2(offset.dx, -offset.dy) / (math.pi / 2)) % 4;
    final shot = ShotWheel.shots[turn.round() % 4];
    if (shot == _active) return;
    final pastEdge = 0.5 - (turn - turn.round()).abs();
    if (_active != null && pastEdge < _stickiness) return;
    widget.onShot(shot);
    setState(() => _active = shot);
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _thumb.value = null;
    setState(() => _active = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (event) {
      // A second finger takes over, for quick tapping with two fingers.
      _pointer = event.pointer;
      _active = null;
      _update(event.localPosition);
    },
    onPointerMove: (event) {
      if (event.pointer == _pointer) _update(event.localPosition);
    },
    onPointerUp: _release,
    onPointerCancel: _release,
    child: SizedBox.square(
      dimension: widget.diameter,
      child: CustomPaint(
        painter: _WheelPainter(_active, _thumb),
        child: Stack(
          children: [
            for (final (i, shot) in ShotWheel.shots.indexed)
              Align(
                alignment: const [
                  Alignment(0, -0.88),
                  Alignment(0.9, 0),
                  Alignment(0, 0.88),
                  Alignment(-0.9, 0),
                ][i],
                child: _ShotLabel(
                  shot: shot,
                  isActive: shot == _active,
                  size: widget.diameter,
                  onTap: () => widget.onShot(shot),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

(String, IconData) _describe(ShotType shot) => switch (shot) {
  ShotType.smash => ('Smash', Icons.bolt_rounded),
  ShotType.clear => ('Clear', Icons.north_east_rounded),
  ShotType.drop => ('Drop', Icons.south_east_rounded),
  ShotType.trick => ('Trick', Icons.auto_awesome_rounded),
};

class _ShotLabel extends StatelessWidget {
  const _ShotLabel({
    required this.shot,
    required this.isActive,
    required this.size,
    required this.onTap,
  });

  final ShotType shot;
  final bool isActive;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = _describe(shot);
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        width: size * 0.32,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: size * 0.17,
              color: isActive ? Palette.ink : Palette.text,
            ),
            Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: size * 0.088,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: isActive ? Palette.ink : Palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shares its look with the move pad: dark glass, white lines, lime touch.
class _WheelPainter extends CustomPainter {
  const _WheelPainter(this.active, this.thumb) : super(repaint: thumb);

  final ShotType? active;
  final ValueNotifier<Offset?> thumb;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final hub = radius * ShotWheel.hub;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0x8C081726));

    if (active case final shot?) {
      final start =
          -math.pi * 0.75 + ShotWheel.shots.indexOf(shot) * math.pi / 2;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..arcTo(
            Rect.fromCircle(center: center, radius: radius - 2),
            start,
            math.pi / 2,
            false,
          )
          ..close(),
        Paint()..color = const Color(0xD9C8F03C),
      );
    }

    final divider = Paint()
      ..strokeWidth = 1.5
      ..color = const Color(0x40FFFFFF);
    for (var i = 0; i < 4; i++) {
      final angle = math.pi / 4 + i * math.pi / 2;
      final edge = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + edge * (hub + 5),
        center + edge * (radius - 6),
        divider,
      );
    }
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x80FFFFFF),
    );

    // The knob leans towards the thumb.
    final pull = thumb.value;
    final lean = pull == null || pull.distance == 0
        ? Offset.zero
        : pull / pull.distance * math.min(pull.distance, hub * 0.55);
    canvas
      ..drawCircle(
        center + lean,
        hub * 0.86,
        Paint()..color = pull == null ? const Color(0x59FFFFFF) : Palette.lime,
      )
      ..drawCircle(
        center + lean,
        hub * 0.86,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Palette.text,
      );
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.active != active;
}
