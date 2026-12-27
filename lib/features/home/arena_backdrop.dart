import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/catalog.dart';
import '../../core/graphics_quality.dart';
import '../match/game/arena_painter.dart';
import '../match/game/court_view.dart';
import '../match/scene/match_scene.dart';
import '../match/scene/portrait_scene.dart';

/// The village behind the menu, in 3D when the phone can.
class ArenaBackdrop extends StatelessWidget {
  const ArenaBackdrop({super.key});

  static const Arena arena = Arena.village;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return ValueListenableBuilder(
      valueListenable: Graphics3D.isReady,
      builder: (_, isReady, _) => progress.is3D && isReady
          ? LayoutBuilder(
              builder: (_, room) => _Photo(room.biggest, progress.graphics),
            )
          : const CustomPaint(size: Size.infinite, painter: _FlatBackdrop()),
    );
  }
}

/// Shows one finished picture, because a 3D model that never moves would only
/// take up memory.
class _Photo extends StatefulWidget {
  const _Photo(this.size, this.quality);

  final Size size;
  final GraphicsQuality quality;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  ui.Image? _image;

  /// Counts the pictures asked for, so that a late old one is not shown.
  int _latest = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(_take());
  }

  @override
  void didUpdateWidget(_Photo old) {
    super.didUpdateWidget(old);
    if (old.size != widget.size || old.quality != widget.quality) {
      unawaited(_take());
    }
  }

  Future<void> _take() async {
    final mine = ++_latest;
    final image = await photographArena(
      ArenaBackdrop.arena,
      size: widget.size,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
      quality: widget.quality,
    );
    if (!mounted || mine != _latest) return image?.dispose();
    if (image == null) return;
    final old = _image;
    setState(() => _image = image);
    old?.dispose();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? const CustomPaint(size: Size.infinite, painter: _FlatBackdrop())
      : RawImage(
          image: _image,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
        );
}

class _FlatBackdrop extends CustomPainter {
  const _FlatBackdrop();

  @override
  void paint(Canvas canvas, Size size) =>
      paintArena(canvas, CourtView(size), ArenaBackdrop.arena);

  @override
  bool shouldRepaint(_FlatBackdrop old) => false;
}
