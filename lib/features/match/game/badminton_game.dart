import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/commentary.dart';
import '../../../core/game_audio.dart';
import '../../bluetooth/peer_match.dart';
import '../domain/ai_controller.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import '../domain/match_event.dart';
import '../match_setup.dart';
import 'court_view.dart';
import 'effects.dart';
import 'match_components.dart';

/// The numbers shown over the court. Equal values don't trigger a rebuild.
typedef HudData = ({
  int left,
  int right,
  int lives,
  int endlessScore,
  int rally,
  int leftEnergy,
  int rightEnergy,
  Side server,
  MatchPhase phase,
  String? banner,
  String? caption,
});

class BadmintonGame extends FlameGame {
  BadmintonGame({
    required this.setup,
    required this.audio,
    required this.hapticsOn,
    required this.onFinished,
    required bool Function() commentaryOn,
    this.peer,
  }) : engine = MatchEngine(
         mode: setup.mode,
         pointsToWin: setup.points,
         leftStats: setup.leftStats,
         rightAi: setup.aiSkill == null
             ? null
             : AiController(side: Side.right, skill: setup.aiSkill!),
         moveAssist: setup.moveAssist,
         rightMoveAssist: setup.rivalMoveAssist,
         rightIsRemote: setup.isRemote,
       ),
       _commentator = Commentator(speak: audio.speak, isOn: commentaryOn) {
    hud = ValueNotifier(_readHud());
  }

  /// Steps on the gauges, so the HUD rebuilds only when a step changes.
  static const int energySteps = 20;

  final MatchSetup setup;
  final GameAudio audio;
  final bool hapticsOn;
  final VoidCallback onFinished;

  /// The other phone, in a two-phone match.
  final PeerMatch? peer;
  final MatchEngine engine;
  late final ValueNotifier<HudData> hud;
  final Commentator _commentator;

  CourtView _view = CourtView(const Size(800, 380));
  final math.Random _random = math.Random();
  late final EffectsComponent _effects = EffectsComponent(() => _view);
  late final NetComponent _net = NetComponent(() => _view);
  late final ShuttleComponent _shuttle = ShuttleComponent(() => _view, engine);
  late final Map<Side, PlayerComponent> _players = {
    Side.left: PlayerComponent(() => _view, engine, Side.left, setup.leftLook),
    Side.right: PlayerComponent(
      () => _view,
      engine,
      Side.right,
      setup.rightLook,
    ),
  };
  final _Stage _stage = _Stage();

  /// Keeps the court on screen but still, such as behind the tutorial.
  bool frozen = false;
  String? _banner;
  double _slowTimer = 0;
  double _slowRate = 1;
  double _shake = 0;

  @override
  Color backgroundColor() => const Color(0xFF0B1B2E);

  @override
  Future<void> onLoad() async {
    CourtView view() => _view;
    _stage.addAll([
      ArenaComponent(view, setup.arena),
      LandingMarker(view, engine, {
        Side.left,
        if (setup.isTwoPlayer) Side.right,
      }),
      _net,
      ..._players.values,
      _shuttle,
      _effects,
    ]);
    add(_stage);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x > 0 && size.y > 0) _view = CourtView(Size(size.x, size.y));
  }

  @override
  void update(double dt) {
    if (frozen) return super.update(0);
    _commentator.update(dt);
    var rate = 1.0;
    if (_slowTimer > 0) {
      _slowTimer -= dt;
      rate = _slowRate;
    }
    _advance(dt * rate).forEach(_react);
    super.update(dt * rate);

    _shake = math.max(0, _shake - dt * 3.2);
    final reach = _shake * _shake * 12;
    _stage.offset = Offset(
      (_random.nextDouble() * 2 - 1) * reach,
      (_random.nextDouble() * 2 - 1) * reach,
    );
    if (engine.phase == MatchPhase.serving) {
      _shuttle
        ..heat = 0
        ..isTrick = false;
    }
    hud.value = _readHud();
  }

  List<MatchEvent> _advance(double dt) {
    final peer = this.peer;
    if (peer != null) {
      return peer.isHost
          ? peer.updateHost(engine, dt)
          : peer.updateGuest(engine, dt);
    }
    engine.update(dt);
    return engine.takeEvents();
  }

  HudData _readHud() => (
    left: engine.score.left,
    right: engine.score.right,
    lives: engine.lives,
    endlessScore: engine.endlessScore,
    rally: engine.rallyHits,
    leftEnergy: (engine.left.energy * energySteps).floor(),
    rightEnergy: (engine.right.energy * energySteps).floor(),
    server: engine.server,
    phase: engine.phase,
    banner: _banner,
    caption: _commentator.caption,
  );

  void _slow(double rate, double seconds) {
    // Both phones have to run at the same speed.
    if (peer != null) return;
    _slowRate = rate;
    _slowTimer = seconds;
  }

  void _react(MatchEvent event) {
    switch (event) {
      case SwingEvent():
        audio.play(Sfx.swing, volume: 0.6);
      case JumpEvent(:final side):
        final x = engine.athlete(side).x;
        _effects.burst(x, 0.05, const [Color(0xAAFFFFFF)], 6, 1.4);
      case HitEvent():
        _onHit(event);
      case NetEvent(:final y):
        audio.play(Sfx.net);
        _net.shake();
        _effects.burst(0, y, const [Color(0xFFFFFFFF)], 6, 1.2);
      case PointEvent():
        _onPoint(event);
      case MatchOverEvent():
        final won = setup.isTwoPlayer || engine.winner == Side.left;
        audio.play(won ? Sfx.win : Sfx.lose);
        if (won) _effects.confetti();
        _commentator.say(
          setup.isTwoPlayer
              ? Cue.gameOver
              : won
              ? Cue.won
              : Cue.lost,
        );
        onFinished();
    }
  }

  void _onHit(HitEvent hit) {
    _banner = null;
    if (hit.isSmash && hit.side == Side.left) {
      engine.topSmashSpeed = math.max(engine.topSmashSpeed, hit.speed);
    }
    final isHuman = hit.side == Side.left || setup.isTwoPlayer;
    _shuttle.heat = hit.isSuper
        ? 2
        : hit.isSmash
        ? 1
        : 0;

    final isTrick = hit.shot == ShotType.trick && !hit.isServe;
    _shuttle.isTrick = isTrick;
    if (isTrick) _players[hit.side]!.spin();
    _commentOnHit(hit, isTrick: isTrick);

    if (hit.isSuper) {
      audio.play(Sfx.superSmash);
      _effects
        ..burst(
          hit.x,
          hit.y,
          const [Color(0xFFFF4B3E), Color(0xFFFFCB45), Color(0xFFFFFFFF)],
          34,
          8,
        )
        ..ring(hit.x, hit.y, const Color(0xFFFFCB45), 1.6);
      _shake = 1;
      _slow(0.22, 0.32);
      _buzz(HapticFeedback.heavyImpact);
    } else if (hit.isSmash) {
      audio.play(Sfx.smash);
      _effects
        ..burst(
          hit.x,
          hit.y,
          const [Color(0xFFFFA63D), Color(0xFFFFFFFF)],
          16,
          5,
        )
        ..ring(hit.x, hit.y, const Color(0xFFFFA63D), 1);
      _shake = 0.6;
      _slow(0.1, 0.05);
      _buzz(HapticFeedback.mediumImpact);
    } else {
      audio.play(Sfx.hit, volume: 0.6 + 0.4 * hit.quality);
      _effects.ring(hit.x, hit.y, const Color(0xFFFFFFFF), 0.5);
      if (isHuman) _buzz(HapticFeedback.lightImpact);
    }

    if (hit.isSmash) {
      _effects.label(
        hit.x,
        hit.y + 0.5,
        '${hit.isSuper ? 'SUPER SMASH' : 'SMASH'} '
        '${displaySpeed(hit.speed)} km/h',
        hit.isSuper ? const Color(0xFFFFCB45) : const Color(0xFFFFA63D),
        size: hit.isSuper ? 28 : 20,
      );
    } else if (isTrick) {
      audio.play(Sfx.perfect);
      _effects.burst(
        hit.x,
        hit.y,
        const [Color(0xFFC77DFF), Color(0xFFFFFFFF)],
        18,
        4,
      );
      _effects.label(
        hit.x,
        hit.y + 0.4,
        'TRICK SHOT',
        const Color(0xFFE0B0FF),
        size: 22,
      );
    } else if (isHuman && hit.isPerfect) {
      audio.play(Sfx.perfect, volume: 0.6);
      _effects.label(hit.x, hit.y + 0.4, 'PERFECT', const Color(0xFFC8F03C));
    }
  }

  void _commentOnHit(HitEvent hit, {required bool isTrick}) {
    final score = engine.score;
    if (hit.isServe && score.left + score.right == 0) {
      _commentator.say(Cue.start);
    } else if (hit.isSuper) {
      _commentator.say(Cue.superSmash);
    } else if (engine.rallyHits > 0 && engine.rallyHits % 10 == 0) {
      _commentator.say(Cue.longRally);
    } else if (isTrick) {
      _commentator.say(Cue.trick);
    } else if (hit.isSmash) {
      _commentator.say(Cue.smash);
    }
  }

  void _commentOnPoint(PointEvent point) {
    final score = engine.score;
    if (setup.mode != MatchMode.endless) {
      if (Side.values.any(score.isMatchPoint)) {
        return _commentator.say(Cue.matchPoint);
      }
      if (score.left == score.right && score.left >= 3) {
        return _commentator.say(Cue.level);
      }
    }
    _commentator.say(switch (point.reason) {
      PointReason.out => Cue.out,
      PointReason.net => Cue.net,
      PointReason.winner =>
        point.winner == Side.left || setup.isTwoPlayer
            ? Cue.goodPoint
            : Cue.lostPoint,
    });
  }

  void _onPoint(PointEvent point) {
    final humanWon = point.winner == Side.left;
    audio.play(setup.isTwoPlayer || humanWon ? Sfx.point : Sfx.losePoint);
    if (point.rally >= 8 || humanWon) audio.play(Sfx.cheer, volume: 0.7);
    _effects.burst(point.x, 0.08, const [Color(0xFFFFFFFF)], 10, 2);
    final isLast = setup.mode == MatchMode.endless
        ? engine.lives <= 0
        : engine.score.isOver;
    if (isLast) _slow(0.35, 0.7);
    _banner = _describe(point, isLast: isLast);
    if (!isLast) _commentOnPoint(point);
    if (!humanWon && !setup.isTwoPlayer) _buzz(HapticFeedback.mediumImpact);
  }

  String _describe(PointEvent point, {required bool isLast}) {
    final reason = switch (point.reason) {
      PointReason.out => 'Out!',
      PointReason.net => 'Net!',
      PointReason.winner =>
        point.winner == Side.left ? 'Great shot!' : 'Point lost',
    };
    if (setup.mode == MatchMode.endless) {
      return point.winner == Side.left ? '+3 bonus' : reason;
    }
    final name = point.winner == Side.left ? setup.leftName : setup.rightName;
    if (isLast) return 'Game!';
    final who = point.reason == PointReason.winner && !setup.isTwoPlayer
        ? reason
        : point.reason == PointReason.winner
        ? 'Point to $name'
        : reason;
    for (final side in Side.values) {
      if (engine.score.isMatchPoint(side)) return '$who  Match point';
    }
    return who;
  }

  void _buzz(Future<void> Function() effect) {
    if (hapticsOn && !kIsWeb) effect();
  }

  @override
  void onRemove() {
    hud.dispose();
    super.onRemove();
  }
}

/// Holds the whole scene so that camera shake moves everything together.
class _Stage extends Component {
  Offset offset = Offset.zero;

  @override
  void renderTree(Canvas canvas) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    super.renderTree(canvas);
    canvas.restore();
  }
}
