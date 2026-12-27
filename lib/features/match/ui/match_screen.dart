import 'dart:math' as math;

import 'package:flame/game.dart' hide Route;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../app/app_scope.dart';
import '../../../app/scaling.dart';
import '../../../core/athlete_stats.dart';
import '../../../core/catalog.dart';
import '../../../core/game_audio.dart';
import '../../../core/progress.dart';
import '../../bluetooth/peer_match.dart';
import '../../bluetooth/talk_button.dart';
import '../application/match_setups.dart';
import '../domain/court.dart';
import '../domain/match_engine.dart';
import '../domain/match_setup.dart';
import '../game/badminton_game.dart';
import 'match_controls.dart';
import 'match_hud.dart';
import 'match_keyboard.dart';
import 'match_overlays.dart';

enum _Overlay { none, tutorial, worn, paused, interval, result, lost }

class MatchScreen extends StatefulWidget {
  const MatchScreen({required this.setup, this.peer, this.onResult, super.key});

  /// Told the final score, or the games won when there can be several, for matches that count towards something bigger.
  final void Function(int left, int right)? onResult;

  final MatchSetup setup;
  final PeerMatch? peer;

  static Route<void> route(
    MatchSetup setup, {
    PeerMatch? peer,
    void Function(int left, int right)? onResult,
  }) => MaterialPageRoute(
    builder: (_) => MatchScreen(setup: setup, peer: peer, onResult: onResult),
  );

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  BadmintonGame? _game;
  late MatchKeyboard _keyboard;
  late Progress _progress;
  late final AppLifecycleListener _lifecycle;
  _Overlay _overlay = _Overlay.none;
  MatchResult? _result;
  bool _isRecord = false;

  /// The score of every finished game in this match.
  final List<(int, int)> _games = [];
  int _longestRally = 0;
  double _topSmash = 0;

  (int, int) get _gamesWon {
    final left = _games.where((g) => g.$1 > g.$2).length;
    return (left, _games.length - left);
  }

  PeerRules? _rules;

  MatchSetup get _setup => widget.setup;
  PeerMatch? get _peer => widget.peer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _pause);
    _rules = _peer?.rules;
    _peer?.addListener(_onPeer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _progress = AppScope.progressOf(context);
    _peer?.setWorn(_progress.isRacketWorn);
    if (_game != null) return;
    _startGame();
    if (!_progress.tutorialSeen && _peer == null) {
      _overlay = _Overlay.tutorial;
      _game!.frozen = true;
    } else if (_usesShopItems && _progress.isRacketWorn) {
      _overlay = _Overlay.worn;
      _game!.frozen = true;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _peer?.removeListener(_onPeer);
    super.dispose();
  }

  /// People play each other as equals.
  bool get _usesShopItems => !_setup.isTwoPlayer && !_setup.isRemote;

  void _startGame() {
    final audio = AppScope.audioOf(context);
    final game = BadmintonGame(
      setup: _setup,
      audio: audio,
      hapticsOn: _progress.haptics,
      onFinished: _finish,
      commentaryOn: () => _progress.commentary,
      peer: _peer,
      is3D: _progress.is3D,
      graphics: _progress.graphics,
      gamesWon: _gamesWon,
      shuttleColor: _progress.shuttleColor,
      leftStats: _usesShopItems
          ? _progress.stats
          : _setup.isRemote
          ? _progress.fairStats
          : const AthleteStats(),
      rightStats: Progress.statsWith(isWorn: _peer?.isRivalWorn ?? false),
    );
    _game = game;
    _keyboard = MatchKeyboard(
      left: game.engine.leftCommand,
      right: game.engine.rightCommand,
      twoPlayer: _setup.isTwoPlayer,
    );
    audio.play(Sfx.whistle);
  }

  void _pause() {
    if (_overlay != _Overlay.none) return;
    _showPaused();
    _peer?.setPaused(true);
  }

  void _showPaused() {
    _game!.paused = true;
    AppScope.audioOf(context).setCrowd(0);
    setState(() => _overlay = _Overlay.paused);
  }

  /// Follows the other phone: pausing, rematches and leaving.
  void _onPeer() {
    final peer = _peer!;
    if (!mounted) return;
    if (peer.stage != PeerStage.connected) {
      if (_overlay == _Overlay.lost) return;
      _game!.paused = true;
      AppScope.audioOf(context).setCrowd(0);
      setState(() => _overlay = _Overlay.lost);
    } else if (!identical(peer.rules, _rules)) {
      _rules = peer.rules;
      _restart();
    } else if (peer.isPaused && _overlay == _Overlay.none) {
      _showPaused();
    } else if (!peer.isPaused && _overlay == _Overlay.paused) {
      _resume();
    }
  }

  void _resume() {
    _game!
      ..frozen = false
      ..paused = false;
    setState(() => _overlay = _Overlay.none);
  }

  /// Plays the current game again, or a new match once this one is over.
  void _restart() => setState(() {
    if (_overlay == _Overlay.result || _peer != null) _games.clear();
    if (_games.isEmpty) {
      _longestRally = 0;
      _topSmash = 0;
    }
    _overlay = _Overlay.none;
    _startGame();
  });

  void _finish() {
    final engine = _game!.engine;
    _games.add((engine.score.left, engine.score.right));
    _longestRally = math.max(_longestRally, engine.longestRally);
    _topSmash = math.max(_topSmash, engine.topSmashSpeed);
    final (left, right) = _gamesWon;
    if (math.max(left, right) < _setup.gamesToWin) {
      return _showLater(engine, () => _overlay = _Overlay.interval);
    }
    // Whoever wins the last game wins the match.
    final result = MatchResult.of(_setup, engine);
    _isRecord = engine.endlessScore > _progress.bestEndless;
    if (_setup.isTwoPlayer) {
      _progress.addCoins(result.coins);
    } else {
      _progress.recordMatch(
        coinsEarned: result.coins,
        rally: _longestRally,
        smash: displaySpeed(_topSmash),
        won: result.won,
        tourIndex: _setup.tourIndex,
        stars: result.stars,
        endlessScore: engine.endlessScore,
      );
    }
    _setup.bestOf > 1
        ? widget.onResult?.call(left, right)
        : widget.onResult?.call(engine.score.left, engine.score.right);
    _showLater(engine, () {
      _result = result;
      _overlay = _Overlay.result;
    });
  }

  /// Leaves a moment for the confetti before covering the court.
  void _showLater(MatchEngine engine, VoidCallback change) =>
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _game?.engine == engine) setState(change);
      });

  VoidCallback? get _nextOpponent {
    final index = _setup.tourIndex;
    if (index == null || !_result!.won || index + 1 >= opponents.length) {
      return null;
    }
    return () => Navigator.of(context)
        .pushReplacement(MatchScreen.route(tourSetup(_progress, index + 1)));
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final isEscape = event.logicalKey == LogicalKeyboardKey.escape;
    if (isEscape && event is KeyDownEvent) {
      if (_overlay != _Overlay.paused) {
        _pause();
      } else if (_peer case final peer?) {
        peer.setPaused(false);
      } else {
        _resume();
      }
      return KeyEventResult.handled;
    }
    // Overlays keep the keyboard for their own buttons.
    if (_overlay != _Overlay.none && event is! KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    return _keyboard.handle(event)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final game = _game!;
    return PopScope(
      canPop:
          _overlay == _Overlay.paused ||
          _overlay == _Overlay.result ||
          _overlay == _Overlay.lost,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        body: Focus(
          autofocus: true,
          onKeyEvent: _onKey,
          child: Stack(
            fit: StackFit.expand,
            children: [
              GameWidget(key: ObjectKey(game), game: game, autofocus: false),
              SafeArea(
                minimum: EdgeInsets.all(12.r),
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: ValueListenableBuilder(
                        valueListenable: game.hud,
                        builder: (_, data, _) => MatchHud(
                          setup: _setup,
                          data: data,
                          gamesWon: game.gamesWon,
                          onPause: _pause,
                        ),
                      ),
                    ),
                    if (!_setup.isTwoPlayer)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: ValueListenableBuilder(
                          valueListenable: game.hud,
                          builder: (_, data, _) => MatchTicker(data: data),
                        ),
                      ),
                    if (_overlay == _Overlay.none)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: _controls(game.engine),
                      ),
                  ],
                ),
              ),
              switch (_overlay) {
                _Overlay.none => const SizedBox.shrink(),
                _Overlay.tutorial => TutorialOverlay(
                  onDone: () {
                    _progress.markTutorialSeen();
                    _resume();
                  },
                ),
                _Overlay.worn => WornRacketOverlay(
                  onRepaired: _restart,
                  onPlay: _resume,
                ),
                _Overlay.paused => PauseOverlay(
                  onResume: () =>
                      _peer == null ? _resume() : _peer!.setPaused(false),
                  onRestart: _peer == null ? _restart : null,
                  onQuit: () => Navigator.of(context).pop(),
                  peer: _peer,
                ),
                _Overlay.lost => LostOverlay(
                  onLeave: () => Navigator.of(context).pop(),
                ),
                _Overlay.interval => IntervalOverlay(
                  setup: _setup,
                  games: _games,
                  onNext: _restart,
                ),
                _Overlay.result => ResultOverlay(
                  games: _games,
                  setup: _setup,
                  engine: game.engine,
                  result: _result!,
                  isRecord: _isRecord,
                  onAgain:
                      widget.onResult != null || !(_rules?.canReplay ?? true)
                      ? null
                      : _peer?.playAgain ?? _restart,
                  onLeave: () => Navigator.of(context).pop(),
                  onNext: _nextOpponent,
                ),
              },
              // Above the overlays, so talking works between matches too.
              if (_peer case final peer?)
                SafeArea(
                  minimum: EdgeInsets.all(12.r),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      // Below the pause button.
                      padding: EdgeInsets.only(top: tapSize.height + 8.h),
                      child: TalkButton(peer: peer),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(MatchEngine engine) {
    if (!_setup.isTwoPlayer) {
      return MatchControls(command: engine.command(Side.left));
    }
    return Row(
      spacing: 24.r,
      children: [
        for (final side in Side.values)
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: side == Side.left
                  ? Alignment.bottomLeft
                  : Alignment.bottomRight,
              child: SizedBox(
                width: 330.w,
                child: MatchControls(
                  command: engine.command(side),
                  compact: true,
                  mirrored: side == Side.right,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
