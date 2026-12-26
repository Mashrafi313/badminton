import 'dart:async';

import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/peer_link.dart';
import 'package:badminton/features/bluetooth/peer_match.dart';
import 'package:badminton/features/bluetooth/talk_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLink implements PeerLink {
  final controller = StreamController<PeerEvent>.broadcast(sync: true);
  final sent = <PeerMessage>[];
  MicResult micResult = MicResult.on;
  bool micRunning = false;
  bool? muted;

  @override
  Stream<PeerEvent> get events => controller.stream;
  @override
  bool get hasVoice => true;
  @override
  void host() {}
  @override
  void scan() {}
  @override
  void connect(PeerDevice device) {}
  @override
  void send(PeerMessage message) => sent.add(message);
  @override
  Future<MicResult> startMic() async {
    micRunning = micResult == MicResult.on;
    return micResult;
  }

  @override
  void stopMic() => micRunning = false;
  @override
  void muteFriend(bool muted) => this.muted = muted;
  @override
  void close() {}

  void greet({bool voice = true}) {
    controller
      ..add(const PeerConnected())
      ..add(
        PeerReceived({
          't': 'hello',
          'v': 1,
          'who': guest.encode(),
          'assist': true,
          if (voice) 'voice': true,
        }),
      );
  }
}

void main() {
  late _FakeLink link;
  late PeerMatch peer;

  setUp(() {
    link = _FakeLink();
    peer = PeerMatch(link: link, me: guest, moveAssist: true);
  });
  tearDown(() => peer.dispose());

  test('tells the other phone that it can talk, with the mic off', () {
    link.greet();
    expect(link.sent.single['voice'], isTrue);
    expect(peer.canTalk, isTrue);
    expect(peer.isMicOn, isFalse);
  });

  test('still plays, without voice, against an older version', () {
    link.greet(voice: false);
    expect(peer.stage, PeerStage.connected);
    expect(peer.canTalk, isFalse);
  });

  test('voice settings end with the connection', () async {
    link.greet();
    await peer.startMic();
    peer.muteFriend(true);
    expect(peer.isMicOn, isTrue);
    expect(link.muted, isTrue);
    link.controller.add(const PeerDisconnected());
    expect(peer.isMicOn, isFalse);
    expect(peer.isFriendMuted, isFalse);
    expect(peer.canTalk, isFalse);
  });

  test('each phone knows when the other racket is worn out', () {
    peer.setWorn(true);
    link.greet();
    expect(link.sent.single['worn'], isTrue);
    expect(peer.isRivalWorn, isFalse);
    peer
      ..setWorn(false)
      ..setWorn(false);
    expect(link.sent.last, {'t': 'racket', 'worn': false});
    expect(link.sent, hasLength(2));
    link.controller.add(const PeerReceived({'t': 'racket', 'worn': true}));
    expect(peer.isRivalWorn, isTrue);
  });

  Future<void> pumpButton(WidgetTester tester) => tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(851, 393),
      builder: (_, _) => MaterialApp(
        home: Scaffold(body: TalkButton(peer: peer)),
      ),
    ),
  );

  testWidgets('the button turns the mic on and off', (tester) async {
    link.greet();
    await pumpButton(tester);
    await tester.tap(find.byIcon(Icons.mic_off_rounded));
    await tester.pump();
    expect(link.micRunning, isTrue);
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    expect(link.micRunning, isFalse);
    expect(find.byIcon(Icons.mic_off_rounded), findsOneWidget);
  });

  testWidgets('the button follows the phone turning the mic off', (
    tester,
  ) async {
    link.greet();
    await peer.startMic();
    await pumpButton(tester);
    link.controller.add(const PeerMicStopped());
    await tester.pump();
    expect(find.byIcon(Icons.mic_off_rounded), findsOneWidget);
  });

  testWidgets('explains a refused permission', (tester) async {
    link
      ..micResult = MicResult.permission
      ..greet();
    await pumpButton(tester);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(find.textContaining('Allow the microphone'), findsOneWidget);
    expect(peer.isMicOn, isFalse);
  });

  testWidgets('hides the button when the friend cannot listen', (tester) async {
    link.greet(voice: false);
    await pumpButton(tester);
    expect(find.byType(IconButton), findsNothing);
  });
}
