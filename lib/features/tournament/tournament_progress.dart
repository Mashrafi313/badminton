import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/palette.dart';
import '../../app/widgets.dart';
import 'tournament.dart';

/// The group tables and the knockout rounds, opening on the one in play.
class TournamentProgress extends StatefulWidget {
  const TournamentProgress(this.tournament, {super.key});

  final Tournament tournament;

  @override
  State<TournamentProgress> createState() => _TournamentProgressState();
}

class _TournamentProgressState extends State<TournamentProgress> {
  late bool _showsKnockout = _isKnockout(widget.tournament);

  static bool _isKnockout(Tournament t) =>
      t.next == null || t.stageOf(t.next!) != Stage.group;

  @override
  void didUpdateWidget(TournamentProgress old) {
    super.didUpdateWidget(old);
    if (_isKnockout(widget.tournament) != _isKnockout(old.tournament)) {
      _showsKnockout = _isKnockout(widget.tournament);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(10.r),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: Column(
      children: [
        if (widget.tournament.hasGroups) ...[
          ChoiceRow(
            label: 'Show',
            options: const {false: 'Groups', true: 'Knockout'},
            selected: _showsKnockout,
            onSelected: (value) => setState(() => _showsKnockout = value),
          ),
          SizedBox(height: 6.h),
        ],
        Expanded(
          child: _showsKnockout
              ? _Bracket(widget.tournament)
              : _Groups(widget.tournament),
        ),
      ],
    ),
  );
}

class _Groups extends StatelessWidget {
  const _Groups(this.tournament);

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    // Groups with people come first, since those are the ones to follow.
    bool hasPerson(int group) => tournament
        .standings(group)
        .any((s) => tournament.entrants[s.entrant].isPerson);
    final all = [for (var g = 0; g < tournament.groupCount; g++) g];
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final group in [
          ...all.where(hasPerson),
          ...all.where((g) => !hasPerson(g)),
        ])
          _GroupTable(tournament, group),
      ],
    );
  }
}

class _GroupTable extends StatelessWidget {
  const _GroupTable(this.tournament, this.group);

  final Tournament tournament;
  final int group;

  @override
  Widget build(BuildContext context) {
    Widget number(String text, {Color color = Palette.text}) => SizedBox(
      width: 46.sp,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        style: TextStyle(fontWeight: FontWeight.w800, color: color),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: Column(
        spacing: 5.h,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  Tournament.groupName(group),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Palette.gold,
                  ),
                ),
              ),
              for (final title in const ['P', 'W', '+/−', 'Pts'])
                number(title, color: Palette.muted),
            ],
          ),
          for (final (place, row) in tournament.standings(group).indexed)
            Row(
              children: [
                SizedBox(
                  width: 24.sp,
                  child: Text(
                    '${place + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      // The two places that go through.
                      color: place < 2 ? Palette.lime : Palette.muted,
                    ),
                  ),
                ),
                Expanded(child: _Name(tournament.entrants[row.entrant])),
                number('${row.played}'),
                number('${row.wins}'),
                number(
                  row.difference > 0
                      ? '+${row.difference}'
                      : '${row.difference}',
                ),
                number('${row.points}', color: Palette.lime),
              ],
            ),
        ],
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name(this.entrant, {this.isOut = false});

  final Entrant? entrant;
  final bool isOut;

  @override
  Widget build(BuildContext context) => Text(
    entrant?.character.name ?? '?',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontWeight: FontWeight.w800,
      color: isOut || entrant == null
          ? Palette.muted
          : entrant!.isPerson
          ? Palette.lime
          : Palette.text,
    ),
  );
}

/// One column for each round. Winners move to the right.
class _Bracket extends StatelessWidget {
  const _Bracket(this.tournament);

  final Tournament tournament;

  @override
  Widget build(BuildContext context) {
    final stages = tournament.knockoutStages;
    final height = Tournament.matchesIn(stages.first) * 64.h;
    return LayoutBuilder(
      builder: (_, box) => SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 10.w,
            children: [
              for (final stage in stages)
                SizedBox(
                  width: 132.w,
                  child: Column(
                    children: [
                      Text(
                        stage.label,
                        maxLines: 1,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Palette.gold,
                        ),
                      ),
                      SizedBox(
                        height: height.clamp(box.maxHeight - 28.h, 9999),
                        child: _round(stage),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _round(Stage stage) {
    final fixtures = tournament.fixturesIn(stage);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        for (var i = 0; i < Tournament.matchesIn(stage); i++)
          _BracketMatch(tournament, fixtures.elementAtOrNull(i)),
      ],
    );
  }
}

class _BracketMatch extends StatelessWidget {
  const _BracketMatch(this.tournament, this.fixture);

  final Tournament tournament;

  /// Null while the players are not known yet.
  final Fixture? fixture;

  @override
  Widget build(BuildContext context) {
    final fixture = this.fixture;
    Widget line(int? entrant, int? score) => Row(
      children: [
        Expanded(
          child: _Name(
            entrant == null ? null : tournament.entrants[entrant],
            isOut: score != null && fixture!.winner != entrant,
          ),
        ),
        if (score != null)
          Text('$score', style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Palette.ink,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        children: [
          line(fixture?.home, fixture?.homeScore),
          line(fixture?.away, fixture?.awayScore),
        ],
      ),
    );
  }
}
