import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../home/athlete_preview.dart';

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    void report(bool bought) {
      if (bought) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Not enough coins yet. Win matches to earn more.'),
          ),
        );
    }

    return PageFrame(
      title: 'Shop',
      child: Row(
        children: [
          Expanded(flex: 2, child: AthletePreview(look: progress.look)),
          SizedBox(width: 12.w),
          Expanded(
            flex: 5,
            child: ListView(
              padding: EdgeInsets.only(bottom: 16.h),
              children: [
                const _Heading('Rackets'),
                for (final racket in rackets)
                  _ItemTile(
                    name: racket.name,
                    leading: Icon(
                      Icons.sports_tennis_rounded,
                      color: racket.color,
                      size: 32.r,
                    ),
                    detail: _RacketStats(racket),
                    price: racket.price,
                    owned: progress.ownsRacket(racket),
                    equipped: progress.racket == racket,
                    affordable: progress.coins >= racket.price,
                    onTap: () => report(progress.chooseRacket(racket)),
                  ),
                const _Heading('Outfits'),
                for (final outfit in outfits)
                  _ItemTile(
                    name: outfit.name,
                    leading: CircleAvatar(
                      radius: 16.r,
                      backgroundColor:
                          outfit.shorts ?? progress.character.look.shorts,
                      child: CircleAvatar(
                        radius: 11.r,
                        backgroundColor:
                            outfit.shirt ?? progress.character.look.shirt,
                      ),
                    ),
                    price: outfit.price,
                    owned: progress.ownsOutfit(outfit),
                    equipped: progress.outfit == outfit,
                    affordable: progress.coins >= outfit.price,
                    onTap: () => report(progress.chooseOutfit(outfit)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 8.h),
    child: Text(
      text,
      style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
    ),
  );
}

class _RacketStats extends StatelessWidget {
  const _RacketStats(this.racket);

  final Racket racket;

  @override
  Widget build(BuildContext context) {
    final stats = racket.stats;
    return Row(
      spacing: 14.r,
      children: [
        _StatBar('Speed', (stats.speed - 0.8) / 0.32),
        _StatBar('Power', (stats.power - 0.8) / 0.4),
        _StatBar('Control', (stats.control - 0.6) / 0.95),
      ],
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar(this.label, this.value);

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(fontSize: 12.sp, color: Palette.muted),
          ),
        ),
        LinearProgressIndicator(
          value: value.clamp(0.05, 1),
          minHeight: 5.h,
          borderRadius: BorderRadius.circular(3.r),
          color: Palette.lime,
          backgroundColor: Palette.ink,
        ),
      ],
    ),
  );
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.name,
    required this.leading,
    required this.price,
    required this.owned,
    required this.equipped,
    required this.affordable,
    required this.onTap,
    this.detail,
  });

  final String name;
  final Widget leading;
  final Widget? detail;
  final int price;
  final bool owned;
  final bool equipped;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: 8.h),
    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
    decoration: BoxDecoration(
      color: equipped ? Palette.panelLight : Palette.panel,
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(
        color: equipped ? Palette.lime : Colors.transparent,
        width: 2,
      ),
    ),
    child: Row(
      spacing: 14.r,
      children: [
        leading,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4.r,
            children: [
              Text(
                name,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
              ),
              ?detail,
            ],
          ),
        ),
        SizedBox(
          width: 116.sp,
          child: equipped
              ? const Text(
                  'Equipped',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Palette.lime,
                  ),
                )
              : PillButton(
                  label: owned ? 'Equip' : '$price',
                  icon: owned ? null : Icons.monetization_on_rounded,
                  color: owned
                      ? Palette.lime
                      : affordable
                      ? Palette.gold
                      : Palette.panelLight,
                  onPressed: onTap,
                ),
        ),
      ],
    ),
  );
}
