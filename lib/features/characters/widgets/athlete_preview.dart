import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../app/app_scope.dart';
import '../../../core/character.dart';
import '../../../core/graphics_quality.dart';
import '../../match/game/athlete_painter.dart';
import '../../match/game/athlete_pose.dart';
import '../../match/scene/match_scene.dart';
import '../../match/scene/portrait_scene.dart';

/// A gently breathing character for menus and the shop.
class AthletePreview extends StatefulWidget {
  const AthletePreview({
    required this.look,
    this.facingLeft = false,
    this.animated = true,
    this.isSmall = false,
    super.key,
  });

  final AthleteLook look;
  final bool facingLeft;
  final bool animated;

  /// One of many on a card, where fine details can't be seen.
  final bool isSmall;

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

  /// The frame in which a small preview last got its portrait.
  static Duration? _lastPortraitFrame;
  GraphicsQuality? _quality;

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

  /// Null while a small preview waits for its turn. A screen full of them would
  /// freeze for a moment if all were made in the same frame.
  PortraitScene? _portraitWhenReady(GraphicsQuality quality) {
    if (_portrait == null && widget.isSmall && !_takeTurn()) return null;
    return _portrait ??= PortraitScene(
      widget.look,
      facingLeft: widget.facingLeft,
      quality: quality,
      isSmall: widget.isSmall,
    );
  }

  bool _takeTurn() {
    final scheduler = SchedulerBinding.instance;
    final frame = scheduler.currentFrameTimeStamp;
    if (_lastPortraitFrame != frame) {
      _lastPortraitFrame = frame;
      return true;
    }
    scheduler
      ..addPostFrameCallback((_) {
        if (mounted) setState(() {});
      })
      ..scheduleFrame();
    return false;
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
    final progress = AppScope.progressOf(context);
    final wants3D = progress.is3D;
    if (_quality != progress.graphics) _forgetPortrait();
    _quality = progress.graphics;
    return RepaintBoundary(
      child: ValueListenableBuilder(
        valueListenable: Graphics3D.isReady,
        builder: (context, isReady, _) {
          if (!wants3D || !isReady) {
            return CustomPaint(
              size: Size.infinite,
              painter: _FlatPainter(widget.look, _breath, widget.facingLeft),
            );
          }
          final portrait = _portraitWhenReady(progress.graphics);
          if (portrait == null) return const SizedBox.expand();
          return CustomPaint(
            size: Size.infinite,
            painter: _PortraitPainter(
              portrait,
              _breath,
              MediaQuery.devicePixelRatioOf(context),
            ),
          );
        },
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
