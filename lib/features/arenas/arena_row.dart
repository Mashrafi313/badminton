import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import 'arena_unlock.dart';

/// Chooses an arena. A locked one can be bought on the spot.
class ArenaRow extends StatelessWidget {
  const ArenaRow({required this.selected, required this.onSelected, super.key});

  final Arena selected;
  final ValueChanged<Arena> onSelected;

  Future<void> _choose(BuildContext context, Arena arena) async {
    if (await claimArena(context, arena)) onSelected(arena);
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
