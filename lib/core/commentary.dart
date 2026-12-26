import 'dart:math';

/// One recorded sentence. `tool/make_commentary.py` reads these to make the
/// clips, so run it after changing a line.
class CommentaryLine {
  const CommentaryLine(this.file, this.text);

  final String file;
  final String text;
}

/// Moments the commentator talks about. A higher [priority] may interrupt.
enum Cue {
  start(2, [
    CommentaryLine('start_1', 'Ready? Let the fun begin!'),
    CommentaryLine('start_2', 'Here we go! Have fun!'),
  ]),
  smash(0, [
    CommentaryLine('smash_1', 'Boom! What a smash!'),
    CommentaryLine('smash_2', 'Wow, so fast!'),
    CommentaryLine('smash_3', 'Zoom! Great hit!'),
  ]),
  superSmash(1, [
    CommentaryLine('super_1', 'Super smash! Wow!'),
    CommentaryLine('super_2', 'Kaboom! Super power!'),
  ]),
  trick(0, [
    CommentaryLine('trick_1', 'Ooh, tricky!'),
    CommentaryLine('trick_2', 'Magic shot!'),
    CommentaryLine('trick_3', 'Sneaky! I love it!'),
  ]),
  longRally(1, [
    CommentaryLine('rally_1', 'Keep going! Keep going!'),
    CommentaryLine('rally_2', 'Wow, what a long rally!'),
    CommentaryLine('rally_3', 'You are both amazing!'),
  ]),
  goodPoint(2, [
    CommentaryLine('point_1', 'Yay! You got a point!'),
    CommentaryLine('point_2', 'Great job!'),
    CommentaryLine('point_3', 'Awesome shot!'),
    CommentaryLine('point_4', 'High five!'),
  ]),
  lostPoint(2, [
    CommentaryLine('lost_1', 'Good try! You can do it!'),
    CommentaryLine('lost_2', 'So close! Try again!'),
    CommentaryLine('lost_3', 'No worries! Next one is yours!'),
  ]),
  out(2, [
    CommentaryLine('out_1', 'Oops! That one went out!'),
    CommentaryLine('out_2', 'Whoops! Too far!'),
  ]),
  net(2, [
    CommentaryLine('net_1', 'Oops! The net caught it!'),
    CommentaryLine('net_2', 'Uh oh! Hit it a little higher!'),
  ]),
  level(3, [
    CommentaryLine('level_1', 'Same score! So exciting!'),
    CommentaryLine('level_2', 'It is a tie! Who will win?'),
  ]),
  matchPoint(3, [
    CommentaryLine('match_point_1', 'Match point! So exciting!'),
    CommentaryLine('match_point_2', 'Ooh! This could be the last point!'),
  ]),
  won(4, [
    CommentaryLine('won_1', 'Hooray! You won!'),
    CommentaryLine('won_2', 'You did it! You are a star!'),
  ]),
  lost(4, [
    CommentaryLine('lose_1', 'Great game! Want to play again?'),
    CommentaryLine('lose_2', 'You played so well! Try again!'),
  ]),
  gameOver(4, [
    CommentaryLine('over_1', 'What a game! Well done, both of you!'),
    CommentaryLine('over_2', 'Great match! High five, everyone!'),
  ]);

  const Cue(this.priority, this.lines);

  final int priority;
  final List<CommentaryLine> lines;
}

/// Decides what to say, so that lines never pile up or repeat back to back.
class Commentator {
  Commentator({required this.speak, required this.isOn, Random? random})
    : _random = random ?? Random();

  static const double _lineSeconds = 2.4;
  static const double _quietSeconds = 3;

  final void Function(CommentaryLine line) speak;
  final bool Function() isOn;
  final Random _random;
  final Map<Cue, int> _lastUsed = {};

  CommentaryLine? _line;
  int _priority = 0;
  double _age = 0;

  /// The words to show on screen right now.
  String? get caption => _line?.text;

  void update(double dt) {
    _age += dt;
    if (_age >= _lineSeconds) _line = null;
  }

  void say(Cue cue) {
    if (!isOn()) return;
    final isBusy = _line != null && _priority >= cue.priority;
    // Small moments also wait for a short silence.
    final isTooSoon =
        cue.priority == 0 &&
        _lastUsed.isNotEmpty &&
        _age < _lineSeconds + _quietSeconds;
    if (isBusy || isTooSoon) return;

    final last = _lastUsed[cue];
    var pick = _random.nextInt(cue.lines.length);
    if (pick == last) pick = (pick + 1) % cue.lines.length;
    _lastUsed[cue] = pick;
    _priority = cue.priority;
    _age = 0;
    speak(_line = cue.lines[pick]);
  }
}
