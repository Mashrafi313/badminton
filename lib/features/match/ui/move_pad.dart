import 'package:flutter/material.dart';

import '../../../app/palette.dart';

/// An oval that runs the player left and right, and jumps when the thumb
/// touches or slides into its top part.
class MovePad extends StatefulWidget {
  const MovePad({
    required this.size,
    required this.onMove,
    required this.onJump,
    super.key,
  });

  final Size size;
  final ValueChanged<double> onMove;
  final VoidCallback onJump;

  @override
  State<MovePad> createState() => _MovePadState();
}

class _MovePadState extends State<MovePad> {
  /// Share of the height that counts as the jump zone.
  static const double _jumpZone = 0.33;

  /// The thumb must come back below this before it can jump again.
  static const double _rearmLine = 0.42;
  static const double _deadZone = 8;
  static const double _fullSpeedAt = 28;

  final ValueNotifier<Offset?> _thumb = ValueNotifier(null);
  int? _pointer;
  bool _jumpReady = true;

  @override
  void dispose() {
    _thumb.dispose();
    super.dispose();
  }

  void _update(Offset position) {
    final dx = position.dx - widget.size.width / 2;
    widget.onMove(
      dx.abs() < _deadZone ? 0 : (dx / _fullSpeedAt).clamp(-1.0, 1.0),
    );
    final height = position.dy / widget.size.height;
    if (height < _jumpZone && _jumpReady) {
      _jumpReady = false;
      widget.onJump();
    } else if (height > _rearmLine) {
      _jumpReady = true;
    }
    _thumb.value = position;
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _jumpReady = true;
    _thumb.value = null;
    widget.onMove(0);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Slide to run, push up to jump',
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_pointer != null) return;
        _pointer = event.pointer;
        _update(event.localPosition);
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer) _update(event.localPosition);
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: RepaintBoundary(
        child: CustomPaint(size: widget.size, painter: _PadPainter(_thumb)),
      ),
    ),
  );
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.thumb) : super(repaint: thumb);

  final ValueNotifier<Offset?> thumb;

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Offset.zero & size;
    final center = oval.center;
    final position = thumb.value;
    final dx = position == null ? 0.0 : position.dx - center.dx;
    final jumping =
        position != null && position.dy < size.height * _MovePadState._jumpZone;

    canvas.drawOval(oval, Paint()..color = const Color(0x8C081726));
    canvas.save();
    canvas.clipPath(Path()..addOval(oval));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * _MovePadState._jumpZone),
      Paint()
        ..color = jumping ? const Color(0x99C8F03C) : const Color(0x26FFFFFF),
    );
    canvas.restore();
    canvas.drawOval(
      oval.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x80FFFFFF),
    );

    final reach = size.width * 0.33;
    final tip = size.height * 0.11;
    final middle = size.height * 0.62;
    _arrow(
      canvas,
      Offset(center.dx - reach, middle),
      Offset(-tip, 0),
      active: dx < -_MovePadState._deadZone,
    );
    _arrow(
      canvas,
      Offset(center.dx + reach, middle),
      Offset(tip, 0),
      active: dx > _MovePadState._deadZone,
    );
    _arrow(
      canvas,
      Offset(center.dx, size.height * 0.17),
      Offset(0, -tip * 0.7),
      active: false,
    );

    final knob = position == null
        ? Offset(center.dx, middle)
        : Offset(
            position.dx.clamp(size.width * 0.16, size.width * 0.84),
            position.dy.clamp(size.height * 0.2, size.height * 0.75),
          );
    final radius = size.height * 0.2;
    canvas
      ..drawCircle(
        knob,
        radius,
        Paint()
          ..color = position == null ? const Color(0x59FFFFFF) : Palette.lime,
      )
      ..drawCircle(
        knob,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Palette.text,
      );
  }

  void _arrow(Canvas canvas, Offset at, Offset tip, {required bool active}) {
    final across = Offset(tip.dy, tip.dx) * 1.3;
    canvas.drawPath(
      Path()
        ..moveTo((at - tip + across).dx, (at - tip + across).dy)
        ..lineTo((at + tip).dx, (at + tip).dy)
        ..lineTo((at - tip - across).dx, (at - tip - across).dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = active ? Palette.lime : Palette.text,
    );
  }

  @override
  bool shouldRepaint(_PadPainter old) => old.thumb != thumb;
}
