import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'internet_link.dart';

typedef PeerMessage = Map<String, dynamic>;

sealed class PeerEvent {
  const PeerEvent();
}

class PeerHosting extends PeerEvent {
  const PeerHosting(this.phoneName);
  final String phoneName;
}

class PeerScanning extends PeerEvent {
  const PeerScanning();
}

class PeerScanDone extends PeerEvent {
  const PeerScanDone();
}

class PeerFound extends PeerEvent {
  const PeerFound(this.device);
  final PeerDevice device;
}

class PeerConnected extends PeerEvent {
  const PeerConnected({this.isHost});

  /// Set when neither player chose who hosts.
  final bool? isHost;
}

class PeerReceived extends PeerEvent {
  const PeerReceived(this.message);
  final PeerMessage message;
}

class PeerDisconnected extends PeerEvent {
  const PeerDisconnected();
}

class PeerFailed extends PeerEvent {
  const PeerFailed(this.reason);
  final String reason;
}

/// The microphone was turned off by the phone, not the player.
class PeerMicStopped extends PeerEvent {
  const PeerMicStopped();
}

enum MicResult { on, permission, disconnected, failed }

class PeerDevice {
  const PeerDevice({
    required this.name,
    required this.address,
    required this.paired,
  });

  final String name;
  final String address;
  final bool paired;
}

/// A connection to one other phone.
abstract class PeerLink {
  Stream<PeerEvent> get events;
  void host();
  void scan();
  void connect(PeerDevice device);
  void send(PeerMessage message);

  /// Whether the players can talk to each other.
  bool get hasVoice;

  /// Sends this player's voice until [stopMic]. Asks for permission if needed.
  Future<MicResult> startMic();
  void stopMic();
  void muteFriend(bool muted);
  void close();
}

/// How two phones reach each other.
enum PeerRoute {
  /// The same Wi-Fi, or one phone on the other's hotspot.
  wifi('Wi-Fi or hotspot'),
  bluetooth('Bluetooth'),

  /// Anywhere in the world, through a server.
  internet('Internet');

  const PeerRoute(this.label);
  final String label;

  /// The ways that work on this phone.
  static List<PeerRoute> get available => [
    if (PhoneLink.isAvailable) ...[wifi, bluetooth],
    if (InternetLink.isAvailable) internet,
  ];

  PeerLink open() => this == internet ? InternetLink() : PhoneLink(this);
}

/// Talks to the Android connection code. Messages are JSON, one per line.
class PhoneLink implements PeerLink {
  PhoneLink(PeerRoute route)
    : _methods = MethodChannel('badminton/${route.name}'),
      _channel = EventChannel('badminton/${route.name}/events');

  final MethodChannel _methods;
  final EventChannel _channel;

  static bool get isAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final BytesBuilder _partial = BytesBuilder();

  @override
  late final Stream<PeerEvent> events = _channel
      .receiveBroadcastStream()
      .expand((raw) => _decode(raw as Map<Object?, Object?>))
      .asBroadcastStream();

  @override
  bool get hasVoice => true;

  @override
  void host() => _call('host');

  @override
  void scan() => _call('scan');

  @override
  void connect(PeerDevice device) =>
      _call('connect', {'address': device.address});

  @override
  void send(PeerMessage message) => _call(
    'send',
    Uint8List.fromList(utf8.encode('${jsonEncode(message)}\n')),
  );

  @override
  Future<MicResult> startMic() async {
    try {
      final result = await _methods.invokeMethod<String>('startMic');
      return MicResult.values.asNameMap()[result] ?? MicResult.failed;
    } on PlatformException catch (error) {
      debugPrint('Could not start the microphone: $error');
      return MicResult.failed;
    }
  }

  @override
  void stopMic() => _call('stopMic');

  @override
  void muteFriend(bool muted) => _call('muteFriend', muted);

  @override
  void close() => _call('close');

  void _call(String method, [Object? arguments]) {
    _methods
        .invokeMethod<void>(method, arguments)
        .catchError((Object error) => debugPrint('Phone link $method: $error'));
  }

  Iterable<PeerEvent> _decode(Map<Object?, Object?> raw) sync* {
    switch (raw['type']) {
      case 'hosting':
        yield PeerHosting(raw['name'] as String? ?? 'this phone');
      case 'scanning':
        yield const PeerScanning();
      case 'scanDone':
        yield const PeerScanDone();
      case 'found':
        yield PeerFound(
          PeerDevice(
            name: raw['name']! as String,
            address: raw['address']! as String,
            paired: raw['paired']! as bool,
          ),
        );
      case 'connected':
        _partial.clear();
        yield const PeerConnected();
      case 'data':
        yield* _readLines(raw['bytes']! as Uint8List);
      case 'micStopped':
        yield const PeerMicStopped();
      case 'disconnected':
        yield const PeerDisconnected();
      case 'error':
        yield PeerFailed(raw['reason'] as String? ?? 'failed');
    }
  }

  Iterable<PeerEvent> _readLines(Uint8List bytes) sync* {
    var start = 0;
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != 0x0A) continue;
      _partial.add(Uint8List.sublistView(bytes, start, i));
      start = i + 1;
      final line = _partial.takeBytes();
      try {
        yield PeerReceived(jsonDecode(utf8.decode(line)) as PeerMessage);
      } on FormatException catch (error) {
        debugPrint('Skipped a damaged message: $error');
      }
    }
    _partial.add(Uint8List.sublistView(bytes, start));
  }
}
