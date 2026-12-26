import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import 'commentary.dart';

enum Sfx {
  hit('hit'),
  smash('smash'),
  superSmash('super'),
  swing('swing'),
  net('net'),
  perfect('perfect'),
  point('point'),
  losePoint('lose_point'),
  cheer('cheer'),
  whistle('whistle'),
  click('click'),
  win('win'),
  lose('lose');

  const Sfx(this.file);
  final String file;
}

abstract class GameAudio {
  void play(Sfx sfx, {double volume = 1});

  /// Replaces whatever the commentator was saying.
  void speak(CommentaryLine line);
}

class SilentAudio implements GameAudio {
  const SilentAudio();

  @override
  void play(Sfx sfx, {double volume = 1}) {}

  @override
  void speak(CommentaryLine line) {}
}

/// Keeps players preloaded so effects start without a delay.
class PooledAudio implements GameAudio {
  PooledAudio({required this.isEnabled});

  final bool Function() isEnabled;
  final Map<Sfx, AudioPool> _pools = {};
  AudioPlayer? _voice;

  Future<void> load() async {
    try {
      // Lets the player's own music keep playing.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (final sfx in Sfx.values) {
        _pools[sfx] = await FlameAudio.createPool(
          '${sfx.file}.wav',
          maxPlayers: sfx == Sfx.hit || sfx == Sfx.swing ? 4 : 2,
        );
      }
      await FlameAudio.audioCache.loadAll([
        for (final cue in Cue.values)
          for (final line in cue.lines) _clip(line),
      ]);
      _voice = AudioPlayer()..audioCache = FlameAudio.audioCache;
    } on Object catch (error) {
      debugPrint('Sound is unavailable: $error');
    }
  }

  @override
  void play(Sfx sfx, {double volume = 1}) {
    if (!isEnabled()) return;
    _pools[sfx]
        ?.start(volume: volume)
        .then<void>(
          (_) {},
          onError: (Object error) => debugPrint('Could not play $sfx: $error'),
        );
  }

  static String _clip(CommentaryLine line) => 'voice/${line.file}.mp3';

  @override
  void speak(CommentaryLine line) {
    if (!isEnabled()) return;
    _voice
        ?.play(AssetSource(_clip(line)))
        .then<void>(
          (_) {},
          onError: (Object error) =>
              debugPrint('Could not say ${line.file}: $error'),
        );
  }
}
