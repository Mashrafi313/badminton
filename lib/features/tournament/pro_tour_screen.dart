import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../arenas/arena_dialog.dart';
import '../arenas/arena_thumbnail.dart';
import 'pro_tour.dart';
import 'tournament.dart';

/// The season of professional events, next to the world ranking.
class ProTourScreen extends StatefulWidget {
  const ProTourScreen({required this.onEnter, super.key});

  final ValueChanged<Tournament> onEnter;

  @override
  State<ProTourScreen> createState() => _ProTourScreenState();
}

class _ProTourScreenState extends State<ProTourScreen> {
  int _matchPoints = 7;

  Future<void> _enter(ProEvent event, WorldRanking ranking) async {
    final arena = await askForArena(context, usual: event.arena);
    if (arena == null || !mounted) return;
    widget.onEnter(
      Tournament.forEvent(
        event,
        field: ranking.fieldFor(event),
        me: ranking.me,
        matchPoints: _matchPoints,
        random: Random(),
        arena: arena,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final ranking = WorldRanking.of(progress);
    return PageFrame(
      title: 'Pro tour',
      child: Padding(
        padding: EdgeInsets.only(bottom: 12.h),
        child: Row(
          spacing: 16.r,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: _Ranking(ranking)),
            Expanded(
              flex: 7,
              child: Column(
                spacing: 6.h,
                children: [
                  ChoiceRow(
                    label: 'Best of 3 to',
                    options: const {7: '7', 11: '11', 21: '21 (official)'},
                    selected: _matchPoints,
                    onSelected: (p) => setState(() => _matchPoints = p),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: proEvents.length,
                      separatorBuilder: (_, _) => SizedBox(height: 8.h),
                      itemBuilder: (_, i) => _EventTile(
                        proEvents[i],
                        earned: progress.rankingPoints(proEvents[i].id),
                        onEnter: ranking.canEnter(proEvents[i])
                            ? () => _enter(proEvents[i], ranking)
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.event, {required this.earned, required this.onEnter});

  final ProEvent event;

  /// The player's best ranking points here.
  final int earned;

  /// Null when ranked too low.
  final VoidCallback? onEnter;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(8.r),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(16.r),
    ),
    child: Row(
      spacing: 12.r,
      children: [
        ArenaThumbnail(event.arena, size: Size(92.r, 56.r)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900),
              ),
              Text(
                '${event.tier.label} · Usually ${event.arena.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.sp, color: Palette.muted),
              ),
              Text(
                '${event.prize} coins · '
                '${earned == 0 ? '' : '$earned of '}'
                '${event.tier.points} points',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w800,
                  color: earned == event.tier.points
                      ? Palette.lime
                      : Palette.gold,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 112.sp,
          child: PillButton(
            label: onEnter == null ? 'Top ${event.entryRank}' : 'Enter',
            icon: onEnter == null ? Icons.lock_rounded : null,
            onPressed: onEnter,
          ),
        ),
      ],
    ),
  );
}

class _Ranking extends StatelessWidget {
  const _Ranking(this.ranking);

  final WorldRanking ranking;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(12.r),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: Column(
      children: [
        Text(
          'World number ${ranking.myRank}',
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.w900,
            color: Palette.gold,
          ),
        ),
        Text(
          'Your best result at each event counts',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.sp, color: Palette.muted),
        ),
        SizedBox(height: 8.h),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: ranking.players.length,
            itemBuilder: (_, i) {
              final player = ranking.players[i];
              final isMe = player.character.id == ranking.me.id;
              final style = TextStyle(
                fontWeight: FontWeight.w800,
                color: isMe ? Palette.lime : Palette.text,
              );
              return Row(
                children: [
                  SizedBox(
                    width: 32.sp,
                    child: Text('${i + 1}', style: style),
                  ),
                  Expanded(
                    child: Text(
                      player.character.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  Text('${player.points}', style: style),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
