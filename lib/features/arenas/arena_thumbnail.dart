import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/catalog.dart';
import '../match/game/arena_painter.dart';
import '../match/game/court_view.dart';

/// A small picture of an arena.
class ArenaThumbnail extends StatelessWidget {
  const ArenaThumbnail(this.arena, {required this.size, super.key});

  final Arena arena;
  final Size size;

  /// Painted once and shared by every screen, because an arena has far too
  /// many shapes to draw again in each frame of a scroll or a fade.
  static final Map<Arena, ui.Image> _pictures = {};

  static const Size _pixels = Size(408, 232);

  /// Drawn as large as a phone and then shrunk, as lines have a least width.
  static const double _width = 800;

  static ui.Image _paint(Arena arena) {
    final scale = _pixels.width / _width;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    paintArena(canvas, CourtView(_pixels / scale), arena);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      _pixels.width.toInt(),
      _pixels.height.toInt(),
    );
    picture.dispose();
    return image;
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size.height / 6),
    child: RawImage(
      image: _pictures[arena] ??= _paint(arena),
      width: size.width,
      height: size.height,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    ),
  );
}
