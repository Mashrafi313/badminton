import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/character.dart';
import '../home/athlete_preview.dart';
import '../match/ui/setups.dart';
import '../shop/arena_picker.dart';
import 'tournament.dart';

/// Picks the players, the level and what a win is worth.
class TournamentSetup extends StatefulWidget {
  const TournamentSetup({required this.onCreate, super.key});

  final ValueChanged<Tournament> onCreate;

  @override
  State<TournamentSetup> createState() => _TournamentSetupState();
}

class _TournamentSetupState extends State<TournamentSetup> {
  Difficulty _difficulty = Difficulty.easy;
  int _matchPoints = 7;
  int _pointsPerWin = 3;
  int _size = 32;
  Arena _arena = Arena.hall;

  /// Chosen character ids, with whether a person plays them.
  Map<String, bool>? _chosen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_chosen != null) return;
    final progress = AppScope.progressOf(context);
    final all = progress.allCharacters;
    final me = all.any((c) => c.id == progress.character.id)
        ? progress.character
        : all.first;
    _chosen = {
      me.id: true,
      for (final c in all.where((c) => c.id != me.id).take(_size - 1))
        c.id: false,
    };
  }

  /// A smaller tournament keeps the people and drops computer players first.
  void _resize(int size) => setState(() {
    _size = size;
    final chosen = _chosen!;
    for (final isPerson in const [false, true]) {
      for (final id in chosen.keys.toList().reversed) {
        if (chosen.length <= size) return;
        if (chosen[id] == isPerson) chosen.remove(id);
      }
    }
  });

  /// Each tap goes from out, to person, to computer, and out again.
  void _toggle(Character character) => setState(() {
    final chosen = _chosen!;
    switch (chosen[character.id]) {
      case null:
        if (chosen.length < _size) chosen[character.id] = true;
      case true:
        chosen[character.id] = false;
      case false:
        chosen.remove(character.id);
    }
  });

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final all = progress.allCharacters;
    final entrants = [
      for (final c in all)
        if (_chosen![c.id] case final bool isPerson)
          Entrant(c, isPerson: isPerson),
    ];
    final hasPerson = entrants.any((e) => e.isPerson);
    final others = _size - entrants.length;

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        spacing: 16.r,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        spacing: 6.r,
                        children: [
                          ChoiceRow(
                            label: 'Players',
                            options: {
                              for (final s in Tournament.sizes.reversed)
                                s: '$s',
                            },
                            selected: _size,
                            onSelected: _resize,
                          ),
                          ChoiceRow(
                            label: 'Level',
                            options: {
                              for (final d in Difficulty.values) d: d.label,
                            },
                            selected: _difficulty,
                            onSelected: (d) => setState(() => _difficulty = d),
                          ),
                          ChoiceRow(
                            label: 'Play to',
                            options: const {7: '7', 11: '11', 21: '21'},
                            selected: _matchPoints,
                            onSelected: (p) => setState(() => _matchPoints = p),
                          ),
                          ChoiceRow(
                            label: 'Points for a win',
                            options: const {2: '2', 3: '3', 5: '5', 10: '10'},
                            selected: _pointsPerWin,
                            onSelected: (p) =>
                                setState(() => _pointsPerWin = p),
                          ),
                          // One arena for every match.
                          ArenaRow(
                            selected: _arena,
                            onSelected: (a) => setState(() => _arena = a),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Text(
                  !hasPerson
                      ? 'Set at least one player to Person'
                      : others == 0
                      ? '${_size ~/ Tournament.groupSize} groups of 4, then '
                            'knockout'
                      : '${_size ~/ Tournament.groupSize} groups of 4, then '
                            'knockout. $others more computer players join in',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Palette.muted),
                ),
                SizedBox(height: 8.h),
                PillButton(
                  label: 'Start tournament',
                  icon: Icons.emoji_events_rounded,
                  onPressed: hasPerson
                      ? () => widget.onCreate(
                          Tournament.create(
                            entrants: entrants,
                            size: _size,
                            random: Random(),
                            difficulty: _difficulty,
                            matchPoints: _matchPoints,
                            pointsPerWin: _pointsPerWin,
                            arena: _arena,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: Column(
              children: [
                const Text(
                  'Tap a player to switch between Person, Computer and out',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Palette.muted),
                ),
                SizedBox(height: 8.h),
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 112.r,
                      mainAxisExtent: 134.r,
                      mainAxisSpacing: 8.r,
                      crossAxisSpacing: 8.r,
                    ),
                    itemCount: all.length,
                    itemBuilder: (_, i) => _EntrantCard(
                      character: all[i],
                      isPerson: _chosen![all[i].id],
                      onTap: () => _toggle(all[i]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EntrantCard extends StatelessWidget {
  const _EntrantCard({
    required this.character,
    required this.isPerson,
    required this.onTap,
  });

  final Character character;

  /// Null when not taking part.
  final bool? isPerson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (isPerson) {
      true => ('Person', Palette.lime),
      false => ('Computer', Palette.sky),
      null => ('Out', Palette.muted),
    };
    return Material(
      color: isPerson == null ? Palette.ink : Palette.panel,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: BorderSide(
          color: isPerson == null ? Palette.panel : color,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(6.r),
          child: Column(
            children: [
              Expanded(
                child: AthletePreview(look: character.look, animated: false),
              ),
              Text(
                character.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
