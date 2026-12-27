import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/palette.dart';
import '../match/domain/difficulty.dart';

/// A cup whose metal shows how hard the tournament was.
class Trophy extends StatelessWidget {
  const Trophy(this.level, {required this.size, super.key});

  final Difficulty level;
  final double size;

  static Color colorOf(Difficulty level) => switch (level) {
    Difficulty.easy => const Color(0xFFD98E4F),
    Difficulty.medium => const Color(0xFFD5DEE8),
    Difficulty.hard => Palette.gold,
    Difficulty.pro => Palette.violet,
  };

  @override
  Widget build(BuildContext context) => Icon(
    Icons.emoji_events_rounded,
    size: size,
    color: colorOf(level),
    semanticLabel: '${level.label} trophy',
    shadows: [Shadow(color: colorOf(level), blurRadius: size / 5)],
  );
}

/// Every trophy won so far, counted by level.
class TrophyShelf extends StatelessWidget {
  const TrophyShelf(this.trophies, {super.key});

  final List<String> trophies;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14.r,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const Text(
        'Your trophies',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      for (final level in Difficulty.values)
        if (trophies.where((t) => t == level.name).length case final count
            when count > 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4.r,
            children: [
              Trophy(level, size: 26.r),
              Text(
                '${level.label} ×$count',
                style: const TextStyle(color: Palette.muted),
              ),
            ],
          ),
    ],
  );
}
