import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app/app_scope.dart';
import '../../app/palette.dart';
import '../../app/scaling.dart';
import '../../app/widgets.dart';
import '../../core/catalog.dart';
import '../../core/game_audio.dart';
import '../../core/internet_link.dart';
import '../../core/peer_link.dart';
import '../bluetooth/lobby_screen.dart';
import '../characters/character_editor_screen.dart';
import '../characters/character_screen.dart';
import '../characters/widgets/athlete_preview.dart';
import '../match/application/match_setups.dart';
import '../match/ui/match_screen.dart';
import '../shop/shop_screen.dart';
import '../tour/tour_screen.dart';
import '../tournament/tournament_screen.dart';
import 'arena_backdrop.dart';
import 'match_options_screen.dart';
import 'settings_dialog.dart';
import 'update_dialog.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.progressOf(context);
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));

    final stars = [
      for (var i = 0; i < opponents.length; i++) progress.starsFor(i),
    ].fold(0, (a, b) => a + b);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(child: ArenaBackdrop()),
          SafeArea(
            minimum: EdgeInsets.all(16.r),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'BADMINTON',
                          style: TextStyle(
                            fontSize: 52.sp,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            fontStyle: FontStyle.italic,
                            shadows: const [
                              Shadow(offset: Offset(0, 4), color: Palette.ink),
                            ],
                          ),
                        ),
                      ),
                      const VersionLabel(),
                      Expanded(child: AthletePreview(look: progress.look)),
                      SizedBox(height: 8.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 8.r,
                        children: [
                          Flexible(
                            child: PillButton(
                              label: progress.character.name == guest.name
                                  ? 'Choose character'
                                  : progress.character.name,
                              icon: Icons.switch_account_rounded,
                              color: Palette.ink,
                              onPressed: () async {
                                final chosen = await pickCharacter(
                                  context,
                                  title: 'Play as',
                                  selected: progress.character,
                                );
                                if (chosen != null) {
                                  progress.selectCharacter(chosen);
                                }
                              },
                            ),
                          ),
                          IconButton.filled(
                            tooltip: 'Edit character',
                            style: IconButton.styleFrom(
                              backgroundColor: Palette.ink,
                              foregroundColor: Palette.text,
                              minimumSize: tapSize,
                            ),
                            onPressed: () =>
                                editCharacter(context, progress.character),
                            icon: const Icon(Icons.edit_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10.r,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 10.r,
                        children: [
                          const UpdateButton(),
                          Container(
                            height: 48.h,
                            padding: EdgeInsets.symmetric(horizontal: 14.w),
                            decoration: BoxDecoration(
                              color: Palette.ink,
                              borderRadius: BorderRadius.circular(24.r),
                            ),
                            child: CoinCount(progress.coins),
                          ),
                          IconButton.filled(
                            tooltip: 'Settings',
                            style: IconButton.styleFrom(
                              backgroundColor: Palette.ink,
                              foregroundColor: Palette.text,
                              minimumSize: tapSize,
                            ),
                            onPressed: () => showSettingsDialog(context),
                            icon: const Icon(Icons.settings_rounded),
                          ),
                        ],
                      ),
                      Expanded(
                        flex: 5,
                        child: _TileRow([
                          _ModeTile(
                            title: 'World tour',
                            subtitle: '$stars of ${opponents.length * 3} stars',
                            icon: Icons.emoji_events_rounded,
                            color: Palette.lime,
                            large: true,
                            onTap: () => open(const TourScreen()),
                          ),
                          _ModeTile(
                            title: 'Tournament',
                            subtitle: progress.tournament != null
                                ? 'Continue playing'
                                : progress.trophies.isEmpty
                                ? 'Win the trophy'
                                : '${progress.trophies.length} won so far',
                            icon: Icons.leaderboard_rounded,
                            color: Palette.gold,
                            large: true,
                            onTap: () => open(const TournamentScreen()),
                          ),
                        ]),
                      ),
                      Expanded(
                        flex: 4,
                        child: _TileRow([
                          _ModeTile(
                            title: 'Quick match',
                            subtitle: 'Pick an opponent',
                            icon: Icons.sports_tennis_rounded,
                            color: Palette.sky,
                            onTap: () => open(const MatchOptionsScreen()),
                          ),
                          _ModeTile(
                            title: 'Endless rally',
                            subtitle: 'Best ${progress.bestEndless}',
                            icon: Icons.all_inclusive_rounded,
                            color: Palette.orange,
                            onTap: () => Navigator.of(
                              context,
                            ).push(MatchScreen.route(endlessSetup(progress))),
                          ),
                        ]),
                      ),
                      Expanded(
                        flex: 4,
                        child: _TileRow([
                          if (PeerRoute.available.isNotEmpty)
                            _ModeTile(
                              title: 'Two players',
                              subtitle: InternetLink.isAvailable
                                  ? 'Play anyone online'
                                  : 'Connect two phones',
                              icon: Icons.people_alt_rounded,
                              color: const Color(0xFFB79BFF),
                              onTap: () => open(const LobbyScreen()),
                            ),
                          _ModeTile(
                            title: 'Shop',
                            subtitle: progress.isRacketWorn
                                ? 'Repair your racket'
                                : 'Rackets, dress, shoes',
                            icon: Icons.storefront_rounded,
                            color: Palette.gold,
                            onTap: () => open(const ShopScreen()),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow(this.tiles);

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10.r,
    children: [for (final tile in tiles) Expanded(child: tile)],
  );
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.large = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final onColor = large ? Palette.ink : Palette.text;
    return Material(
      color: large ? color : Palette.panel,
      borderRadius: BorderRadius.circular(18.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AppScope.audioOf(context).play(Sfx.click);
          onTap();
        },
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          child: Row(
            spacing: 12.r,
            children: [
              Icon(
                icon,
                size: large ? 38.r : 30.r,
                color: large ? onColor : color,
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: large ? 26.sp : 17.sp,
                          fontWeight: FontWeight.w900,
                          color: onColor,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: large ? 15.sp : 13.sp,
                          color: large ? Palette.ink : Palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
