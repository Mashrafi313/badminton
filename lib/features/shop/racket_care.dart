import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';

void showTooExpensive(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    const SnackBar(
      content: Text('Not enough coins yet. Win matches to earn more.'),
    ),
  );

/// Pays for a racket to be as good as new.
class RepairButton extends StatelessWidget {
  const RepairButton({required this.racket, this.onRepaired, super.key});

  final Racket racket;
  final VoidCallback? onRepaired;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final cost = progress.repairCost(racket);
    return PillButton(
      label: 'Repair $cost',
      icon: Icons.build_rounded,
      color: progress.coins >= cost ? Palette.gold : Palette.panelLight,
      onPressed: () => progress.repairRacket(racket)
          ? onRepaired?.call()
          : showTooExpensive(context),
    );
  }
}

/// Tells the player that the racket is worn out, with a way to repair it.
class RacketNotice extends StatelessWidget {
  const RacketNotice({this.warnsEarly = false, super.key});

  /// Also says how many matches a good racket has left.
  final bool warnsEarly;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final left = progress.matchesLeft(progress.racket);
    if (left > 0 && !warnsEarly) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12.r,
        runSpacing: 6.h,
        children: [
          Text(
            switch (left) {
              0 => 'Your racket is worn out',
              1 => 'Your racket lasts 1 more match',
              _ => 'Your racket lasts $left more matches',
            },
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: left == 0 ? Palette.orange : Palette.muted,
            ),
          ),
          if (left == 0) RepairButton(racket: progress.racket),
        ],
      ),
    );
  }
}
