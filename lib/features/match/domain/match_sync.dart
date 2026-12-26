import 'athlete.dart';
import 'court.dart';
import 'match_engine.dart';
import 'match_event.dart';

/// Copies a match from the host's phone to the guest's. The guest always sees
/// themselves on the left, so sides are swapped and x is mirrored on arrival.
abstract final class MatchSync {
  static double _round(double value) => (value * 1000).roundToDouble() / 1000;

  static Map<String, dynamic> snapshot(MatchEngine e) => {
    'p': e.phase.index,
    'sv': e.server.index,
    'lh': e.lastHitter?.index,
    'lw': e.lastPointWinner?.index,
    'sc': [e.score.left, e.score.right],
    'r': [e.rallyHits, e.longestRally],
    'lx': e.landingX == null ? null : _round(e.landingX!),
    's': [
      for (final v in [e.shuttle.x, e.shuttle.y, e.shuttle.vx, e.shuttle.vy])
        _round(v),
    ],
    'a': [_athlete(e.left), _athlete(e.right)],
  };

  static List<Object?> _athlete(Athlete a) => [
    _round(a.x),
    _round(a.vx),
    _round(a.height),
    _round(a.vy),
    _round(a.energy),
    a.swing?.index,
    _round(a.sinceHit.clamp(0, 10)),
    a.lastHitOverhead,
    _round(a.stamina),
  ];

  static Side _swap(int index) => Side.values[index].opponent;

  static void apply(Map<String, dynamic> data, MatchEngine e) {
    double number(Object? v) => (v! as num).toDouble();
    final phase = MatchPhase.values[data['p'] as int];
    final isNewPhase = phase != e.phase;
    final hitter = data['lh'] as int?;
    final winner = data['lw'] as int?;
    final landing = data['lx'] as num?;
    final score = data['sc'] as List<dynamic>;
    final rally = data['r'] as List<dynamic>;
    e
      ..phase = phase
      ..server = _swap(data['sv'] as int)
      ..lastPointWinner = winner == null ? null : _swap(winner)
      ..landingX = landing == null ? null : -landing.toDouble()
      ..rallyHits = rally[0] as int
      ..longestRally = rally[1] as int;
    e.score
      ..left = score[1] as int
      ..right = score[0] as int;

    final newHitter = hitter == null ? null : _swap(hitter);
    final snap = isNewPhase || newHitter != e.lastHitter;
    e.lastHitter = newHitter;

    final s = [for (final v in data['s'] as List<dynamic>) number(v)];
    final shuttle = e.shuttle;
    final gap = (shuttle.x + s[0]).abs() + (shuttle.y - s[1]).abs();
    // Small differences are eased in, so the flight looks smooth.
    final ease = snap || gap > 1.2 ? 1.0 : 0.4;
    shuttle
      ..x += (-s[0] - shuttle.x) * ease
      ..y += (s[1] - shuttle.y) * ease
      ..vx = -s[2]
      ..vy = s[3];

    final athletes = data['a'] as List<dynamic>;
    _applyAthlete(athletes[1] as List<dynamic>, e.left, isLocal: true);
    _applyAthlete(athletes[0] as List<dynamic>, e.right, isLocal: false);
  }

  static void _applyAthlete(
    List<dynamic> data,
    Athlete a, {
    required bool isLocal,
  }) {
    double at(int i) => (data[i] as num).toDouble();
    final gap = -at(0) - a.x;
    // The local player already moved on this phone, so correct them gently.
    a.x += gap.abs() > 1 ? gap : gap * (isLocal ? 0.12 : 0.5);
    if (!isLocal) a.vx = -at(1);
    a
      ..height = at(2)
      ..vy = at(3)
      ..energy = at(4)
      ..sinceHit = at(6)
      ..lastHitOverhead = data[7] as bool;
    // Older versions stop here.
    if (data.length > 8) a.stamina = at(8);
    final swing = data[5] as int?;
    if (swing == null) {
      a.swing = null;
    } else if (a.swing == null) {
      a.showSwing(ShotType.values[swing]);
    }
  }

  static List<Object?> encodeEvent(MatchEvent event) => switch (event) {
    SwingEvent(:final side) => ['w', side.index],
    JumpEvent(:final side) => ['j', side.index],
    NetEvent(:final y) => ['n', _round(y)],
    MatchOverEvent() => ['o'],
    PointEvent() => [
      'p',
      event.winner.index,
      event.reason.index,
      _round(event.x),
      event.rally,
    ],
    HitEvent() => [
      'h',
      event.side.index,
      event.shot.index,
      _round(event.x),
      _round(event.y),
      _round(event.quality),
      _round(event.speed),
      event.isServe,
      event.isSmash,
      event.isSuper,
      event.stroke?.index,
    ],
  };

  static MatchEvent decodeEvent(List<dynamic> d) {
    double number(int i) => (d[i] as num).toDouble();
    return switch (d[0]) {
      'w' => SwingEvent(_swap(d[1] as int)),
      'j' => JumpEvent(_swap(d[1] as int)),
      'n' => NetEvent(number(1)),
      'p' => PointEvent(
        winner: _swap(d[1] as int),
        reason: PointReason.values[d[2] as int],
        x: -number(3),
        rally: d[4] as int,
      ),
      'h' => HitEvent(
        side: _swap(d[1] as int),
        shot: ShotType.values[d[2] as int],
        x: -number(3),
        y: number(4),
        quality: number(5),
        speed: number(6),
        isServe: d[7] as bool,
        isSmash: d[8] as bool,
        isSuper: d[9] as bool,
        stroke: switch (d.elementAtOrNull(10)) {
          final int i => Stroke.values.elementAtOrNull(i),
          _ => null,
        },
      ),
      _ => const MatchOverEvent(),
    };
  }
}
