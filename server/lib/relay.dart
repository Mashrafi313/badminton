import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Brings two players together and passes their messages on. It never looks
/// inside a message and keeps nothing.
///
/// A phone opens one of these as a WebSocket:
///  * `/host` makes a room and is told its code
///  * `/join/CODE` enters a friend's room
///  * `/any` meets whoever else is looking for a game
class Relay {
  Relay({this.roomLife = const Duration(minutes: 10), Random? random})
      : _random = random ?? Random.secure();

  /// Letters and numbers that can't be mistaken for each other.
  static const String _letters = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const int codeLength = 5;
  static const int _maxPlayers = 2000;
  static const int _maxMessage = 16 * 1024;
  static const int _maxPerSecond = 200;

  /// How long a room waits for the second player.
  final Duration roomLife;
  final Random _random;
  final Map<String, _Player> _rooms = {};
  _Player? _waiting;
  int _players = 0;
  HttpServer? _server;

  int get port => _server!.port;

  Future<void> start({int port = 8080, Object? address}) async {
    final server = await HttpServer.bind(
      address ?? InternetAddress.anyIPv4,
      port,
    );
    _server = server;
    server.listen((request) {
      _open(request).catchError((Object error) {
        stderr.writeln('Could not open a connection: $error');
      });
    });
  }

  Future<void> stop() async => _server?.close(force: true);

  Future<void> _open(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      // Hosts ask for this to see that the server is alive.
      request.response.write('Badminton relay');
      return request.response.close();
    }
    if (_players >= _maxPlayers) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      return request.response.close();
    }
    final path = request.uri.pathSegments;
    final socket = await WebSocketTransformer.upgrade(
      request,
      compression: CompressionOptions.compressionOff,
    );
    socket.pingInterval = const Duration(seconds: 10);
    final player = _Player(socket);
    _players++;
    socket.listen(
      (message) => _pass(player, message),
      onError: (Object _) {},
      onDone: () => _leave(player),
    );
    switch (path) {
      case ['host']:
        _host(player);
      case ['join', final code]:
        _join(player, code.toUpperCase());
      case ['any']:
        _meet(player);
      default:
        _refuse(player, 'version');
    }
  }

  void _host(_Player player) {
    String code;
    do {
      code = [
        for (var i = 0; i < codeLength; i++)
          _letters[_random.nextInt(_letters.length)],
      ].join();
    } while (_rooms.containsKey(code));
    _rooms[code] = player;
    player
      ..code = code
      ..tell({'relay': 'code', 'code': code});
    _expire(player);
  }

  void _join(_Player player, String code) {
    final host = _rooms.remove(code);
    if (host == null) return _refuse(player, 'noRoom');
    _pair(host, player);
  }

  void _meet(_Player player) {
    final first = _waiting;
    if (first != null) {
      _waiting = null;
      return _pair(first, player);
    }
    _waiting = player;
    _expire(player);
  }

  void _expire(_Player player) => player.patience = Timer(roomLife, () {
        _forget(player);
        _refuse(player, 'nobody');
      });

  void _pair(_Player host, _Player guest) {
    host.patience?.cancel();
    host
      ..friend = guest
      ..tell({'relay': 'joined', 'host': true});
    guest
      ..friend = host
      ..tell({'relay': 'joined', 'host': false});
  }

  void _refuse(_Player player, String reason) {
    player
      ..tell({'relay': 'error', 'reason': reason})
      ..socket.close();
  }

  void _pass(_Player from, Object? message) {
    if (message is! String ||
        message.length > _maxMessage ||
        !from.mayTalk(_maxPerSecond)) {
      from.socket.close(WebSocketStatus.policyViolation);
      return;
    }
    from.friend?.socket.add(message);
  }

  void _forget(_Player player) {
    player.patience?.cancel();
    if (identical(_waiting, player)) _waiting = null;
    if (identical(_rooms[player.code], player)) _rooms.remove(player.code);
  }

  void _leave(_Player player) {
    _players--;
    _forget(player);
    final friend = player.friend;
    player.friend = null;
    friend
      ?..friend = null
      ..socket.close();
  }
}

class _Player {
  _Player(this.socket);

  final WebSocket socket;
  final Stopwatch _clock = Stopwatch()..start();
  int _sent = 0;
  _Player? friend;
  String? code;
  Timer? patience;

  void tell(Map<String, Object> message) => socket.add(jsonEncode(message));

  bool mayTalk(int perSecond) {
    if (_clock.elapsedMilliseconds >= 1000) {
      _clock.reset();
      _sent = 0;
    }
    return ++_sent <= perSecond;
  }
}
