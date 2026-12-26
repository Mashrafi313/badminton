import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../app/scaling.dart';
import '../../core/peer_link.dart';
import 'peer_match.dart';

/// Turns this player's microphone on and off. Hidden when nobody can listen.
class TalkButton extends StatelessWidget {
  const TalkButton({required this.peer, super.key});

  final PeerMatch peer;

  Future<void> _toggle(BuildContext context) async {
    if (peer.isMicOn) return peer.stopMic();
    final messenger = ScaffoldMessenger.of(context);
    final problem = switch (await peer.startMic()) {
      MicResult.on || MicResult.disconnected => null,
      MicResult.permission =>
        'Allow the microphone for Badminton in your phone settings to talk.',
      MicResult.failed => 'The microphone is busy. Close other apps using it.',
    };
    if (problem == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(problem)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: peer,
    builder: (context, _) {
      if (!peer.canTalk) return const SizedBox.shrink();
      final isOn = peer.isMicOn;
      return IconButton.filled(
        tooltip: isOn ? 'Turn microphone off' : 'Talk to your friend',
        style: IconButton.styleFrom(
          backgroundColor: isOn ? Palette.lime : Palette.panelLight,
          foregroundColor: isOn ? Palette.ink : Palette.text,
          minimumSize: tapSize,
        ),
        onPressed: () => _toggle(context),
        icon: Icon(isOn ? Icons.mic_rounded : Icons.mic_off_rounded),
      );
    },
  );
}
