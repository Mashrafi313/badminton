import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../core/catalog.dart';
import 'arena_thumbnail.dart';
import 'arena_unlock.dart';

/// Asks where a tournament is played. Null when the player goes back.
/// [usual] is where the event is normally held.
Future<Arena?> askForArena(BuildContext context, {Arena? usual}) =>
    showDialog<Arena>(
      context: context,
      builder: (_) => _ArenaDialog(usual: usual),
    );

class _ArenaDialog extends StatelessWidget {
  const _ArenaDialog({required this.usual});

  final Arena? usual;

  Future<void> _pick(BuildContext context, Arena arena) async {
    if (!await claimArena(context, arena) || !context.mounted) return;
    Navigator.of(context).pop(arena);
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Palette.panel,
    insetPadding: EdgeInsets.all(12.r),
    child: SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10.r,
        children: [
          Text(
            'Choose the arena',
            style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w900),
          ),
          const Text(
            'Every match of the tournament is played here',
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.muted),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10.r,
            runSpacing: 10.r,
            children: [
              for (final arena in Arena.values)
                _ArenaCard(
                  arena,
                  isUsual: arena == usual,
                  onTap: () => _pick(context, arena),
                ),
            ],
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back'),
          ),
        ],
      ),
    ),
  );
}

class _ArenaCard extends StatelessWidget {
  const _ArenaCard(this.arena, {required this.isUsual, required this.onTap});

  final Arena arena;
  final bool isUsual;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isOpen = AppScope.progressOf(context).ownsArena(arena);
    final (note, color) = !isOpen
        ? ('🔒 ${arena.price} coins', Palette.gold)
        : isUsual
        ? ('Usual arena', Palette.lime)
        : ('Unlocked', Palette.muted);
    return Material(
      color: Palette.panelLight,
      borderRadius: BorderRadius.circular(16.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(8.r),
          child: Column(
            children: [
              Opacity(
                opacity: isOpen ? 1 : 0.5,
                child: ArenaThumbnail(arena, size: Size(136.r, 72.r)),
              ),
              SizedBox(height: 4.r),
              Text(
                arena.label,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                note,
                style: TextStyle(fontSize: 12.sp, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
