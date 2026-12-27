import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/character.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/application/match_setups.dart';
import '../match/ui/match_screen.dart';

class TourScreen extends StatefulWidget {
  const TourScreen({super.key});

  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  /// Grows with the text inside.
  static double get _cardWidth => 190.sp;
  ScrollController? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Open at the first opponent still to be beaten.
    final progress = AppScope.progressOf(context);
    final next = List.generate(
      opponents.length,
      (i) => i,
    ).where((i) => progress.starsFor(i) == 0).firstOrNull;
    _scroll ??= ScrollController(
      initialScrollOffset: (((next ?? 0) - 1) * (_cardWidth + 12)).clamp(
        0,
        double.infinity,
      ),
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return PageFrame(
      title: 'World tour',
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(bottom: 16.h),
        itemCount: opponents.length,
        separatorBuilder: (_, _) => SizedBox(width: 12.w),
        itemBuilder: (_, i) => SizedBox(
          width: _cardWidth,
          child: _OpponentCard(
            number: i + 1,
            opponent: opponents[i],
            character: progress.current(opponents[i].character),
            stars: progress.starsFor(i),
            onPlay: progress.isUnlocked(i)
                ? () =>
                      Navigator.of(context)
                          .push(MatchScreen.route(tourSetup(progress, i)))
                : null,
          ),
        ),
      ),
    );
  }
}

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    required this.number,
    required this.opponent,
    required this.character,
    required this.stars,
    required this.onPlay,
  });

  final int number;
  final Opponent opponent;
  final Character character;
  final int stars;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(12.r),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: Column(
      children: [
        Expanded(
          child: AthletePreview(
            look: character.look,
            facingLeft: true,
            animated: onPlay != null,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          '$number. ${character.name}',
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w900),
        ),
        Text(
          opponent.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13.sp, color: Palette.muted),
        ),
        StarRow(stars),
        SizedBox(height: 6.h),
        PillButton(
          label: onPlay == null ? 'Locked' : 'Play to ${opponent.points}',
          icon: onPlay == null ? Icons.lock_rounded : null,
          onPressed: onPlay,
        ),
      ],
    ),
  );
}
