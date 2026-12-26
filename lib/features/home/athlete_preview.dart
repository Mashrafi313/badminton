import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/character.dart';
import '../match/game/athlete_painter.dart';
import '../match/game/athlete_pose.dart';
import '../match/scene/match_scene.dart';
import '../match/scene/portrait_scene.dart';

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
  PortraitScene? _portrait;

  @override
  void initState() {
    super.initState();
    if (widget.animated) _breath.repeat();
  }

  @override
  void didUpdateWidget(AthletePreview old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look || old.facingLeft != widget.facingLeft) {
      _forgetPortrait();
    }
  }

  void _forgetPortrait() {
    _portrait?.dispose();
    _portrait = null;
  }

  @override
  void dispose() {
    _forgetPortrait();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wants3D = AppScope.progressOf(context).is3D;
    return RepaintBoundary(
      child: ValueListenableBuilder(
        valueListenable: Graphics3D.isReady,
        builder: (context, isReady, _) => CustomPaint(
          size: Size.infinite,
          painter: wants3D && isReady
              ? _PortraitPainter(
                  _portrait ??= PortraitScene(
                    widget.look,
                    facingLeft: widget.facingLeft,
                  ),
                  _breath,
                  MediaQuery.devicePixelRatioOf(context),
                )
              : _FlatPainter(widget.look, _breath, widget.facingLeft),
        ),
      ),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.portrait, this.breath, this.pixelRatio)
    : super(repaint: breath);

  final PortraitScene portrait;
  final Animation<double> breath;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) => portrait.render(
    canvas,
    size,
    breath.value * _AthletePreviewState._loop,
    pixelRatio,
  );

  @override
  bool shouldRepaint(_PortraitPainter old) =>
      old.portrait != portrait || old.pixelRatio != pixelRatio;
}

class _FlatPainter extends CustomPainter {
  _FlatPainter(this.look, this.breath, this.facingLeft)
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
  bool shouldRepaint(_FlatPainter old) =>
      old.look != look || old.facingLeft != facingLeft;
}
