import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'peer_link.dart';

/// Reaches another phone anywhere, through the small server in `server/`.
/// [scan] looks for any player, and [connect] takes a room code as address.
class InternetLink implements PeerLink {
  InternetLink({this.server = defaultServer});

  /// Such as wss://relay.example.com. Set with --dart-define=RELAY_URL.
  static const String defaultServer = String.fromEnvironment('RELAY_URL');

  static bool get isAvailable => !kIsWeb && defaultServer != '';

  static const Duration _patience = Duration(seconds: 15);

  final String server;
  final StreamController<PeerEvent> _events = StreamController.broadcast();
  WebSocket? _socket;
  bool _isJoined = false;

  /// Goes up with every attempt, so that an abandoned one is noticed.
  int _attempt = 0;

  @override
  Stream<PeerEvent> get events => _events.stream;

  @override
  bool get hasVoice => false;

  @override
  void host() => _open('host');

  @override
  void scan() => _open('any');

  @override
  void connect(PeerDevice device) =>
      _open('join/${Uri.encodeComponent(device.address)}');

  Future<void> _open(String path) async {
    close();
    final attempt = _attempt;
    try {
      final socket = await WebSocket.connect(
        '$server/$path',
        // Small messages gain nothing, and it would add a delay.
        compression: CompressionOptions.compressionOff,
      ).timeout(_patience);
      if (attempt != _attempt) return unawaited(socket.close());
      socket.pingInterval = const Duration(seconds: 5);
      _socket = socket;
      socket.listen(
        (raw) => _onData(attempt, raw),
        onError: (Object error) => debugPrint('Internet link: $error'),
        onDone: () => _onDone(attempt),
      );
    } on Exception catch (error) {
      debugPrint('Could not reach the server: $error');
      if (attempt == _attempt) _events.add(const PeerFailed('noInternet'));
    }
  }

  void _onData(int attempt, Object? raw) {
    if (attempt != _attempt || raw is! String) return;
    final PeerMessage message;
    try {
      message = jsonDecode(raw) as PeerMessage;
    } on Object catch (error) {
      return debugPrint('Skipped a damaged message: $error');
    }
    // Once joined, everything comes from the other player.
    if (_isJoined) return _events.add(PeerReceived(message));
    switch (message['relay']) {
      case 'code':
        _events.add(PeerHosting(message['code'] as String));
      case 'joined':
        _isJoined = true;
        _events.add(PeerConnected(isHost: message['host'] as bool));
      case 'error':
        close();
        _events.add(PeerFailed(message['reason'] as String));
    }
  }

  void _onDone(int attempt) {
    if (attempt != _attempt) return;
    final wasJoined = _isJoined;
    close();
    _events.add(
      wasJoined ? const PeerDisconnected() : const PeerFailed('noInternet'),
    );
  }

  @override
  void send(PeerMessage message) => _socket?.add(jsonEncode(message));

  @override
  Future<MicResult> startMic() async => MicResult.failed;

  @override
  void stopMic() {}

  @override
  void muteFriend(bool muted) {}

  @override
  void close() {
    _attempt++;
    _isJoined = false;
    _socket?.close();
    _socket = null;
  }
}
