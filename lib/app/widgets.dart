import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/game_audio.dart';
import 'app_scope.dart';
import 'palette.dart';
import 'scaling.dart';

/// The app's main button: a solid colour pill that clicks when pressed.
class PillButton extends StatelessWidget {
  const PillButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = Palette.lime,
    super.key,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    final isDark = color.computeLuminance() < 0.3;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: isDark ? Palette.text : Palette.ink,
        disabledBackgroundColor: Palette.panelLight,
        minimumSize: tapSize,
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        textStyle: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
      ),
      onPressed: onPressed == null
          ? null
          : () {
              AppScope.audioOf(context).play(Sfx.click);
              onPressed();
            },
      // Shrinks a long label rather than cutting it off.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8.r,
          children: [
            if (icon != null) Icon(icon, size: 22.r),
            Text(label),
          ],
        ),
      ),
    );
  }
}

class CoinCount extends StatelessWidget {
  const CoinCount(this.amount, {this.prefix = '', super.key});

  final int amount;
  final String prefix;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 5.r,
    children: [
      Icon(Icons.monetization_on_rounded, color: Palette.gold, size: 22.r),
      Text(
        '$prefix$amount',
        style: TextStyle(
          fontSize: 17.sp,
          fontWeight: FontWeight.w800,
          color: Palette.gold,
        ),
      ),
    ],
  );
}

class StarRow extends StatelessWidget {
  const StarRow(this.stars, {this.size, super.key});

  final int stars;
  final double? size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$stars of 3 stars',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size ?? 20.r,
            color: i < stars ? Palette.gold : Palette.muted,
          ),
      ],
    ),
  );
}

/// A back button, a title and the coin balance above a page's content.
class PageFrame extends StatelessWidget {
  const PageFrame({
    required this.title,
    required this.child,
    this.action,
    super.key,
  });

  final String title;

  /// A button beside the coins.
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      minimum: EdgeInsets.symmetric(horizontal: 16.w),
      child: Column(
        children: [
          SizedBox(
            height: 60.h,
            child: Row(
              children: [
                const BackButton(),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 24.sp,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                ?action,
                CoinCount(AppScope.progressOf(context).coins),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

/// A label followed by options of which exactly one is chosen.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 78.sp,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      Expanded(
        child: Wrap(
          spacing: 8.r,
          runSpacing: 4.h,
          children: [
            for (final MapEntry(:key, :value) in options.entries)
              ChoiceChip(
                label: Text(value),
                selected: key == selected,
                showCheckmark: false,
                selectedColor: Palette.lime,
                backgroundColor: Palette.panelLight,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: key == selected ? Palette.ink : Palette.text,
                ),
                onSelected: (_) => onSelected(key),
              ),
          ],
        ),
      ),
    ],
  );
}

/// A label followed by colours of which exactly one is chosen.
class ColorRow extends StatelessWidget {
  const ColorRow({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 70.w,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      Expanded(
        child: Wrap(
          children: [
            for (final (i, color) in colors.indexed)
              Semantics(
                button: true,
                selected: color == selected,
                label: '$label ${i + 1}',
                child: InkResponse(
                  radius: 24.r,
                  onTap: () => onSelected(color),
                  child: Container(
                    width: 34.w,
                    height: 34.h,
                    margin: EdgeInsets.all(7.r),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == selected
                            ? Palette.lime
                            : const Color(0x59FFFFFF),
                        width: color == selected ? 4.w : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// A large card for choosing between two paths.
class BigChoice extends StatelessWidget {
  const BigChoice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.panel,
    borderRadius: BorderRadius.circular(24.r),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () {
        AppScope.audioOf(context).play(Sfx.click);
        onTap();
      },
      child: Padding(
        padding: EdgeInsets.all(16.r),
        // Shrinks to fit on small phones instead of overflowing.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 240.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8.r,
              children: [
                Icon(icon, size: 64.r, color: Palette.lime),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26.sp,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15.sp, color: Palette.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void showTooExpensive(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    const SnackBar(
      content: Text('Not enough coins yet. Win matches to earn more.'),
    ),
  );
