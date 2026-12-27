import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../arenas/arena_thumbnail.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/game/athlete_painter.dart';
import 'racket_care.dart';

enum ShopSection {
  rackets('Rackets', 'Speed, power and control', Icons.sports_tennis_rounded),
  dress('Dress', 'Shirts and shorts', Icons.checkroom_rounded),
  shoes('Shoes', 'Run faster', Icons.directions_run_rounded),
  arenas('Arenas', 'Play in nature', Icons.landscape_rounded);

  const ShopSection(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;
}

/// Where the player picks what to shop for.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isWorn = AppScope.progressOf(context).isRacketWorn;
    return PageFrame(
      title: 'Shop',
      child: Padding(
        padding: EdgeInsets.only(bottom: 16.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16.r,
          children: [
            for (final section in ShopSection.values)
              Expanded(
                child: BigChoice(
                  icon: section.icon,
                  title: section.label,
                  subtitle: section == ShopSection.rackets && isWorn
                      ? 'Your racket needs a repair'
                      : section.hint,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ShopSectionScreen(section),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Everything for sale in one section, next to the player wearing it.
class ShopSectionScreen extends StatelessWidget {
  const ShopSectionScreen(this.section, {super.key});

  final ShopSection section;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return PageFrame(
      title: section.label,
      child: Row(
        children: [
          Expanded(flex: 2, child: AthletePreview(look: progress.look)),
          SizedBox(width: 12.w),
          Expanded(
            flex: 5,
            child: ListView(
              padding: EdgeInsets.only(bottom: 16.h),
              children: switch (section) {
                ShopSection.rackets => [
                  for (final racket in rackets) _RacketTile(racket),
                ],
                ShopSection.dress => [
                  for (final outfit in outfits) _OutfitTile(outfit),
                ],
                ShopSection.shoes => [
                  for (final shoes in allShoes) _ShoesTile(shoes),
                ],
                ShopSection.arenas => [
                  for (final arena in Arena.values)
                    if (arena.price > 0) _ArenaTile(arena),
                ],
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RacketTile extends StatelessWidget {
  const _RacketTile(this.racket);

  final Racket racket;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final owned = progress.ownsRacket(racket);
    return _ItemTile(
      name: racket.name,
      leading: Icon(
        Icons.sports_tennis_rounded,
        color: racket.color,
        size: 32.r,
      ),
      detail: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6.r,
        children: [
          _RacketStats(racket),
          _Condition(
            matchesLeft: owned ? progress.matchesLeft(racket) : racket.matches,
            matches: racket.matches,
          ),
        ],
      ),
      extra: owned && progress.repairCost(racket) > 0
          ? RepairButton(racket: racket)
          : null,
      price: racket.price,
      owned: owned,
      equipped: progress.racket == racket,
      onChoose: () => progress.chooseRacket(racket),
    );
  }
}

class _OutfitTile extends StatelessWidget {
  const _OutfitTile(this.outfit);

  final Outfit outfit;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final own = progress.character.look;
    return _ItemTile(
      name: outfit.name,
      leading: CircleAvatar(
        radius: 16.r,
        backgroundColor: outfit.shorts ?? own.shorts,
        child: CircleAvatar(
          radius: 11.r,
          backgroundColor: outfit.shirt ?? own.shirt,
        ),
      ),
      price: outfit.price,
      owned: progress.ownsOutfit(outfit),
      equipped: progress.outfit == outfit,
      onChoose: () => progress.chooseOutfit(outfit),
    );
  }
}

class _ShoesTile extends StatelessWidget {
  const _ShoesTile(this.shoes);

  final Shoes shoes;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    return _ItemTile(
      name: shoes.name,
      leading: CustomPaint(
        size: Size(44.r, 32.r),
        painter: _ShoePainter(shoes.color, progress.look.shirt),
      ),
      detail: Row(
        children: [_StatBar('Speed', (shoes.stats.speed - 1) / 0.06)],
      ),
      price: shoes.price,
      owned: progress.ownsShoes(shoes),
      equipped: progress.shoes == shoes,
      onChoose: () => progress.chooseShoes(shoes),
    );
  }
}

class _ArenaTile extends StatelessWidget {
  const _ArenaTile(this.arena);

  final Arena arena;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    final owned = progress.ownsArena(arena);
    return _ItemTile(
      name: arena.label,
      leading: ArenaThumbnail(arena, size: Size(120.r, 68.r)),
      detail: Text(
        owned ? 'Choose it before a match' : 'Yours forever',
        style: TextStyle(fontSize: 12.sp, color: Palette.muted),
      ),
      price: arena.price,
      owned: owned,
      equipped: owned,
      equippedLabel: 'Unlocked',
      onChoose: () => progress.unlockArena(arena),
    );
  }
}

class _ShoePainter extends CustomPainter {
  const _ShoePainter(this.color, this.stripe);

  final Color color;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    // The shoe is 27 cm long, from 8 cm behind the ankle.
    final scale = size.width / 0.28;
    canvas
      ..translate(0.085 * scale, size.height * 0.5)
      ..scale(scale, -scale);
    AthletePainter.paintShoe(canvas, color, stripe);
  }

  @override
  bool shouldRepaint(_ShoePainter old) =>
      old.color != color || old.stripe != stripe;
}

/// How much longer a racket lasts.
class _Condition extends StatelessWidget {
  const _Condition({required this.matchesLeft, required this.matches});

  final int matchesLeft;
  final int matches;

  @override
  Widget build(BuildContext context) => Text(
    matchesLeft == 0 ? 'Worn out' : 'Good for $matchesLeft of $matches matches',
    style: TextStyle(
      fontSize: 12.sp,
      fontWeight: FontWeight.w700,
      color: matchesLeft <= 1 ? Palette.orange : Palette.muted,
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
    required this.onChoose,
    this.detail,
    this.extra,
    this.equippedLabel = 'Equipped',
  });

  final String equippedLabel;

  final String name;
  final Widget leading;
  final Widget? detail;
  final int price;
  final bool owned;
  final bool equipped;

  /// Buys or equips it. False when too expensive.
  final bool Function() onChoose;

  /// Another button beside the main one.
  final Widget? extra;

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
        ?extra,
        SizedBox(
          width: 116.sp,
          child: equipped
              ? Text(
                  equippedLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Palette.lime,
                  ),
                )
              : PillButton(
                  label: owned ? 'Equip' : '$price',
                  icon: owned ? null : Icons.monetization_on_rounded,
                  color: owned
                      ? Palette.lime
                      : AppScope.progressOf(context).coins >= price
                      ? Palette.gold
                      : Palette.panelLight,
                  onPressed: () {
                    if (!onChoose()) showTooExpensive(context);
                  },
                ),
        ),
      ],
    ),
  );
}
