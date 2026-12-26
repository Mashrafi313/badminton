import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../domain/athlete.dart';
import '../domain/court.dart';
import 'move_pad.dart';
import 'shot_wheel.dart';

/// Thumb controls for one player. They write straight into [command], so a
/// touch reaches the game on the next frame without rebuilding widgets.
class MatchControls extends StatelessWidget {
  const MatchControls({
    required this.command,
    this.compact = false,
    this.mirrored = false,
    super.key,
  });

  /// Follows the height of the screen, within what fits side by side and what
  /// thumbs can reach across.
  static double _scaled(double size) =>
      [size.h, size.w * 1.25, size * 1.4].reduce(math.min);

  static Size padSize({bool compact = false}) => compact
      ? Size(_scaled(136), _scaled(84))
      : Size(_scaled(172), _scaled(100));

  static double wheelDiameter({bool compact = false}) =>
      _scaled(compact ? 116 : 152);

  final PlayerCommand command;

  /// Smaller controls, for two players on one screen.
  final bool compact;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final pad = MovePad(
      size: padSize(compact: compact),
      onMove: (move) => command.move = move,
      onJump: () => command.jump = true,
    );
    final wheel = ShotWheel(
      diameter: wheelDiameter(compact: compact),
      onShot: (ShotType shot) => command.shot = shot,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: mirrored ? [wheel, pad] : [pad, wheel],
    );
  }
}
