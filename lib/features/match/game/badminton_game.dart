import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/athlete_stats.dart';
import '../../../core/commentary.dart';
import '../../../core/game_audio.dart';
import '../../../core/graphics_quality.dart';
import '../../bluetooth/peer_match.dart';
import '../domain/ai_controller.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import '../domain/match_event.dart';
import '../domain/match_setup.dart';
import '../scene/match_scene.dart';
import 'court_view.dart';
import 'effects.dart';
import 'match_camera.dart';
import 'match_components.dart';
import 'replay.dart';

/// The numbers shown over the court. Equal values don't trigger a rebuild.
typedef HudData = ({
  int left,
  int right,
  int lives,
  int endlessScore,
  int rally,
  int leftEnergy,
  int rightEnergy,
  int leftStamina,
  int rightStamina,
  bool isReplay,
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
    this.shuttleColor = const Color(0xFFFFFFFF),
    AthleteStats leftStats = const AthleteStats(),
    AthleteStats rightStats = const AthleteStats(),
    this.peer,
    this.is3D = true,
    this.graphics = GraphicsQuality.auto,
    this.gamesWon = const (0, 0),
  }) : engine = MatchEngine(
         mode: setup.mode,
         pointsToWin: setup.points,
         leftStats: leftStats,
         rightStats: rightStats,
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

  /// Games won so far by the left and right player.
  final (int, int) gamesWon;

  /// Whether to show the match in 3D when the phone can.
  final bool is3D;
  final GraphicsQuality graphics;
  late final ValueNotifier<HudData> hud;
  final Commentator _commentator;

  CourtView _view = CourtView(const Size(800, 380));
  final math.Random _random = math.Random();
  late final EffectsComponent _effects = EffectsComponent(
    () => _scene?.camera.view ?? _view,
  );
  final Color shuttleColor;
  late final NetComponent _net = NetComponent(() => _view);
  late final ShuttleComponent _shuttle = ShuttleComponent(
    () => _view,
    engine,
    color: shuttleColor,
  );
  late final ArenaComponent _arena = ArenaComponent(
    () => _view,
    setup.arena,
    pixelRatio: Graphics3D.profileFor(graphics).pixelRatio,
  );
  final MatchCamera _camera = MatchCamera();
  final Replay _replay = Replay();
  late final Map<Side, PlayerComponent> _players = {
    for (final side in Side.values)
      side: PlayerComponent(
        () => _view,
        engine,
        side,
        side == Side.left ? setup.leftLook : setup.rightLook,
        onSound: (sound, volume) => audio.play(sound, volume: volume),
      ),
  };
  late final _FlatPicture _flat = _FlatPicture(
    (canvas) => _camera.apply(canvas, _view),
  );
  late final _Picture3D _solid = _Picture3D(_render3D);

  /// Null until the 3D picture is ready, or for good if the phone can't.
  MatchScene? _scene;
  bool _isGone = false;

  /// Keeps the court on screen but still, such as behind the tutorial.
  bool frozen = false;
  String? _banner;
  double _sinceCrowd = 0;
  double _excitement = 0;
  double _slowTimer = 0;
  double _slowRate = 1;
  double _shake = 0;

  /// How fast the shuttle was going before anything happened to it.
  double _speedBefore = 0;

  /// Seconds until the replay of the last point, or null without one.
  double? _replayIn;
  int _pointsSinceReplay = 0;
  HitEvent? _lastHit;

  @override
  Color backgroundColor() => const Color(0xFF0B1B2E);

  @override
  Future<void> onLoad() async {
    CourtView view() => _view;
    _flat.addAll([
      _arena,
      LandingMarker(view, engine, {
        Side.left,
        if (setup.isTwoPlayer) Side.right,
      }),
      _net,
      ..._players.values,
      _shuttle,
    ]);
    addAll([_flat, _solid, _effects, VignetteComponent(view)]);
    if (is3D) unawaited(_load3D());
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x > 0 && size.y > 0) _view = CourtView(Size(size.x, size.y));
  }

  @override
  void update(double dt) {
    if (frozen) {
      super.update(0);
      return _show3D(0);
    }
    if (_replay.isPlaying) return _showReplay(dt);
    _commentator.update(dt);
    var rate = 1.0;
    if (_slowTimer > 0) {
      _slowTimer -= dt;
      rate = _slowRate;
    }
    _speedBefore = engine.shuttle.vx;
    _advance(dt * rate).forEach(_react);
    super.update(dt * rate);
    _camera.follow(engine, _view, dt);
    _scene?.camera.follow(engine, dt);
    _murmur(dt);
    _record(dt * rate);

    _shake = math.max(0, _shake - dt * 3.2);
    final reach = _shake * _shake * 12;
    final shake = Offset(
      (_random.nextDouble() * 2 - 1) * reach,
      (_random.nextDouble() * 2 - 1) * reach,
    );
    _flat.offset = shake;
    _scene?.camera.shake = shake / _view.scale;
    if (engine.phase == MatchPhase.serving) {
      _shuttle
        ..heat = 0
        ..isTrick = false;
    }
    _show3D(dt * rate);
    hud.value = _readHud();
  }

  Future<void> _load3D() async {
    final scene = await MatchScene.load(
      arena: setup.arena,
      left: setup.leftLook,
      right: setup.rightLook,
      shuttleColor: shuttleColor,
      quality: graphics,
    );
    if (_isGone) return scene?.dispose();
    _scene = scene;
    if (scene == null) return;
    _flat.isHidden = true;
    _arena.forget();
    _show3D(0);
  }

  void _show3D(double dt) {
    final left = _players[Side.left]!;
    final right = _players[Side.right]!;
    _scene?.show(
      left: left.replay ?? left.frame,
      right: right.replay ?? right.frame,
      shuttle: _shuttle.replay ?? _shuttle.frame,
      landing: _landingSpot,
      excitement: engine.phase == MatchPhase.pointOver
          ? math.max(0.5, _excitement)
          : _excitement * 0.25,
      dt: dt,
    );
  }

  /// Shown only to people, and only on the side they have to cover.
  LandingSpot? get _landingSpot {
    final x = engine.landingX;
    final receiver = engine.lastHitter?.opponent;
    if (x == null || receiver == null || _replay.isPlaying) return null;
    if (engine.phase != MatchPhase.rally || x * receiver.sign < 0) return null;
    if (receiver == Side.right && !setup.isTwoPlayer) return null;
    return (x: x, isIn: x.abs() <= Court.halfLength);
  }

  void _render3D(Canvas canvas) {
    final scene = _scene;
    if (scene == null) return;
    scene.render(
      canvas,
      _view.size,
      PlatformDispatcher.instance.views.first.devicePixelRatio,
    );
    final view = scene.camera.view;
    _shuttle.paintTrail(canvas, view);
    for (final player in _players.values) {
      player.paintSwing(canvas, view);
    }
  }

  /// The crowd gets louder the longer a rally lasts.
  void _murmur(double dt) {
    final target = engine.phase == MatchPhase.rally
        ? math.min(1.0, engine.rallyHits / 16)
        : 0.0;
    _excitement += (target - _excitement) * (1 - math.exp(-dt * 0.8));
    _sinceCrowd += dt;
    if (_sinceCrowd < 0.25) return;
    _sinceCrowd = 0;
    // Only a few people watch.
    audio.setCrowd(((0.05 + 0.2 * _excitement) * 20).round() / 20);
  }

  void _record(double dt) {
    // Both phones have to stay in step, so there are no replays between them.
    if (peer != null) return;
    _replay.record(
      _players[Side.left]!.frame,
      _players[Side.right]!.frame,
      _shuttle.frame,
      dt,
    );
    final wait = _replayIn;
    if (wait == null) return;
    _replayIn = wait - dt;
    if (wait > dt) return;
    _replayIn = null;
    _pointsSinceReplay = 0;
    _replay.start();
  }

  void _showReplay(double dt) {
    final commands = [engine.leftCommand, engine.rightCommand];
    final isSkipped =
        _replay.canSkip && commands.any((c) => c.shot != null || c.jump);
    for (final command in commands) {
      command.clearPresses();
    }
    if (isSkipped) _replay.stop();
    final frame = isSkipped ? null : _replay.advance(dt);
    _players[Side.left]!.replay = frame?.left;
    _players[Side.right]!.replay = frame?.right;
    _shuttle.replay = frame?.shuttle;
    if (frame != null) {
      final at = frame.shuttle.position;
      _camera.followReplay(at.dx, at.dy, _view, dt);
      _scene?.camera.followReplay(at.dx, at.dy, dt);
    }
    super.update(dt);
    _show3D(dt);
    hud.value = _readHud();
  }

  /// Great shots and long rallies are worth seeing twice, but not every time.
  void _planReplay(PointEvent point, {required bool isLast}) {
    _replay.markPoint();
    _pointsSinceReplay++;
    final hit = _lastHit;
    if (hit == null || point.reason != PointReason.winner) return;
    final isGreat =
        hit.isSmash || hit.shot == ShotType.trick || point.rally >= 12;
    if (isLast || (isGreat && _pointsSinceReplay >= 3)) _replayIn = 0.8;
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
    leftStamina: (engine.left.stamina * energySteps).ceil(),
    rightStamina: (engine.right.stamina * energySteps).ceil(),
    isReplay: _replay.isPlaying,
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
        _scene?.hitNet(y, _speedBefore * 0.6);
        _effects.burst(0, y, const [Color(0xFFFFFFFF)], 6, 1.2);
      case PointEvent():
        _onPoint(event);
      case MatchOverEvent():
        final won = setup.isTwoPlayer || engine.winner == Side.left;
        audio.play(won ? Sfx.win : Sfx.lose);
        if (won) _effects.confetti();
        final (left, right) = gamesWon;
        final before = engine.winner == Side.left ? left : right;
        // "You won" has to wait for the last game.
        if (before + 1 == setup.gamesToWin) {
          _commentator.say(
            setup.isTwoPlayer
                ? Cue.gameOver
                : won
                ? Cue.won
                : Cue.lost,
          );
        }
        onFinished();
    }
  }

  void _onHit(HitEvent hit) {
    _banner = null;
    _lastHit = hit;
    _replay.markHit();
    _players[hit.side]!.strike(hit.x, hit.y);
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
    } else if (isHuman && !hit.isServe) {
      _nameStroke(hit);
    }
  }

  /// Names the finer shots, so players learn what their buttons can do.
  void _nameStroke(HitEvent hit) {
    final isFine = switch (hit.stroke) {
      Stroke.netShot || Stroke.block || Stroke.drive || Stroke.lift => true,
      _ => false,
    };
    if (hit.isPerfect) audio.play(Sfx.perfect, volume: 0.35);
    final words = [
      if (hit.isPerfect) 'PERFECT',
      if (isFine) hit.stroke!.label.toUpperCase(),
    ];
    if (words.isEmpty) return;
    _effects.label(
      hit.x,
      hit.y + 0.4,
      words.join(' '),
      hit.isPerfect ? const Color(0xFFC8F03C) : const Color(0xFFFFFFFF),
      size: hit.isPerfect ? 20 : 15,
    );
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
      if (Side.values.any(_isMatchPoint)) {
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

  /// One more point would win the match and not just this game.
  bool _isMatchPoint(Side side) {
    final (left, right) = gamesWon;
    final won = side == Side.left ? left : right;
    return won + 1 == setup.gamesToWin && engine.score.isMatchPoint(side);
  }

  void _onPoint(PointEvent point) {
    final humanWon = point.winner == Side.left;
    audio.play(setup.isTwoPlayer || humanWon ? Sfx.point : Sfx.losePoint);
    final isSpecial = (_lastHit?.isSmash ?? false) || point.rally >= 8;
    if (point.reason != PointReason.winner) {
      audio.play(Sfx.gasp, volume: 0.6);
    } else if (isSpecial) {
      audio.play(Sfx.cheer, volume: 0.8);
    } else {
      audio.play(Sfx.applause, volume: humanWon ? 0.7 : 0.45);
    }
    _effects.burst(point.x, 0.08, const [Color(0xFFFFFFFF)], 10, 2);
    final isLast = setup.mode == MatchMode.endless
        ? engine.lives <= 0
        : engine.score.isOver;
    if (isLast) _slow(0.35, 0.7);
    _banner = _describe(point, isLast: isLast);
    _planReplay(point, isLast: isLast);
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
      if (_isMatchPoint(side)) return '$who  Match point';
      if (engine.score.isMatchPoint(side)) return '$who  Game point';
    }
    return who;
  }

  void _buzz(Future<void> Function() effect) {
    if (hapticsOn && !kIsWeb) effect();
  }

  @override
  void onRemove() {
    _isGone = true;
    _scene?.dispose();
    _scene = null;
    audio.setCrowd(0);
    hud.dispose();
    super.onRemove();
  }
}

/// The 2D match, for phones that can't show it in 3D. Its camera moves
/// everything together.
class _FlatPicture extends Component {
  _FlatPicture(this._aim);

  final void Function(Canvas canvas) _aim;
  Offset offset = Offset.zero;
  bool isHidden = false;

  @override
  void renderTree(Canvas canvas) {
    if (isHidden) return;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    _aim(canvas);
    super.renderTree(canvas);
    canvas.restore();
  }
}

/// Draws the 3D match below the sparks and words.
class _Picture3D extends Component {
  _Picture3D(this._draw) : super(priority: 1);

  final void Function(Canvas canvas) _draw;

  @override
  void render(Canvas canvas) => _draw(canvas);
}
