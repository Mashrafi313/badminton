import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/catalog.dart';
import '../match/game/arena_painter.dart';
import '../match/game/court_view.dart';
import '../match/scene/match_scene.dart';
import '../match/scene/portrait_scene.dart';

/// The beach behind the menu, in 3D when the phone can.
class ArenaBackdrop extends StatelessWidget {
  const ArenaBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final wants3D = AppScope.progressOf(context).is3D;
    return ValueListenableBuilder(
      valueListenable: Graphics3D.isReady,
      builder: (_, isReady, _) => wants3D && isReady
          ? const _SolidBackdrop()
          : const CustomPaint(painter: _FlatBackdrop()),
    );
  }
}

class _SolidBackdrop extends StatefulWidget {
  const _SolidBackdrop();

  @override
  State<_SolidBackdrop> createState() => _SolidBackdropState();
}

class _SolidBackdropState extends State<_SolidBackdrop> {
  final BackdropScene _scene = BackdropScene(Arena.beach);

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SolidPainter(_scene, MediaQuery.devicePixelRatioOf(context)),
  );
}

class _SolidPainter extends CustomPainter {
  const _SolidPainter(this.scene, this.pixelRatio);

  final BackdropScene scene;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) =>
      scene.render(canvas, size, pixelRatio);

  @override
  bool shouldRepaint(_SolidPainter old) => old.scene != scene;
}

class _FlatBackdrop extends CustomPainter {
  const _FlatBackdrop();

  @override
  void paint(Canvas canvas, Size size) =>
      paintArena(canvas, CourtView(size), Arena.beach);

  @override
  bool shouldRepaint(_FlatBackdrop old) => false;
}
