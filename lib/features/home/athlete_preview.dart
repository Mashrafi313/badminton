import 'package:flutter/material.dart';

import '../../core/character.dart';
import '../match/game/athlete_painter.dart';
import '../match/game/athlete_pose.dart';

/// A gently breathing character for menus and the shop.
class AthletePreview extends StatefulWidget {
  const AthletePreview({
    required this.look,
    this.facingLeft = false,
    this.animated = true,
    super.key,
  });

  final AthleteLook look;
  final bool facingLeft;
  final bool animated;

  @override
  State<AthletePreview> createState() => _AthletePreviewState();
}

class _AthletePreviewState extends State<AthletePreview>
    with SingleTickerProviderStateMixin {
  // The bob is sin(3t), so one loop of 2π/3 seconds repeats seamlessly.
  static const double _loop = 2.0944;
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2094),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animated) _breath.repeat();
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _PreviewPainter(widget.look, _breath, widget.facingLeft),
    ),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.look, this.breath, this.facingLeft)
    : _athlete = AthletePainter(look),
      super(repaint: breath);

  final AthleteLook look;
  final Animation<double> breath;
  final bool facingLeft;
  final AthletePainter _athlete;
  final AthletePose _pose = AthletePose();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.height / 2.15).clamp(0.0, size.width / 1.7);
    canvas.translate(
      size.width / 2 - (facingLeft ? -0.25 : 0.25) * scale,
      size.height - scale * 0.1,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: scale, height: scale * 0.18),
      Paint()..color = const Color(0x40000000),
    );
    canvas.scale(facingLeft ? -scale : scale, -scale);
    _athlete.paint(
      canvas,
      _pose..breathe(breath.value * _AthletePreviewState._loop),
    );
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.look != look || old.facingLeft != facingLeft;
}
