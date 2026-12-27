import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/character.dart';
import '../arenas/arena_row.dart';
import '../characters/character_screen.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/application/match_setups.dart';
import '../match/domain/difficulty.dart';
import '../match/ui/match_screen.dart';

/// Chooses both players and the rules before a match.
class MatchOptionsScreen extends StatefulWidget {
  const MatchOptionsScreen({super.key});

  @override
  State<MatchOptionsScreen> createState() => _MatchOptionsScreenState();
}

class _MatchOptionsScreenState extends State<MatchOptionsScreen> {
  Character? _player;
  Character? _rival;
  Difficulty _difficulty = Difficulty.easy;
  int _points = 7;
  Arena _arena = Arena.village;

  Character _playerOr(Character saved) => _player ?? saved;

  Character _rivalFor(Character player) =>
      _rival ??
      opponents.map((o) => o.character).firstWhere((c) => c.id != player.id);

  Future<void> _choosePlayer() async {
    final progress = AppScope.progressOf(context);
    final chosen = await pickCharacter(
      context,
      title: 'Play as',
      selected: _playerOr(progress.character),
    );
    if (chosen == null || !mounted) return;
    setState(() => _player = chosen);
    progress.selectCharacter(chosen);
  }

  Future<void> _chooseRival(Character current) async {
    final chosen = await pickCharacter(
      context,
      title: 'Play against',
      selected: current,
    );
    if (chosen != null && mounted) setState(() => _rival = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final player = progress.current(_playerOr(progress.character));
    final rival = progress.current(_rivalFor(player));
    void play() {
      final setup = quickSetup(
        progress,
        player: player,
        rival: rival,
        difficulty: _difficulty,
        points: _points,
        arena: _arena,
      );
      Navigator.of(context).push(MatchScreen.route(setup));
    }

    return PageFrame(
      title: 'Quick match',
      child: Padding(
        padding: EdgeInsets.only(bottom: 16.h),
        child: Row(
          spacing: 16.r,
          children: [
            Expanded(
              flex: 2,
              child: _PlayerCard(
                label: 'You',
                character: player,
                look: progress.dressed(player),
                onTap: _choosePlayer,
              ),
            ),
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
                              label: 'Level',
                              options: {
                                for (final d in Difficulty.values) d: d.label,
                              },
                              selected: _difficulty,
                              onSelected: (d) =>
                                  setState(() => _difficulty = d),
                            ),
                            ChoiceRow(
                              label: 'Points',
                              options: const {7: '7', 11: '11', 21: '21'},
                              selected: _points,
                              onSelected: (p) => setState(() => _points = p),
                            ),
                            ArenaRow(
                              selected: _arena,
                              onSelected: (a) => setState(() => _arena = a),
                            ),
                            ColorRow(
                              label: 'Shuttle',
                              colors: shuttleColors,
                              selected: progress.shuttleColor,
                              onSelected: progress.setShuttleColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  PillButton(
                    label: 'Play',
                    icon: Icons.play_arrow_rounded,
                    onPressed: play,
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: _PlayerCard(
                label: 'Opponent',
                character: rival,
                look: player.id == rival.id ? rival.look.awayKit : rival.look,
                facingLeft: true,
                onTap: () => _chooseRival(rival),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.label,
    required this.character,
    required this.look,
    required this.onTap,
    this.facingLeft = false,
  });

  final String label;
  final Character character;
  final AthleteLook look;
  final VoidCallback onTap;
  final bool facingLeft;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.panel,
    borderRadius: BorderRadius.circular(20.r),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(12.r),
        child: Column(
          children: [
            Text(label, style: const TextStyle(color: Palette.muted)),
            Expanded(
              child: AthletePreview(look: look, facingLeft: facingLeft),
            ),
            SizedBox(height: 8.h),
            Text(
              character.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w900),
            ),
            const Text(
              'Change',
              style: TextStyle(
                color: Palette.lime,
                fontWeight: FontWeight.w800,
                height: 1.8,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
