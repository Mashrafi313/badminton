import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import 'tournament_record.dart';
import 'trophy.dart';

/// How many tournaments were won, by whom, and every result.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const HistoryScreen());

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final history = TournamentHistory(
      progress.tournamentHistory,
      progress.trophies,
    );
    return PageFrame(
      title: 'Tournament history',
      child: history.played == 0
          ? const Center(
              child: Text(
                'Finish a tournament and it will be remembered here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.muted),
              ),
            )
          : Padding(
              padding: EdgeInsets.only(bottom: 12.h),
              child: Row(
                spacing: 16.r,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 4,
                    child: _Totals(history, trophies: progress.trophies),
                  ),
                  Expanded(flex: 6, child: _Results(history)),
                ],
              ),
            ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.history, {required this.trophies});

  final TournamentHistory history;
  final List<String> trophies;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(12.r),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        Text(
          '${history.wins}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 48.sp,
            height: 1.1,
            fontWeight: FontWeight.w900,
            color: Palette.gold,
          ),
        ),
        Text(
          '${history.wins == 1 ? 'tournament' : 'tournaments'} won of '
          '${history.played} played',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (trophies.isNotEmpty) ...[
          SizedBox(height: 10.h),
          Center(child: TrophyShelf(trophies)),
        ],
        if (history.people.isNotEmpty) ...[
          SizedBox(height: 12.h),
          const _PersonRow('Player', 'Played', 'Finals', 'Won', isTitle: true),
          for (final p in history.people)
            _PersonRow(p.name, '${p.played}', '${p.finals}', '${p.wins}'),
        ],
        if (history.olderWins > 0)
          Padding(
            padding: EdgeInsets.only(top: 10.h),
            child: Text(
              '${history.olderWins} won before results were kept',
              style: TextStyle(fontSize: 12.sp, color: Palette.muted),
            ),
          ),
      ],
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(
    this.name,
    this.played,
    this.finals,
    this.won, {
    this.isTitle = false,
  });

  final String name;
  final String played;
  final String finals;
  final String won;
  final bool isTitle;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: isTitle ? 12.sp : null,
      fontWeight: FontWeight.w800,
      color: isTitle ? Palette.muted : Palette.text,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          for (final value in [played, finals, won])
            SizedBox(
              width: 48.sp,
              child: Text(
                value,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: value == won && !isTitle
                    ? style.copyWith(color: Palette.gold)
                    : style,
              ),
            ),
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.history);

  final TournamentHistory history;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _day(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: EdgeInsets.zero,
    itemCount: history.records.length,
    separatorBuilder: (_, _) => SizedBox(height: 8.h),
    itemBuilder: (_, i) {
      final record = history.records[i];
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: Palette.panel,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          spacing: 12.r,
          children: [
            record.isWon
                ? Trophy(record.level, size: 34.r)
                : Icon(
                    Icons.sports_tennis_rounded,
                    size: 34.r,
                    color: Palette.muted,
                  ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${_day(record.date)} · ${record.level.label} · '
                    '${record.size} players',
                    style: TextStyle(fontSize: 12.sp, color: Palette.muted),
                  ),
                  for (final p in record.people)
                    Text(
                      '${p.name}: ${p.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.won ? Palette.gold : Palette.text,
                      ),
                    ),
                  if (!record.isWon)
                    Text(
                      'Won by ${record.champion}',
                      style: TextStyle(fontSize: 12.sp, color: Palette.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
