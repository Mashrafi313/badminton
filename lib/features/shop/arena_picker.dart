import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../match/game/arena_painter.dart';
import '../match/game/court_view.dart';
import 'racket_care.dart';

/// Chooses an arena. A locked one can be bought on the spot.
class ArenaRow extends StatelessWidget {
  const ArenaRow({required this.selected, required this.onSelected, super.key});

  final Arena selected;
  final ValueChanged<Arena> onSelected;

  Future<void> _choose(BuildContext context, Arena arena) async {
    final progress = AppScope.progressOf(context);
    if (!progress.ownsArena(arena)) {
      final wants = await showDialog<bool>(
        context: context,
        builder: (_) => _UnlockDialog(arena),
      );
      if (wants != true || !context.mounted) return;
      if (!progress.unlockArena(arena)) return showTooExpensive(context);
    }
    onSelected(arena);
  }

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return ChoiceRow(
      label: 'Arena',
      options: {
        for (final a in Arena.values)
          a: progress.ownsArena(a) ? a.label : '${a.label} 🔒 ${a.price}',
      },
      selected: selected,
      onSelected: (a) => _choose(context, a),
    );
  }
}

class _UnlockDialog extends StatelessWidget {
  const _UnlockDialog(this.arena);

  final Arena arena;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Unlock ${arena.label}?'),
    content: Text('It costs ${arena.price} coins and is yours forever.'),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Not now'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('Unlock', style: TextStyle(color: Palette.gold)),
      ),
    ],
  );
}

/// A small picture of an arena.
class ArenaThumbnail extends StatelessWidget {
  const ArenaThumbnail(this.arena, {required this.size, super.key});

  final Arena arena;
  final Size size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size.height / 6),
    child: RepaintBoundary(
      child: CustomPaint(size: size, painter: _ArenaPainter(arena)),
    ),
  );
}

class _ArenaPainter extends CustomPainter {
  const _ArenaPainter(this.arena);

  final Arena arena;

  /// Drawn as large as a phone and then shrunk, as lines have a least width.
  static const double _width = 800;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _width;
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(scale);
    paintArena(canvas, CourtView(size / scale), arena);
  }

  @override
  bool shouldRepaint(_ArenaPainter old) => old.arena != arena;
}
