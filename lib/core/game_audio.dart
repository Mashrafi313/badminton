import 'dart:math';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import 'commentary.dart';

enum Sfx {
  hit('hit', takes: 3, players: 2),
  smash('smash', takes: 2),
  superSmash('super'),
  swing('swing', takes: 3),
  step('step', takes: 4),
  squeak('squeak', takes: 3, players: 1),
  net('net'),
  perfect('perfect'),
  point('point'),
  losePoint('lose_point'),
  applause('applause'),
  cheer('cheer'),
  gasp('gasp', players: 1),
  whistle('whistle'),
  click('click'),
  win('win'),
  lose('lose');

  const Sfx(this.file, {this.takes = 1, this.players = 2});
  final String file;

  /// Different recordings of the same sound, so that it never gets monotonous.
  final int takes;

  /// How many can sound at once, for each take.
  final int players;

  List<String> get files => takes == 1
      ? ['$file.wav']
      : [for (var i = 1; i <= takes; i++) '${file}_$i.wav'];
}

abstract class GameAudio {
  void play(Sfx sfx, {double volume = 1});

  /// Replaces whatever the commentator was saying.
  void speak(CommentaryLine line);

  /// The murmur of the spectators, from 0 (silent) to 1.
  void setCrowd(double level);
}

class SilentAudio implements GameAudio {
  const SilentAudio();

  @override
  void play(Sfx sfx, {double volume = 1}) {}

  @override
  void speak(CommentaryLine line) {}

  @override
  void setCrowd(double level) {}
}

/// Keeps players preloaded so effects start without a delay.
class PooledAudio implements GameAudio {
  PooledAudio({required this.isEnabled});

  final bool Function() isEnabled;
  final Map<Sfx, List<AudioPool>> _pools = {};
  final Random _random = Random();
  AudioPlayer? _voice;
  AudioPlayer? _crowd;
  double _crowdLevel = 0;

  Future<void> load() async {
    try {
      // Lets the player's own music keep playing.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (final sfx in Sfx.values) {
        _pools[sfx] = [
          for (final file in sfx.files)
            await FlameAudio.createPool(file, maxPlayers: sfx.players),
        ];
      }
      await FlameAudio.audioCache.loadAll([
        for (final cue in Cue.values)
          for (final line in cue.lines) _clip(line),
      ]);
      _voice = AudioPlayer()..audioCache = FlameAudio.audioCache;
      final crowd = AudioPlayer()..audioCache = FlameAudio.audioCache;
      await crowd.setReleaseMode(ReleaseMode.loop);
      await crowd.setSource(AssetSource('crowd.wav'));
      _crowd = crowd;
    } on Object catch (error) {
      debugPrint('Sound is unavailable: $error');
    }
  }

  @override
  void play(Sfx sfx, {double volume = 1}) {
    if (!isEnabled()) return;
    final takes = _pools[sfx];
    if (takes == null) return;
    takes[_random.nextInt(takes.length)]
        .start(volume: volume)
        .then<void>(
          (_) {},
          onError: (Object error) => debugPrint('Could not play $sfx: $error'),
        );
  }

  @override
  void setCrowd(double level) {
    final target = isEnabled() ? level : 0.0;
    final crowd = _crowd;
    if (crowd == null || target == _crowdLevel) return;
    final wasSilent = _crowdLevel == 0;
    _crowdLevel = target;
    Future<void> change() async {
      if (target == 0) return crowd.pause();
      await crowd.setVolume(target);
      if (wasSilent) await crowd.resume();
    }

    change().then<void>(
      (_) {},
      onError: (Object error) => debugPrint('Could not play the crowd: $error'),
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
