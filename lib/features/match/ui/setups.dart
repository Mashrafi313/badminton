import 'dart:ui';

import '../../../core/catalog.dart';
import '../../../core/character.dart';
import '../../../core/progress.dart';
import '../../bluetooth/peer_match.dart';
import '../domain/match_engine.dart';
import '../match_setup.dart';

enum Difficulty {
  easy('Easy', 0.05),
  medium('Medium', 0.4),
  hard('Hard', 0.68),
  pro('Pro', 0.92);

  const Difficulty(this.label, this.skill);
  final String label;
  final double skill;
}

AthleteLook _rivalLook(Character me, Character rival) =>
    me.id == rival.id ? rival.look.awayKit : rival.look;

MatchSetup tourSetup(Progress progress, int index) {
  final opponent = opponents[index];
  final rival = progress.current(opponent.character);
  return MatchSetup(
    title: 'World tour',
    leftName: progress.character.name,
    leftLook: progress.look,
    leftStats: progress.stats,
    rightName: rival.name,
    rightLook: _rivalLook(progress.character, rival),
    arena: opponent.arena,
    points: opponent.points,
    aiSkill: opponent.skill,
    tourIndex: index,
    moveAssist: progress.moveAssist,
  );
}

MatchSetup quickSetup(
  Progress progress, {
  required Character player,
  required Character rival,
  required Difficulty difficulty,
  required int points,
  required Arena arena,
}) => MatchSetup(
  title: 'Quick match',
  leftName: player.name,
  leftLook: progress.dressed(player),
  leftStats: progress.stats,
  rightName: rival.name,
  rightLook: _rivalLook(player, rival),
  arena: arena,
  points: points,
  aiSkill: difficulty.skill,
  moveAssist: progress.moveAssist,
);

MatchSetup endlessSetup(Progress progress) => MatchSetup(
  title: 'Endless rally',
  mode: MatchMode.endless,
  leftName: progress.character.name,
  leftLook: progress.look,
  leftStats: progress.stats,
  rightName: 'Coach',
  rightLook: const AthleteLook(
    hairStyle: HairStyle.bald,
    shirt: Color(0xFFF4F4F4),
    shorts: Color(0xFFD7263D),
  ),
  arena: Arena.beach,
  aiSkill: 0.25,
  moveAssist: progress.moveAssist,
);

/// The two phones each show their own player on the left.
MatchSetup peerSetup(Progress progress, PeerMatch peer) {
  final rival = peer.rival!;
  final isSame = rival.id == peer.me.id;
  return MatchSetup(
    title: 'Two phones',
    leftName: peer.me.name,
    leftLook: peer.me.look,
    rightName: rival.name == guest.name ? 'Friend' : rival.name,
    rightLook: isSame ? rival.look.awayKit : rival.look,
    arena: peer.rules!.arena,
    points: peer.rules!.points,
    isRemote: true,
    moveAssist: progress.moveAssist,
    rivalMoveAssist: peer.rivalAssist,
  );
}
