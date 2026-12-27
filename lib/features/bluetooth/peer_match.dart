import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/catalog.dart';
import '../../core/character.dart';
import '../../core/peer_link.dart';
import '../match/domain/athlete.dart';
import '../match/domain/court.dart';
import '../match/domain/match_engine.dart';
import '../match/domain/match_event.dart';
import '../match/domain/match_sync.dart';

enum PeerStage { idle, hosting, scanning, connecting, connected, failed, lost }

class PeerRules {
  const PeerRules({required this.points, required this.arena, this.guestAs});

  final int points;
  final Arena arena;

  /// Who the joining player is in a tournament, instead of their own choice.
  final Character? guestAs;

  /// Tournament matches count once.
  bool get canReplay => guestAs == null;

  PeerRules again() =>
      PeerRules(points: points, arena: arena, guestAs: guestAs);
}

/// Both sides of a two-phone match: finding the other phone, agreeing on the
/// rules, and keeping the two courts in step. The host's phone decides.
class PeerMatch extends ChangeNotifier {
  PeerMatch({required this.link, required this.me, required this.moveAssist}) {
    _subscription = link.events.listen(_onEvent);
  }

  static const int _version = 1;
  static const double _snapshotEvery = 1 / 30;

  final PeerLink link;
  Character me;
  final bool moveAssist;
  late final StreamSubscription<PeerEvent> _subscription;

  PeerStage stage = PeerStage.idle;
  bool isHost = false;
  bool isScanning = false;
  String phoneName = '';
  String failure = '';
  final Map<String, PeerDevice> devices = {};
  Character? rival;
  bool rivalAssist = true;

  /// Whether each player's racket needs a repair.
  bool isRivalWorn = false;
  bool _isWorn = false;

  /// Which arenas the other phone's version has.
  Set<String> _rivalArenas = const {};

  /// False when the other phone has a version without voice.
  bool canTalk = false;
  bool isMicOn = false;
  bool isFriendMuted = false;

  /// Set when a match should be on screen; a new object means a new match.
  PeerRules? rules;
  bool isPaused = false;

  final List<PeerMessage> _snapshots = [];
  final PlayerCommand _remote = PlayerCommand();
  double _sinceSnapshot = 0;
  double _sentMove = 0;
  bool _isDisposed = false;

  void host() {
    isHost = true;
    _enter(PeerStage.connecting);
    link.host();
  }

  void scan() {
    isHost = false;
    devices.clear();
    isScanning = true;
    _enter(PeerStage.scanning);
    link.scan();
  }

  void join(PeerDevice device) {
    phoneName = device.name;
    _enter(PeerStage.connecting);
    link.connect(device);
  }

  void leave() {
    if (stage == PeerStage.connected) link.send({'t': 'bye'});
    link.close();
    rival = null;
    rules = null;
    _enter(PeerStage.idle);
  }

  /// Host only.
  void start(PeerRules rules) {
    final chosen = _rivalArenas.contains(rules.arena.name)
        ? rules
        : PeerRules(
            points: rules.points,
            arena: Arena.village,
            guestAs: rules.guestAs,
          );
    link.send({
      't': 'start',
      'points': chosen.points,
      'arena': chosen.arena.name,
      'as': ?chosen.guestAs?.encode(),
    });
    _begin(chosen);
  }

  /// Either player may ask; the host then starts for both.
  void playAgain() =>
      isHost ? start(rules!.again()) : link.send({'t': 'again'});

  /// Tells the other phone when this player's racket wears out or is repaired.
  void setWorn(bool isWorn) {
    if (isWorn == _isWorn) return;
    _isWorn = isWorn;
    if (stage == PeerStage.connected) {
      link.send({'t': 'racket', 'worn': isWorn});
    }
  }

  void setPaused(bool paused) {
    link.send({'t': 'pause', 'on': paused});
    isPaused = paused;
    notifyListeners();
  }

  Future<MicResult> startMic() async {
    final result = await link.startMic();
    if (result == MicResult.on && stage == PeerStage.connected) {
      isMicOn = true;
      notifyListeners();
    }
    return result;
  }

  void stopMic() {
    link.stopMic();
    isMicOn = false;
    notifyListeners();
  }

  void muteFriend(bool muted) {
    link.muteFriend(muted);
    isFriendMuted = muted;
    notifyListeners();
  }

  void _begin(PeerRules chosen) {
    rules = chosen;
    if (chosen.guestAs case final player?) {
      isHost ? rival = player : me = player;
    }
    isPaused = false;
    _snapshots.clear();
    _remote
      ..move = 0
      ..clearPresses();
    _sentMove = 0;
    notifyListeners();
  }

  void _enter(PeerStage next) {
    stage = next;
    // The phone ends voice together with the connection.
    if (next != PeerStage.connected) {
      canTalk = false;
      isMicOn = false;
      isFriendMuted = false;
    }
    notifyListeners();
  }

  void _onEvent(PeerEvent event) {
    switch (event) {
      case PeerHosting(phoneName: final name):
        phoneName = name;
        _enter(PeerStage.hosting);
      case PeerScanning():
        isScanning = true;
        notifyListeners();
      case PeerScanDone():
        isScanning = false;
        notifyListeners();
      case PeerFound(:final device):
        devices[device.address] = device;
        notifyListeners();
      case PeerConnected(isHost: final chosen):
        isHost = chosen ?? isHost;
        link.send({
          't': 'hello',
          'v': _version,
          'who': me.encode(),
          'assist': moveAssist,
          'worn': _isWorn,
          'voice': link.hasVoice,
          'arenas': [for (final a in Arena.values) a.name],
        });
      case PeerReceived(:final message):
        // Someone else's phone sent this, so it can hold anything.
        try {
          _onMessage(message);
        } on Object catch (error) {
          debugPrint('Skipped a message: $error');
        }
      case PeerMicStopped():
        isMicOn = false;
        notifyListeners();
      case PeerDisconnected():
        _onLost();
      case PeerFailed(:final reason):
        failure = reason;
        _enter(PeerStage.failed);
    }
  }

  void _onLost() {
    if (stage == PeerStage.idle) return;
    _enter(PeerStage.lost);
  }

  void _onMessage(PeerMessage message) {
    switch (message['t']) {
      case 'hello':
        if (message['v'] != _version) {
          failure = 'version';
          link.close();
          _enter(PeerStage.failed);
          return;
        }
        rival = Character.tryDecode(message['who'] as String) ?? guest;
        rivalAssist = message['assist'] as bool;
        canTalk = link.hasVoice && message['voice'] == true;
        _rivalArenas = switch (message['arenas']) {
          final List<dynamic> names => names.whereType<String>().toSet(),
          // What there was before phones said so.
          _ => const {'village'},
        };
        isRivalWorn = message['worn'] == true;
        _enter(PeerStage.connected);
      case 'racket':
        isRivalWorn = message['worn'] == true;
      case 'start':
        _begin(
          PeerRules(
            points: message['points'] as int,
            // Another version may have an arena that this one doesn't.
            arena: Arena.values.asNameMap()[message['arena']] ?? Arena.village,
            guestAs: Character.tryDecode(message['as'] as String? ?? ''),
          ),
        );
      case 'again':
        if (isHost && (rules?.canReplay ?? false)) playAgain();
      case 'pause':
        isPaused = message['on'] as bool;
        notifyListeners();
      case 'c':
        // Mirrored, because the guest sees themselves on the left.
        _remote.move = -(message['m'] as num).toDouble();
        if (message['j'] == true) _remote.jump = true;
        if (message['s'] case final int shot) {
          _remote.shot = ShotType.values[shot];
        }
      case 's':
        _snapshots.add(message);
      case 'bye':
        link.close();
        _onLost();
    }
  }

  /// Host: runs the real match and tells the guest what happened.
  List<MatchEvent> updateHost(MatchEngine engine, double dt) {
    engine.rightCommand.move = _remote.move;
    if (_remote.jump) engine.rightCommand.jump = true;
    if (_remote.shot != null) engine.rightCommand.shot = _remote.shot;
    _remote.clearPresses();
    engine.update(dt);
    final events = engine.takeEvents();
    _sinceSnapshot += dt;
    if (events.isNotEmpty || _sinceSnapshot >= _snapshotEvery) {
      _sinceSnapshot = 0;
      link.send({
        't': 's',
        ...MatchSync.snapshot(engine),
        if (events.isNotEmpty)
          'e': [for (final e in events) MatchSync.encodeEvent(e)],
      });
    }
    return events;
  }

  /// Guest: sends the controls and follows the host's match.
  List<MatchEvent> updateGuest(MatchEngine engine, double dt) {
    final input = engine.leftCommand;
    final pressed = input.jump || input.shot != null;
    if (pressed ||
        (input.move - _sentMove).abs() > 0.08 ||
        (input.move == 0 && _sentMove != 0)) {
      _sentMove = input.move;
      link.send({
        't': 'c',
        'm': input.move,
        if (input.jump) 'j': true,
        if (input.shot != null) 's': input.shot!.index,
      });
    }
    input.clearPresses();
    engine.follow(dt);

    final events = <MatchEvent>[];
    for (final snapshot in _snapshots) {
      try {
        MatchSync.apply(snapshot, engine);
        for (final e in snapshot['e'] as List<dynamic>? ?? const []) {
          events.add(MatchSync.decodeEvent(e as List<dynamic>));
        }
      } on Object catch (error) {
        debugPrint('Skipped a snapshot: $error');
      }
    }
    _snapshots.clear();
    return events;
  }

  @override
  void notifyListeners() {
    // The microphone question can still be open when the lobby closes.
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
