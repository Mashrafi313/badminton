import 'package:flutter/services.dart';

import '../domain/athlete.dart';
import '../domain/court.dart';

/// Keyboard play for desktop and web.
class MatchKeyboard {
  MatchKeyboard({
    required this.left,
    required this.right,
    required this.twoPlayer,
  });

  final PlayerCommand left;
  final PlayerCommand right;
  final bool twoPlayer;
  final Set<LogicalKeyboardKey> _held = {};

  /// Returns true when the key belongs to the game.
  bool handle(KeyEvent event) {
    final key = event.logicalKey;
    if (!_moveKeys.contains(key)) {
      return event is KeyDownEvent && _press(key);
    }
    if (event is KeyUpEvent) {
      _held.remove(key);
    } else {
      _held.add(key);
    }
    final letters = _axis(LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyD);
    final arrows = _axis(
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
    );
    if (twoPlayer) {
      left.move = letters;
      right.move = arrows;
    } else {
      left.move = (letters + arrows).clamp(-1, 1);
    }
    return true;
  }

  static final _moveKeys = {
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  double _axis(LogicalKeyboardKey minus, LogicalKeyboardKey plus) =>
      (_held.contains(plus) ? 1.0 : 0.0) - (_held.contains(minus) ? 1.0 : 0.0);

  bool _press(LogicalKeyboardKey key) {
    final second = twoPlayer ? right : left;
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.space) {
      left.jump = true;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      second.jump = true;
    } else if (_leftShots[key] case final shot?) {
      left.shot = shot;
    } else if (_rightShots[key] case final shot?) {
      second.shot = shot;
    } else {
      return false;
    }
    return true;
  }

  static final _leftShots = {
    LogicalKeyboardKey.keyF: ShotType.smash,
    LogicalKeyboardKey.keyG: ShotType.clear,
    LogicalKeyboardKey.keyH: ShotType.drop,
    LogicalKeyboardKey.keyT: ShotType.trick,
  };

  static final _rightShots = {
    LogicalKeyboardKey.keyJ: ShotType.smash,
    LogicalKeyboardKey.keyK: ShotType.clear,
    LogicalKeyboardKey.keyL: ShotType.drop,
    LogicalKeyboardKey.keyI: ShotType.trick,
  };
}
