import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';

/// Offers to buy [arena] when it is locked. True once it can be played in.
Future<bool> claimArena(BuildContext context, Arena arena) async {
  final progress = AppScope.progressOf(context);
  if (progress.ownsArena(arena)) return true;
  final wants = await showDialog<bool>(
    context: context,
    builder: (_) => _UnlockArenaDialog(arena),
  );
  if (wants != true || !context.mounted) return false;
  if (progress.unlockArena(arena)) return true;
  showTooExpensive(context);
  return false;
}

class _UnlockArenaDialog extends StatelessWidget {
  const _UnlockArenaDialog(this.arena);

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
