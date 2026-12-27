import 'dart:math' as math;

import '../../../core/athlete_stats.dart';
import 'ai_controller.dart';
import 'athlete.dart';
import 'court.dart';
import 'match_event.dart';
import 'net.dart';
import 'score.dart';
import 'shot_planner.dart';
import 'shuttle.dart';

enum MatchMode { versus, endless }

enum MatchPhase { serving, rally, pointOver, finished }

/// The whole match as plain Dart: no Flutter, no clock, no drawing.
class MatchEngine {
  MatchEngine({
    this.mode = MatchMode.versus,
    int pointsToWin = 11,
    AthleteStats leftStats = const AthleteStats(),
    AthleteStats rightStats = const AthleteStats(),
    this.leftAi,
    this.rightAi,
    this.moveAssist = false,
    bool? rightMoveAssist,
    this.rightIsRemote = false,
    math.Random? random,
  }) : score = Score(target: pointsToWin),
       rightMoveAssist = rightMoveAssist ?? moveAssist,
       _random = random ?? math.Random() {
    _planner = ShotPlanner(_random);
    left = Athlete(Side.left, leftAi?.stats ?? leftStats);
    right = Athlete(Side.right, rightAi?.stats ?? rightStats);
    _prepareServe(Side.left);
  }

  static const double _maxStep = 1 / 120;
  static const double _pointPause = 1.5;
  static const int startingLives = 3;

  final MatchMode mode;
  final Score score;
  final AiController? leftAi;
  final AiController? rightAi;

  /// Runs an idle human player towards the shuttle.
  final bool moveAssist;
  final bool rightMoveAssist;

  /// The right side is a person on another phone.
  final bool rightIsRemote;

  final math.Random _random;
  late final ShotPlanner _planner;
  late final Athlete left;
  late final Athlete right;
  final PlayerCommand leftCommand = PlayerCommand();
  final PlayerCommand rightCommand = PlayerCommand();
  final Shuttle shuttle = Shuttle();
  final List<MatchEvent> _events = [];

  MatchPhase phase = MatchPhase.serving;
  Side server = Side.left;
  Side? lastHitter;
  Side? lastPointWinner;
  int rallyHits = 0;
  int longestRally = 0;
  int lives = startingLives;
  int endlessScore = 0;
  double topSmashSpeed = 0;
  bool superInFlight = false;

  /// Where the shuttle will come down, or null when it isn't flying.
  double? landingX;

  double _pause = 0;

  /// Caught by the net or flew below it, so nobody can play it any more.
  bool _isDead = false;
  int _tricksInRally = 0;

  Athlete athlete(Side side) => side == Side.left ? left : right;
  PlayerCommand command(Side side) =>
      side == Side.left ? leftCommand : rightCommand;
  AiController? _ai(Side side) => side == Side.left ? leftAi : rightAi;

  Side get winner => mode == MatchMode.endless ? Side.right : score.leader;

  List<MatchEvent> takeEvents() {
    if (_events.isEmpty) return const [];
    final taken = List.of(_events);
    _events.clear();
    return taken;
  }

  void update(double dt) {
    var remaining = math.min(dt, 0.1);
    while (remaining > 1e-6) {
      final step = math.min(remaining, _maxStep);
      _step(step);
      remaining -= step;
    }
  }

  /// Keeps things moving between updates from the phone that runs the match.
  void follow(double dt) {
    final isFlying = phase == MatchPhase.rally;
    final canMove =
        isFlying || (phase == MatchPhase.serving && server != Side.left);
    left.step(dt, canMove ? _moveFor(Side.left, leftCommand.move) : 0);
    right.step(dt, right.vx / right.topSpeed);
    if (phase == MatchPhase.serving) {
      _holdShuttle();
    } else if (isFlying) {
      shuttle.step(dt);
      shuttle.y = math.max(Shuttle.groundY, shuttle.y);
    } else {
      shuttle.settle(dt);
    }
  }

  void _step(double dt) {
    switch (phase) {
      case MatchPhase.serving:
        _stepServing(dt);
      case MatchPhase.rally:
        _stepRally(dt);
      case MatchPhase.pointOver:
        _stepPointOver(dt);
      case MatchPhase.finished:
        _settle(dt);
    }
    leftCommand.clearPresses();
    rightCommand.clearPresses();
    for (final side in Side.values) {
      _tire(athlete(side), dt);
    }
  }

  /// Hard running wears players out, and they catch their breath in between.
  void _tire(Athlete me, double dt) {
    final effort = (me.vx.abs() / Athlete.runSpeed).clamp(0.0, 1.0);
    final cost = phase == MatchPhase.rally ? 0.055 * effort - 0.008 : -0.09;
    me.tire(cost * dt);
  }

  void _stepServing(double dt) {
    final serverCommand = command(server);
    _ai(server)?.serve(serverCommand, dt);
    final receiver = server.opponent;
    final receiverAi = _ai(receiver);
    if (receiverAi != null) command(receiver).move = 0;

    athlete(server).step(dt, 0);
    athlete(receiver).step(dt, command(receiver).move);
    _holdShuttle();

    final shot = serverCommand.shot;
    if (shot != null) _strikeServe(shot, serverCommand.move);
  }

  void _holdShuttle() {
    shuttle
      ..x = athlete(server).x + server.facing * 0.62
      ..y = 1.05
      ..vx = 0
      ..vy = 0;
  }

  void _strikeServe(ShotType shot, double move) {
    final launch = _planner.serve(
      shot,
      server,
      shuttle.x,
      shuttle.y,
      move * server.facing,
    );
    phase = MatchPhase.rally;
    _launch(launch, server);
    athlete(server).finishSwing(overhead: false);
    _events.add(
      HitEvent(
        side: server,
        shot: shot,
        x: shuttle.x,
        y: shuttle.y,
        quality: 0.6,
        speed: shuttle.speed,
        isServe: true,
        isSmash: false,
        isSuper: false,
      ),
    );
  }

  void _launch(Shuttle launch, Side hitter, {double deception = 0}) {
    shuttle
      ..vx = launch.vx
      ..vy = launch.vy;
    lastHitter = hitter;
    _isDead = false;
    rallyHits++;
    longestRally = math.max(longestRally, rallyHits);
    landingX = Flight.of(shuttle).landingX;
    _ai(hitter.opponent)?.onOpponentHit(shuttle, deception: deception);
  }

  void _stepRally(double dt) {
    for (final side in Side.values) {
      _think(side, dt);
      _act(side, dt);
    }

    final previousX = shuttle.x;
    final previousY = shuttle.y;
    shuttle.step(dt);
    _collideWithNet(previousX, previousY, dt);

    for (final side in Side.values) {
      final player = athlete(side);
      if (lastHitter != side && !_isDead && player.shouldConnect(shuttle, dt)) {
        _strike(player);
      }
    }
    if (shuttle.isOnFloor) {
      _land(Flight.whereItLanded(previousX, previousY, shuttle));
    }
  }

  void _think(Side side, double dt) {
    final me = athlete(side);
    final incoming = lastHitter != side;
    final ai = _ai(side);
    if (ai != null) {
      ai.play(
        command: command(side),
        me: me,
        opponent: athlete(side.opponent),
        shuttle: shuttle,
        incoming: incoming,
        dt: dt,
      );
    }
  }

  void _act(Side side, double dt) {
    final me = athlete(side);
    final input = command(side);
    if (input.jump && !me.airborne) {
      me
        ..jump()
        ..tire(0.02);
      _events.add(JumpEvent(side));
    }
    final shot = input.shot;
    if (shot != null && me.swing != null) {
      // Sliding to another part of the wheel changes the shot in mid swing.
      me.swing = shot;
    } else if (shot != null && me.canSwing) {
      final leap = shot == ShotType.smash && _shouldLeap(me);
      if (leap) {
        me
          ..jump()
          ..tire(0.02);
        _events.add(JumpEvent(side));
      }
      me.startSwing(shot, window: leap ? 0.42 : Athlete.swingWindow);
      _events.add(SwingEvent(side));
    }
    me.step(dt, _moveFor(side, input.move));
  }

  double _moveFor(Side side, double move) {
    final target = landingX;
    final assisted = side == Side.left ? moveAssist : rightMoveAssist;
    if (!assisted || _ai(side) != null || move != 0 || target == null) {
      return move;
    }
    if (lastHitter == side || target * side.sign < 0) return 0;
    final gap = target - side.facing * 0.45 - athlete(side).x;
    return gap.abs() < 0.1
        ? 0
        : athlete(side).moveTowards(gap).clamp(-0.75, 0.75);
  }

  /// A smash press leaps by itself when the shuttle is too high to stand for.
  bool _shouldLeap(Athlete me) {
    if (me.airborne || lastHitter == me.side) return false;
    final soon = shuttle.copy();
    for (var i = 0; i < 15; i++) {
      soon.step(1 / 60);
    }
    return (soon.x - me.x).abs() < 1.5 && soon.y > 2.45 && soon.y < 3.4;
  }

  void _strike(Athlete player) {
    final shot = player.swing!;
    final quality = player.contactQuality(shuttle);
    final overhead = shuttle.y - player.height > 1.55;
    final incoming = shuttle.speed;
    final stroke = Stroke.of(
      shot,
      depth: shuttle.x.abs(),
      height: shuttle.y,
      incoming: incoming,
    );
    final isSmash = stroke == Stroke.smash;
    final isSuper = isSmash && player.energy >= 1;

    // The same trick fools an opponent less each time.
    final isTrick = shot == ShotType.trick;
    final deception = isTrick ? quality / (1 + _tricksInRally) : 0.0;
    if (isTrick) _tricksInRally++;
    final rival = athlete(player.side.opponent);
    final rivalIsDeep = rival.x * rival.side.sign > 2.8;

    // A super smash knocks the return off balance.
    final steadiness = superInFlight ? 0.55 : 1.0;
    final launch = _planner.plan(
      shot: shot,
      side: player.side,
      x: shuttle.x,
      y: shuttle.y,
      quality: quality * steadiness,
      aim: isTrick
          ? (rivalIsDeep ? -1 : 1)
          : command(player.side).move * player.side.facing,
      power: player.strength,
      control: player.stats.control,
      incoming: incoming,
      superSmash: isSuper,
    );
    player.finishSwing(overhead: overhead);
    if (isSmash) player.tire(0.03);
    player.energy = isSuper
        ? 0
        : math.min(1, player.energy + (quality >= 0.85 ? 0.2 : 0.09));
    superInFlight = isSuper;
    _launch(launch, player.side, deception: deception);
    if (isSmash &&
        _ai(player.side) == null &&
        !(rightIsRemote && player.side == Side.right)) {
      topSmashSpeed = math.max(topSmashSpeed, shuttle.speed);
    }
    if (mode == MatchMode.endless && player.side == Side.left) {
      endlessScore++;
      rightAi?.skill = math.min(1, 0.25 + endlessScore * 0.012);
      right.stats = rightAi?.stats ?? right.stats;
    }
    _events.add(
      HitEvent(
        side: player.side,
        shot: shot,
        x: shuttle.x,
        y: shuttle.y,
        quality: quality,
        speed: shuttle.speed,
        isServe: false,
        isSmash: isSmash,
        isSuper: isSuper,
        stroke: stroke,
      ),
    );
  }

  void _collideWithNet(double previousX, double previousY, double dt) {
    final contact = Net.collide(shuttle, previousX, previousY, dt);
    if (contact == NetContact.none) return;
    // A shuttle that clips the tape stays playable on the other side.
    if (contact != NetContact.tape) _isDead = true;
    landingX = Flight.of(shuttle).landingX;
    if (contact != NetContact.under) _events.add(NetEvent(shuttle.y));
  }

  /// The first touch of the floor at [x] decides the point.
  void _land(double x) {
    shuttle
      ..x = x
      ..y = Shuttle.groundY;
    final hitter = lastHitter!;
    final onOpponentSide = x * hitter.opponent.sign > 0;
    final isIn = x.abs() <= Court.halfLength;
    final winner = onOpponentSide && isIn && !_isDead
        ? hitter
        : hitter.opponent;
    final reason = winner == hitter
        ? PointReason.winner
        : _isDead || !onOpponentSide
        ? PointReason.net
        : PointReason.out;
    _events.add(
      PointEvent(winner: winner, reason: reason, x: x, rally: rallyHits),
    );
    _awardPoint(winner);
  }

  void _awardPoint(Side winner) {
    lastPointWinner = winner;
    landingX = null;
    superInFlight = false;
    _pause = _pointPause;
    phase = MatchPhase.pointOver;
    if (mode == MatchMode.endless) {
      if (winner == Side.right) {
        lives--;
      } else {
        endlessScore += 3;
      }
    } else {
      score.award(winner);
    }
  }

  bool get _isFinished => mode == MatchMode.endless ? lives <= 0 : score.isOver;

  void _stepPointOver(double dt) {
    _settle(dt);
    _pause -= dt;
    if (_pause > 0) return;
    if (_isFinished) {
      phase = MatchPhase.finished;
      _events.add(const MatchOverEvent());
    } else {
      // In endless mode the opponent always feeds the shuttle.
      _prepareServe(mode == MatchMode.endless ? Side.right : lastPointWinner!);
    }
  }

  void _settle(double dt) {
    shuttle.settle(dt);
    for (final side in Side.values) {
      final player = athlete(side);
      // Walk to the next serving position once the celebration is over.
      final next = side.sign * Court.serveX;
      final gap = next - player.x;
      final walking = phase == MatchPhase.pointOver && _pause < 0.8;
      player.step(dt, walking ? player.moveTowards(gap).clamp(-0.8, 0.8) : 0);
    }
  }

  void _prepareServe(Side side) {
    server = side;
    phase = MatchPhase.serving;
    lastHitter = null;
    lastPointWinner = null;
    rallyHits = 0;
    _tricksInRally = 0;
    landingX = null;
    _isDead = false;
    for (final s in Side.values) {
      final player = athlete(s);
      player.resetForServe(player.x);
    }
    _ai(side)?.onServeReady();
    _holdShuttle();
  }
}
