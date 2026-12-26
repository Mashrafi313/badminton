import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/internet_link.dart';
import 'package:badminton/core/peer_link.dart';
import 'package:badminton/features/bluetooth/peer_match.dart';
import 'package:badminton/features/match/domain/match_engine.dart';
import 'package:badminton_relay/relay.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _until(bool Function() happened) async {
  for (var i = 0; i < 300 && !happened(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(happened(), isTrue);
}

void main() {
  late Relay relay;
  final phones = <PeerMatch>[];

  PeerMatch phone() {
    final match = PeerMatch(
      link: InternetLink(server: 'ws://localhost:${relay.port}'),
      me: guest,
      moveAssist: true,
    );
    phones.add(match);
    return match;
  }

  Future<void> join(PeerMatch match, String code) async =>
      match.join(PeerDevice(name: code, address: code, paired: false));

  setUp(() async {
    relay = Relay(roomLife: const Duration(milliseconds: 600));
    await relay.start(port: 0);
  });
  tearDown(() async {
    for (final p in phones) {
      p
        ..leave()
        ..dispose();
    }
    phones.clear();
    await relay.stop();
  });

  test('two phones meet with a code and play a match', () async {
    final host = phone()..host();
    await _until(() => host.stage == PeerStage.hosting);
    expect(host.phoneName, hasLength(Relay.codeLength));
    final friend = phone();
    await join(friend, host.phoneName.toLowerCase());
    await _until(
      () =>
          host.stage == PeerStage.connected &&
          friend.stage == PeerStage.connected,
    );
    expect(host.isHost, isTrue);
    expect(friend.isHost, isFalse);
    expect(host.canTalk, isFalse);

    host.start(const PeerRules(points: 7, arena: Arena.snow));
    await _until(() => friend.rules != null);
    expect(friend.rules!.arena, Arena.snow);

    final real = MatchEngine();
    final copy = MatchEngine();
    real.score.left = 3;
    host.updateHost(real, 1 / 20);
    await _until(() {
      friend.updateGuest(copy, 1 / 60);
      return copy.score.right == 3;
    });

    friend.leave();
    await _until(() => host.stage == PeerStage.lost);
  });

  test('strangers are paired, and one of them hosts', () async {
    final first = phone()..scan();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final second = phone()..scan();
    await _until(
      () =>
          first.stage == PeerStage.connected &&
          second.stage == PeerStage.connected,
    );
    expect(first.isHost, isTrue);
    expect(second.isHost, isFalse);
  });

  test('someone who stopped looking is not paired', () async {
    final first = phone()..scan();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    first.leave();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final second = phone()..scan();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(second.stage, PeerStage.scanning);
    expect(first.stage, PeerStage.idle);
  });

  test('says why it failed', () async {
    final lost = phone();
    await join(lost, 'ZZZZZ');
    await _until(() => lost.stage == PeerStage.failed);
    expect(lost.failure, 'noRoom');

    final lonely = phone()..host();
    await _until(() => lonely.stage == PeerStage.failed);
    expect(lonely.failure, 'nobody');

    final offline = phone();
    await relay.stop();
    offline.host();
    await _until(() => offline.stage == PeerStage.failed);
    expect(offline.failure, 'noInternet');
  });

  test('a stranger sending nonsense does no harm', () async {
    final host = phone()..host();
    await _until(() => host.stage == PeerStage.hosting);
    final rude = InternetLink(server: 'ws://localhost:${relay.port}');
    final events = <PeerEvent>[];
    rude.events.listen(events.add);
    rude.connect(PeerDevice(name: '', address: host.phoneName, paired: false));
    await _until(() => events.whereType<PeerConnected>().isNotEmpty);
    rude
      ..send({'t': 'hello', 'v': 1, 'who': 5})
      ..send({'t': 'pause', 'on': 'yes'})
      ..send({'t': 'hello', 'v': 1, 'who': guest.encode(), 'assist': true});
    await _until(() => host.stage == PeerStage.connected);
    // An older version without the nature arenas gets one that it has.
    host.start(const PeerRules(points: 7, arena: Arena.snow));
    expect(host.rules!.arena, Arena.village);
    rude.close();
  });
}
