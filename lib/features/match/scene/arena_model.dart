import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/catalog.dart';
import '../domain/court.dart';
import 'solid.dart';

/// The colours of the light in an arena.
class ArenaLight {
  const ArenaLight({
    required this.color,
    required this.strength,
    required this.direction,
    required this.fill,
  });

  final Color color;
  final double strength;
  final (double, double, double) direction;

  /// Light that comes from all around, such as from the sky.
  final double fill;

  /// The light that a matt surface facing [normal] sends back, worked out like
  /// the 3D engine does it. Its surroundings are brighter above than below.
  Vector3 on(Vector3 normal) {
    final (x, y, z) = direction;
    final towardsLight = -Vector3(x, y, z).normalized();
    final direct = strength / math.pi * math.max(0.0, normal.dot(towardsLight));
    final around = fill * (0.6 + 0.32 * normal.y);
    final tint = Solid.linear(color);
    return Vector3(tint.x, tint.y, tint.z) * direct + Vector3.all(around);
  }

  static ArenaLight of(Arena arena) => switch (arena) {
    Arena.hall => const ArenaLight(
      color: Color(0xFFFFF6E8),
      strength: 2.4,
      direction: (-0.25, -1, 0.35),
      fill: 0.55,
    ),
    Arena.beach => const ArenaLight(
      color: Color(0xFFFFD9A0),
      strength: 2.9,
      direction: (0.75, -0.9, 0.45),
      fill: 0.6,
    ),
    Arena.city => const ArenaLight(
      color: Color(0xFFDDE6FF),
      strength: 2.2,
      direction: (0.3, -1, 0.4),
      fill: 0.4,
    ),
    Arena.village => const ArenaLight(
      color: Color(0xFFFFF1CE),
      strength: 3,
      direction: (-0.6, -1, 0.5),
      fill: 0.6,
    ),
    Arena.teaGarden => const ArenaLight(
      color: Color(0xFFFFEFC8),
      strength: 2.8,
      direction: (0.6, -1, 0.5),
      fill: 0.6,
    ),
    Arena.forest => const ArenaLight(
      color: Color(0xFFFFF0C9),
      strength: 2.5,
      direction: (-0.5, -1, 0.4),
      fill: 0.5,
    ),
    Arena.waterfall => const ArenaLight(
      color: Color(0xFFF4FBFF),
      strength: 2.6,
      direction: (0.4, -1, 0.5),
      fill: 0.6,
    ),
    Arena.snow => const ArenaLight(
      color: Color(0xFFFFF4E6),
      strength: 2.3,
      direction: (-0.6, -0.9, 0.5),
      fill: 0.6,
    ),
  };
}

/// Everything around the players, built from code. It never moves, apart from
/// the people watching.
class ArenaModel {
  /// Without a [material], the light is painted on. That is much faster, but
  /// leaves no room for real shadows.
  ArenaModel(this.arena, {Material? material})
    : _isPainted = material == null,
      _solid = material ?? UnlitMaterial() {
    _court();
    switch (arena) {
      case Arena.hall:
        _hall();
      case Arena.beach:
        _beach();
      case Arena.city:
        _city();
      case Arena.village:
        _village();
      case Arena.teaGarden:
        _teaGarden();
      case Arena.forest:
        _forest();
      case Arena.waterfall:
        _waterfall();
      case Arena.snow:
        _snow();
    }
    _finish();
  }

  static const double _halfWidth = 2.59;
  static const double _wide = 60;
  static const int _crowdGroups = 3;

  final Arena arena;
  final Material _solid;
  final bool _isPainted;
  final Node node = Node(name: 'arena');
  final math.Random _random = math.Random(4);
  final Solid _ground = Solid();
  final Solid _scenery = Solid();
  final Solid _glow = Solid();
  final List<Solid> _crowd = [for (var i = 0; i < _crowdGroups; i++) Solid()];
  final List<Node> _people = [];
  double _time = 0;

  double _between(double low, double high) =>
      low + (high - low) * _random.nextDouble();
  T _pick<T>(List<T> from) => from[_random.nextInt(from.length)];
  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  void _finish() {
    final glowing = UnlitMaterial()..doubleSided = true;
    if (_isPainted) {
      final light = ArenaLight.of(arena);
      for (final solid in [_ground, _scenery, ..._crowd]) {
        solid.bake(light.on);
      }
    }
    node
      ..add(_ground.node(_solid)..shadowCastingMode = ShadowCastingMode.off)
      ..add(_scenery.node(_solid)..shadowCastingMode = ShadowCastingMode.off)
      ..add(_glow.node(glowing)..shadowCastingMode = ShadowCastingMode.off);
    for (final group in _crowd) {
      if (group.isEmpty) continue;
      final people = group.node(_solid)
        ..shadowCastingMode = ShadowCastingMode.off;
      _people.add(people);
      node.add(people);
    }
  }

  /// People jump when [excitement] nears 1.
  void update(double dt, double excitement) {
    _time += dt;
    for (var i = 0; i < _people.length; i++) {
      final bounce = math.sin(_time * (7 + i) + i * 2).abs();
      _people[i].position = Vector3(0, bounce * 0.16 * excitement, 0);
    }
  }

  void _court() {
    final (outside, around, inside) = switch (arena) {
      Arena.hall => (0xFF9A6238, 0xFF14694F, 0xFF1F9E73),
      Arena.beach => (0xFFF0CD90, 0xFFE4B570, 0xFFEBC07A),
      Arena.city => (0xFF20244A, 0xFF27398F, 0xFF3A56C5),
      Arena.village => (0xFF7FA653, 0xFFB58650, 0xFFBE8D56),
      Arena.teaGarden => (0xFF6E9E45, 0xFFA9713F, 0xFFB97F4A),
      Arena.forest => (0xFF55713A, 0xFF7C6240, 0xFF8F7049),
      Arena.waterfall => (0xFF5C8F4C, 0xFF6F8088, 0xFF4F8F97),
      // Not quite white, or a white shuttle could not be seen.
      Arena.snow => (0xFFC3D8EA, 0xFF9CC0DC, 0xFF3478B2),
    };
    const l = Court.halfLength;
    // Pieces lie side by side, because overlapping ones would flicker.
    void ring(double x1, double z1, double x2, double z2, Color color) {
      _ground
        ..floor(-x2, x2, -z2, -z1, 0, color)
        ..floor(-x2, x2, z1, z2, 0, color)
        ..floor(-x2, -x1, -z1, z1, 0, color)
        ..floor(x1, x2, -z1, z1, 0, color);
    }

    ring(l + 1.6, _halfWidth + 1.4, _wide, _wide, Color(outside));
    ring(l, _halfWidth, l + 1.6, _halfWidth + 1.4, Color(around));
    _ground.floor(-l, l, -_halfWidth, _halfWidth, 0, Color(inside));

    const line = 0.04;
    const white = Color(0xFFFFFFFF);
    void mark(double x1, double x2, double z1, double z2) =>
        _ground.floor(x1, x2, z1, z2, 0.006, white);
    const service = 1.98;
    for (final side in const [-1.0, 1.0]) {
      final edge = side * (_halfWidth - line / 2);
      mark(-l, l, edge - line / 2, edge + line / 2);
      for (final x in [side * (l - line / 2), side * service]) {
        mark(x - line / 2, x + line / 2, -_halfWidth + line, _halfWidth - line);
      }
      mark(
        side > 0 ? service + line / 2 : -l + line,
        side > 0 ? l - line : -service - line / 2,
        -line / 2,
        line / 2,
      );
    }
  }

  /// A tall picture far behind everything, fading from [low] up to [high].
  void _sky(List<Color> bands, {double distance = 70, double top = 46}) {
    const wide = 130.0;
    for (var i = 0; i + 1 < bands.length; i++) {
      final low = -6 + (top + 6) * i / (bands.length - 1);
      final high = -6 + (top + 6) * (i + 1) / (bands.length - 1);
      _glow.sheet(
        [
          Vector3(-wide, low, distance),
          Vector3(-wide, high, distance),
          Vector3(wide, high, distance),
          Vector3(wide, low, distance),
        ],
        [bands[i], bands[i + 1], bands[i + 1], bands[i]],
      );
    }
  }

  /// Someone [isFar] away is made of fewer pieces on slow phones.
  void _person(Vector3 feet, {bool isSeated = false, bool isFar = false}) {
    final isSimple = isFar && _isPainted;
    const shirts = [
      Color(0xFFD9534F),
      Color(0xFF3F7FD0),
      Color(0xFFF0C04A),
      Color(0xFFE9EDF2),
      Color(0xFF48A56A),
      Color(0xFF7A5BB5),
      Color(0xFF333B4B),
      Color(0xFFE88A45),
    ];
    const skins = [
      Color(0xFFE8B088),
      Color(0xFFC98B5E),
      Color(0xFF9A6240),
      Color(0xFFF2C9A5),
    ];
    const hairs = [Color(0xFF241A16), Color(0xFF4A3020), Color(0xFF15151C)];
    final group = _pick(_crowd);
    final base = isSeated ? 0.0 : 0.62;
    final at = Matrix4.translation(feet)..rotateY(_between(-0.4, 0.4));
    final shirt = _mix(_pick(shirts), const Color(0xFF1A2230), 0.12);
    if (!isSeated) {
      group.loft(
        const [Slice(0, 0.09, 0.1), Slice(0.66, 0.13, 0.14)],
        const Color(0xFF2B3446),
        at: at,
        sides: 6,
      );
    }
    group
      ..loft(
        [
          Slice(base, 0.17, 0.13),
          Slice(base + 0.42, 0.21, 0.12),
          Slice(base + 0.54, 0.09, 0.08),
        ],
        shirt,
        at: at,
        sides: isSimple ? 5 : 7,
        // The head hides the hole at the top.
        isClosed: !isSimple,
      )
      ..ball(
        Vector3(0, base + 0.67, 0),
        Vector3(0.1, 0.125, 0.11),
        _pick(skins),
        at: at,
        sides: isSimple ? 5 : 7,
        rows: isSimple ? 3 : 5,
      )
      ..ball(
        Vector3(0, base + 0.715, 0.025),
        Vector3(0.112, 0.105, 0.112),
        _pick(hairs),
        at: at,
        sides: isSimple ? 5 : 7,
        rows: isSimple ? 2 : 4,
      );
  }

  void _hall() {
    const wall = Color(0xFF1C2B45);
    const back = 21.0;
    _glow.sheet(
      [
        Vector3(-40, 0, back),
        Vector3(-40, 16, back),
        Vector3(40, 16, back),
        Vector3(40, 0, back),
      ],
      const [
        Color(0xFF1A2740),
        Color(0xFF0B1322),
        Color(0xFF0B1322),
        Color(0xFF1A2740),
      ],
    );
    // Rows of seats that rise towards the back wall.
    for (var row = 0; row < 8; row++) {
      final z = 8.6 + row * 1.15;
      final y = 0.9 + row * 0.62;
      _scenery.box(
        Vector3(-24, 0, z),
        Vector3(24, y, z + 1.15),
        row.isEven ? const Color(0xFF263A5E) : const Color(0xFF2C4269),
      );
      for (var x = -15.0; x < 15; x += 0.72) {
        if (_random.nextDouble() < 0.16) continue;
        _person(
          Vector3(x + _between(-0.07, 0.07), y, z + 0.55),
          isSeated: true,
          isFar: row >= 2,
        );
      }
    }
    // Advertising boards along the court.
    const boards = [
      Color(0xFF0E6FD6),
      Color(0xFFD63C4A),
      Color(0xFF0FA37F),
      Color(0xFFE3A21A),
    ];
    for (var i = -6; i < 6; i++) {
      final color = boards[i % boards.length];
      final x = i * 2.6;
      _scenery.box(
        Vector3(x + 0.02, 0, 5.4),
        Vector3(x + 2.58, 0.72, 5.5),
        color,
      );
      _glow
        ..box(
          Vector3(x + 0.35, 0.29, 5.385),
          Vector3(x + 1.7, 0.43, 5.395),
          const Color(0xFFFFFFFF),
        )
        ..box(
          Vector3(x + 1.9, 0.22, 5.385),
          Vector3(x + 2.2, 0.5, 5.395),
          _mix(color, const Color(0xFFFFFFFF), 0.6),
        );
    }
    // Lamps hanging from the roof.
    for (var x = -15.0; x <= 15; x += 5) {
      _glow.box(
        Vector3(x - 1.1, 9.4, 14),
        Vector3(x + 1.1, 9.55, 14.7),
        const Color(0xFFFFFFFF),
      );
      _scenery.box(
        Vector3(x - 1.2, 9.55, 13.9),
        Vector3(x + 1.2, 9.75, 14.8),
        wall,
      );
    }
    _umpire();
  }

  void _umpire() {
    const metal = Color(0xFF8FA0B5);
    const z = 4.2;
    for (final x in const [-0.32, 0.32]) {
      for (final deep in const [-0.3, 0.3]) {
        _scenery.cord(
          [Vector3(x * 1.3, 0, z + deep * 1.3), Vector3(x, 1.5, z + deep)],
          0.025,
          metal,
        );
      }
    }
    _scenery
      ..box(Vector3(-0.38, 1.5, z - 0.32), Vector3(0.38, 1.57, z + 0.34), metal)
      ..box(
        Vector3(-0.38, 1.57, z + 0.28),
        Vector3(0.38, 2.15, z + 0.34),
        const Color(0xFF2C4269),
      );
    _person(Vector3(0, 1.57, z + 0.05), isSeated: true);
  }

  void _beach() {
    _sky(const [
      Color(0xFFFFC27A),
      Color(0xFFFFB071),
      Color(0xFFF58A72),
      Color(0xFFB56A93),
      Color(0xFF6A5AA3),
    ]);
    _glow
      ..loft(
        const [Slice(0, 4.2, 4.2), Slice(0.05, 4.1, 4.1)],
        const Color(0xFFFFF1C4),
        at: Matrix4.translation(Vector3(-13, 7.5, 69))..rotateX(-math.pi / 2),
        sides: 32,
      )
      ..sheet(
        [
          Vector3(-130, 0.03, 17),
          Vector3(-130, 1.6, 68),
          Vector3(130, 1.6, 68),
          Vector3(130, 0.03, 17),
        ],
        const [
          Color(0xFF2FA6B4),
          Color(0xFFF2A878),
          Color(0xFFD98A85),
          Color(0xFF2B8FA8),
        ],
      )
      ..sheet([
        Vector3(-130, 0.045, 16.4),
        Vector3(-130, 0.045, 17.3),
        Vector3(130, 0.045, 17.3),
        Vector3(130, 0.045, 16.4),
      ], List.filled(4, const Color(0xFFFFF6EA)));
    for (final (x, wide, tall) in const [
      (28.0, 16.0, 5.0),
      (42.0, 12.0, 3.6),
      (-46.0, 15.0, 4.0),
    ]) {
      _scenery.ball(
        Vector3(x, 0.8, 62),
        Vector3(wide, tall, 3),
        const Color(0xFF6B5A83),
        sides: 16,
      );
    }
    for (final (x, z, tall, lean) in const [
      (-9.5, 9.0, 6.2, 1.5),
      (-12.5, 12.0, 7.4, 0.9),
      (10.0, 9.5, 6.6, -1.4),
      (13.5, 12.5, 7.6, -0.8),
      (-19.0, 13.0, 6.8, 1.2),
      (19.5, 13.0, 6.4, -1.3),
    ]) {
      _palm(x, z, tall, lean);
    }
    const parasols = [Color(0xFFE8574F), Color(0xFF2FA7C7), Color(0xFFF3B93C)];
    for (var i = 0; i < 5; i++) {
      final x = -6.4 + i * 3.2;
      _parasol(x, 8.6 + (i % 2) * 1.1, parasols[i % parasols.length]);
      _person(Vector3(x + 1.1, 0, 8.3), isSeated: true);
      if (i.isEven) _person(Vector3(x - 1, 0, 8.9));
    }
  }

  void _palm(double x, double z, double tall, double lean) {
    final top = Vector3(x + lean, tall, z);
    _scenery.cord(
      [
        for (var i = 0; i <= 7; i++)
          Vector3(x + lean * (i / 7) * (i / 7), tall * i / 7, z),
      ],
      0.2,
      const Color(0xFF8C6239),
      endRadius: 0.11,
      sides: 8,
    );
    for (var i = 0; i < 9; i++) {
      final around = i / 9 * math.pi * 2 + x;
      final out = Vector3(math.cos(around), 0, math.sin(around));
      final wide = Vector3(-out.z, 0, out.x) * 0.3;
      final green = _mix(
        const Color(0xFF2F8F4E),
        const Color(0xFF7DB84A),
        _random.nextDouble(),
      );
      var before = top;
      for (var part = 1; part <= 4; part++) {
        final t = part / 4;
        final next =
            top + out * (2.5 * t) + Vector3(0, 0.7 * t - 1.9 * t * t, 0);
        final from = wide * (part == 1 ? 0.35 : 1.15 - (part - 1) / 4);
        final to = wide * (1.15 - t);
        // Drawn from both sides, as leaves are seen from below too.
        for (final flip in const [1.0, -1.0]) {
          _scenery.sheet([
            before - from * flip,
            next - to * flip,
            next + to * flip,
            before + from * flip,
          ], List.filled(4, green));
        }
        before = next;
      }
    }
    for (var i = 0; i < 3; i++) {
      _scenery.ball(
        top + Vector3(math.cos(i * 2.1) * 0.2, -0.18, math.sin(i * 2.1) * 0.2),
        Vector3.all(0.14),
        const Color(0xFF6B4526),
        sides: 8,
        rows: 5,
      );
    }
  }

  void _parasol(double x, double z, Color color) {
    _scenery
      ..cord(
        [Vector3(x, 0, z), Vector3(x + 0.1, 2.3, z)],
        0.035,
        const Color(0xFFF1F1EC),
      )
      ..loft(
        const [
          Slice.round(1.85, 1.25),
          Slice.round(2.12, 0.85),
          Slice.round(2.36, 0.05),
        ],
        color,
        at: Matrix4.translation(Vector3(x + 0.1, 0, z)),
        sides: 10,
      );
  }

  void _city() {
    _sky(const [
      Color(0xFF7A3F8C),
      Color(0xFF47307A),
      Color(0xFF1F2152),
      Color(0xFF0D1130),
      Color(0xFF080A1E),
    ]);
    const windows = [
      Color(0xFFFFD98A),
      Color(0xFF8AD8FF),
      Color(0xFFFF9BD2),
      Color(0xFFFFF3CF),
    ];
    for (var layer = 0; layer < 2; layer++) {
      final z = 42.0 - layer * 14;
      for (var x = -48.0; x < 48;) {
        final wide = _between(3, 5.6);
        final tall = _between(6, 17) * (layer == 0 ? 1.25 : 0.72);
        _scenery.box(
          Vector3(x, -4, z),
          Vector3(x + wide - 0.4, tall, z + 5),
          layer == 0 ? const Color(0xFF252B5C) : const Color(0xFF1A1F47),
        );
        for (var y = 0.6; y < tall - 0.8; y += 0.95) {
          for (var w = x + 0.4; w < x + wide - 1; w += 0.8) {
            if (_random.nextDouble() < 0.52) continue;
            _glow.box(
              Vector3(w, y, z - 0.04),
              Vector3(w + 0.42, y + 0.5, z - 0.02),
              _mix(_pick(windows), const Color(0xFF1A1F47), _between(0, 0.5)),
            );
          }
        }
        x += wide;
      }
    }
    // A fence and strings of lamps around the rooftop.
    const fence = 7.6;
    for (var x = -21.0; x <= 21; x += 3) {
      _scenery.cord(
        [Vector3(x, 0, fence), Vector3(x, 3.3, fence)],
        0.05,
        const Color(0xFF59639A),
      );
    }
    for (final y in const [0.7, 1.4, 2.1]) {
      _scenery.cord(
        [Vector3(-21, y, fence), Vector3(21, y, fence)],
        0.02,
        const Color(0xFF59639A),
      );
    }
    for (var x = -21.0; x < 21; x += 0.6) {
      final t = (x + 21) % 6 / 6;
      _glow.ball(
        Vector3(x, 3.25 - math.sin(t * math.pi) * 0.7, fence),
        Vector3.all(0.07),
        _mix(const Color(0xFFFFD27A), const Color(0xFFFFFFFF), 0.3),
        sides: 6,
        rows: 4,
      );
    }
    for (final (x, color) in const [
      (-9.0, Color(0xFFFF4FB0)),
      (0.0, Color(0xFF35D0FF)),
      (9.0, Color(0xFFFFC53D)),
    ]) {
      _glow.cord(
        [
          Vector3(x - 1.8, 4, 12),
          Vector3(x - 1.8, 5.4, 12),
          Vector3(x + 1.8, 5.4, 12),
          Vector3(x + 1.8, 4, 12),
        ],
        0.07,
        color,
        isLoop: true,
      );
    }
    for (var x = -10.0; x <= 10; x += 0.95) {
      if (_random.nextDouble() < 0.3) continue;
      _person(Vector3(x, 0, 6.7 + _between(-0.2, 0.3)));
    }
  }

  void _village() {
    _sky(const [
      Color(0xFFE9F6FF),
      Color(0xFFBFE4FB),
      Color(0xFF8CCBF3),
      Color(0xFF5FAEE8),
    ]);
    for (final (x, wide, tall, z, color) in const [
      (-30.0, 26.0, 9.0, 60.0, Color(0xFF8DBB9A)),
      (16.0, 32.0, 11.0, 63.0, Color(0xFF9CC4A8)),
      (44.0, 22.0, 8.0, 58.0, Color(0xFF7FB08A)),
      (-6.0, 24.0, 5.0, 46.0, Color(0xFF6FA35F)),
    ]) {
      _scenery.ball(Vector3(x, 0, z), Vector3(wide, tall, 6), color, sides: 20);
    }
    for (final (x, z, wall) in const [
      (-10.5, 14.0, Color(0xFFD9A066)),
      (2.0, 16.5, Color(0xFFE6C08A)),
      (12.5, 13.5, Color(0xFFC98C58)),
    ]) {
      _hut(x, z, wall);
    }
    for (final (x, z, size) in const [
      (-16.5, 13.0, 1.3),
      (-5.0, 18.0, 1.5),
      (7.0, 18.5, 1.4),
      (18.5, 14.0, 1.35),
      (-23.0, 17.0, 1.6),
      (25.0, 18.0, 1.6),
    ]) {
      _tree(x, z, size);
    }
    for (var x = -18.0; x < 18; x += 1.5) {
      _scenery
        ..cord(
          [Vector3(x, 0, 8.6), Vector3(x, 1, 8.6)],
          0.05,
          const Color(0xFF8A6038),
          sides: 5,
        )
        ..cord(
          [Vector3(x, 0.75, 8.6), Vector3(x + 1.5, 0.72, 8.6)],
          0.035,
          const Color(0xFFA2744A),
          sides: 5,
        );
    }
    for (var x = -8.5; x <= 8.5; x += 1.05) {
      if (_random.nextDouble() < 0.35) continue;
      _person(
        Vector3(x, 0, 6.6 + _between(-0.3, 0.5)),
        isSeated: _random.nextBool(),
      );
    }
  }

  void _hut(double x, double z, Color wall) {
    const wide = 2.4;
    const deep = 1.8;
    const high = 2.4;
    const thatch = Color(0xFF9A6B34);
    _scenery
      ..box(
        Vector3(x - wide, 0, z - deep),
        Vector3(x + wide, high, z + deep),
        wall,
      )
      ..box(
        Vector3(x - 0.45, 0, z - deep - 0.03),
        Vector3(x + 0.45, 1.75, z - deep),
        const Color(0xFF5B3A20),
      )
      ..box(
        Vector3(x + 1.05, 1, z - deep - 0.03),
        Vector3(x + 1.75, 1.6, z - deep),
        const Color(0xFF3D5A66),
      );
    final ridge = [
      Vector3(x - wide - 0.4, high + 1.5, z),
      Vector3(x + wide + 0.4, high + 1.5, z),
    ];
    for (final side in const [-1.0, 1.0]) {
      final eave = z + side * (deep + 0.55);
      final corners = [
        Vector3(x - wide - 0.55, high - 0.2, eave),
        ridge[0],
        ridge[1],
        Vector3(x + wide + 0.55, high - 0.2, eave),
      ];
      _scenery.sheet(
        side < 0 ? corners : corners.reversed.toList(),
        List.filled(4, thatch),
      );
    }
  }

  void _tree(double x, double z, double size) {
    _scenery.cord(
      [Vector3(x, 0, z), Vector3(x + 0.1, 2.4 * size, z)],
      0.22 * size,
      const Color(0xFF7A5330),
      endRadius: 0.13 * size,
      sides: 8,
    );
    for (var i = 0; i < 6; i++) {
      final around = i / 6 * math.pi * 2;
      final out = i == 0 ? 0.0 : 0.95 * size;
      _scenery.ball(
        Vector3(
          x + math.cos(around) * out,
          (i == 0 ? 3.7 : 2.9 + (i % 2) * 0.45) * size,
          z + math.sin(around) * out * 0.7,
        ),
        Vector3(1.05, 0.9, 1) * size,
        _mix(
          const Color(0xFF3E8A3F),
          const Color(0xFF7DB548),
          _random.nextDouble(),
        ),
        sides: 10,
        rows: 6,
      );
    }
  }

  /// Spectators in a loose line behind the court.
  void _onlookers({double gap = 1.3, double missing = 0.4}) {
    for (var x = -8.5; x <= 8.5; x += gap) {
      if (_random.nextDouble() < missing) continue;
      _person(Vector3(x, 0, 6.8 + _between(-0.3, 0.4)));
    }
  }

  void _teaGarden() {
    _sky(const [
      Color(0xFFFFF3D6),
      Color(0xFFD8EFE6),
      Color(0xFF9FD3EA),
      Color(0xFF6BB2DF),
    ]);
    for (final (x, wide, tall, color) in const [
      (-34.0, 30.0, 14.0, Color(0xFF8FBFA6)),
      (8.0, 34.0, 17.0, Color(0xFF9DCAB4)),
      (46.0, 26.0, 13.0, Color(0xFF86B79A)),
    ]) {
      _scenery.ball(
        Vector3(x, 0, 62),
        Vector3(wide, tall, 6),
        color,
        sides: 20,
      );
    }
    // Terraces that climb the hill, each with a clipped row of tea.
    for (var row = 0; row < 11; row++) {
      final z = 10.5 + row * 2.1;
      final y = 0.15 + row * 0.62;
      _scenery.box(
        Vector3(-48, -0.5, z),
        Vector3(48, y, z + 2.1),
        row.isEven ? const Color(0xFF8A6A3C) : const Color(0xFF7F6238),
      );
      final green = _mix(
        const Color(0xFF3F8F3A),
        const Color(0xFF86BE4E),
        row / 10,
      );
      for (var x = -46.0; x < 46; x += 2.3) {
        _scenery.ball(
          Vector3(x + (row.isEven ? 0 : 1.1), y + 0.2, z + 0.9),
          Vector3(1.2, 0.62, 0.75),
          _mix(green, const Color(0xFF2F7A35), _between(0, 0.35)),
          sides: 8,
          rows: 4,
        );
      }
    }
    for (final (x, z, size) in const [
      (-15.0, 14.5, 1.3),
      (-6.5, 21.0, 1.2),
      (5.5, 18.5, 1.25),
      (14.5, 14.0, 1.35),
      (24.0, 20.0, 1.4),
      (-25.0, 19.0, 1.4),
    ]) {
      _tree(x, z, size);
    }
    _onlookers();
  }

  void _pine(double x, double z, double size, {bool isSnowy = false}) {
    final green = _mix(
      const Color(0xFF1F5B3A),
      const Color(0xFF3F8450),
      _random.nextDouble(),
    );
    final at = Matrix4.translation(Vector3(x, 0, z));
    _scenery.loft(
      [Slice.round(0, 0.2 * size), Slice.round(1.4 * size, 0.15 * size)],
      const Color(0xFF6A4A30),
      at: at,
      sides: 7,
    );
    for (var i = 0; i < 4; i++) {
      final low = (0.9 + i * 1.05) * size;
      final wide = (1.45 - i * 0.31) * size;
      final high = low + 1.7 * size;
      _scenery.loft(
        [Slice.round(low, wide), Slice.round(high, 0.03)],
        _mix(green, const Color(0xFF7FB55F), i * 0.07),
        at: at,
        sides: 9,
      );
      if (!isSnowy) continue;
      // Lies on the upper part of each layer.
      _scenery.loft(
        [
          Slice.round(low + 0.62 * size, wide * 0.68),
          Slice.round(high + 0.06, 0.03),
        ],
        const Color(0xFFF7FBFF),
        at: at,
        sides: 9,
      );
    }
  }

  void _rock(double x, double z, double size, [Color? color]) => _scenery.ball(
    Vector3(x, 0.15 * size, z),
    Vector3(size, 0.7 * size, 0.8 * size),
    color ??
        _mix(
          const Color(0xFF7D8583),
          const Color(0xFF5F6867),
          _random.nextDouble(),
        ),
    sides: 7,
    rows: 4,
  );

  void _forest() {
    _sky(const [
      Color(0xFFFFF0C2),
      Color(0xFFCFE8C6),
      Color(0xFF93CBBE),
      Color(0xFF5FA6B5),
    ]);
    for (final (x, wide, tall) in const [
      (-28.0, 30.0, 12.0),
      (14.0, 34.0, 14.0),
      (48.0, 24.0, 11.0),
    ]) {
      _scenery.ball(
        Vector3(x, 0, 62),
        Vector3(wide, tall, 5),
        const Color(0xFF6FA08A),
        sides: 18,
      );
    }
    for (final (z, gap, size) in const [
      (34.0, 3.4, 2.4),
      (24.0, 3.8, 1.9),
      (15.5, 4.6, 1.45),
    ]) {
      for (var x = -40.0; x < 40; x += gap) {
        _pine(
          x + _between(-1, 1),
          z + _between(-2, 2),
          size * _between(0.8, 1.2),
        );
      }
    }
    for (final (x, z, size) in const [
      (-12.0, 10.0, 0.8),
      (-4.2, 11.0, 0.55),
      (6.5, 10.5, 0.7),
      (13.5, 9.8, 0.9),
    ]) {
      _rock(x, z, size);
    }
    // Fallen trunks to sit on.
    for (final x in const [-6.5, 0.2, 6.8]) {
      _scenery.cord(
        [Vector3(x - 1.9, 0.26, 7.4), Vector3(x + 1.9, 0.26, 7.5)],
        0.26,
        const Color(0xFF7A5535),
        sides: 8,
      );
      for (var i = -1; i <= 1; i++) {
        if (_random.nextDouble() < 0.2) continue;
        _person(Vector3(x + i * 1.1, 0.5, 7.4), isSeated: true);
      }
    }
    for (var i = 0; i < 16; i++) {
      final x = _between(-16, 16);
      final z = _between(8.6, 11.5);
      _scenery
        ..loft(
          const [Slice.round(0, 0.05), Slice.round(0.2, 0.04)],
          const Color(0xFFF3EAD7),
          at: Matrix4.translation(Vector3(x, 0, z)),
          sides: 6,
        )
        ..ball(
          Vector3(x, 0.22, z),
          Vector3(0.15, 0.09, 0.15),
          const Color(0xFFD64B3C),
          sides: 8,
          rows: 4,
        );
    }
  }

  void _waterfall() {
    _sky(const [
      Color(0xFFE6F7F4),
      Color(0xFFB4E2EC),
      Color(0xFF7CC4E6),
      Color(0xFF55A6DA),
    ]);
    // Cliffs on both sides of the water, stacked from rough blocks.
    for (var x = -46.0; x < 46; x += 3.1) {
      final isGap = x.abs() < 3.2;
      final tall = isGap ? 11.0 : 12.5 + _between(-1.6, 2.6);
      final z = isGap ? 24.6 : 23.4 + _between(-0.8, 0.9);
      _scenery
        ..box(
          Vector3(x, -1, z),
          Vector3(x + 3.2, tall, z + 6),
          _mix(
            const Color(0xFF6D7672),
            const Color(0xFF4E5856),
            _random.nextDouble(),
          ),
        )
        ..ball(
          Vector3(x + 1.6, tall, z + 2.2),
          Vector3(2.2, 0.9, 2.6),
          _mix(
            const Color(0xFF3E8A3F),
            const Color(0xFF6CAF4A),
            _random.nextDouble(),
          ),
          sides: 9,
          rows: 4,
        );
    }
    void water(double left, double right, double z, Color low, Color high) =>
        _glow.sheet(
          [
            Vector3(left, 0.1, z),
            Vector3(left, 11.6, z + 0.4),
            Vector3(right, 11.6, z + 0.4),
            Vector3(right, 0.1, z),
          ],
          [low, high, high, low],
        );
    water(-3.4, 3.4, 22.4, const Color(0xFFE9FAFF), const Color(0xFF8FD3EC));
    for (var i = 0; i < 15; i++) {
      final x = _between(-3.2, 3);
      water(
        x,
        x + _between(0.08, 0.3),
        22.34 - i * 0.005,
        const Color(0xFFFFFFFF),
        _mix(const Color(0xFFBDE8F6), const Color(0xFFFFFFFF), _between(0, 1)),
      );
    }
    // The pool, with foam where the water lands.
    _glow.sheet(
      [
        Vector3(-15, 0.04, 11.5),
        Vector3(-11, 0.05, 23),
        Vector3(11, 0.05, 23),
        Vector3(15, 0.04, 11.5),
      ],
      const [
        Color(0xFF2E93A8),
        Color(0xFF7FD0DD),
        Color(0xFF7FD0DD),
        Color(0xFF2E93A8),
      ],
    );
    for (var i = 0; i < 18; i++) {
      _glow.ball(
        Vector3(_between(-4, 4), 0.15, _between(20.9, 22)),
        Vector3(_between(0.4, 0.9), _between(0.2, 0.6), 0.4),
        const Color(0xFFF3FCFF),
        sides: 8,
        rows: 4,
      );
    }
    for (var x = -15.0; x <= 15; x += 2.1) {
      _rock(x + _between(-0.5, 0.5), 11.3 + _between(-0.3, 0.3), 0.75);
    }
    for (final (x, z, tall, lean) in const [
      (-13.5, 10.5, 6.2, 1.3),
      (-18.5, 13.5, 7.2, 1.0),
      (13.0, 10.5, 6.4, -1.2),
      (18.5, 13.5, 7.4, -0.9),
    ]) {
      _palm(x, z, tall, lean);
    }
    for (final (x, z, size) in const [
      (-24.0, 16.0, 1.6),
      (24.0, 16.0, 1.6),
      (-15.5, 18.0, 1.3),
      (15.5, 18.0, 1.3),
    ]) {
      _tree(x, z, size);
    }
    _onlookers(missing: 0.5);
  }

  void _snow() {
    _sky(const [
      Color(0xFFFFE9D6),
      Color(0xFFDDEBF8),
      Color(0xFF9CC8EC),
      Color(0xFF5B9BD6),
    ]);
    for (final (x, z, wide, tall) in const [
      (-40.0, 60.0, 20.0, 22.0),
      (-16.0, 63.0, 22.0, 30.0),
      (10.0, 60.0, 19.0, 24.0),
      (33.0, 63.0, 23.0, 32.0),
      (56.0, 60.0, 18.0, 21.0),
    ]) {
      const snowLine = 0.52;
      final at = Matrix4.translation(Vector3(x, 0, z));
      _scenery
        ..loft(
          [
            Slice(-2, wide, 5),
            Slice(tall * snowLine, wide * 0.5, 2.6),
            Slice(tall, 0.1, 0.1),
          ],
          const Color(0xFF7890AE),
          at: at,
          sides: 9,
        )
        ..loft(
          [
            Slice(tall * snowLine, wide * 0.53, 2.9),
            Slice(tall * 1.01, 0.1, 0.1),
          ],
          const Color(0xFFFAFDFF),
          at: at,
          sides: 9,
        );
    }
    for (final (x, wide, tall) in const [
      (-24.0, 28.0, 6.0),
      (20.0, 32.0, 7.0),
    ]) {
      _scenery.ball(
        Vector3(x, 0, 46),
        Vector3(wide, tall, 6),
        const Color(0xFFDCE9F5),
        sides: 20,
      );
    }
    for (final (z, gap, size) in const [(27.0, 5.0, 1.8), (15.0, 5.4, 1.35)]) {
      for (var x = -36.0; x < 36; x += gap) {
        _pine(
          x + _between(-1.2, 1.2),
          z + _between(-2, 2),
          size * _between(0.8, 1.15),
          isSnowy: true,
        );
      }
    }
    for (var x = -14.0; x <= 14; x += 3.4) {
      _rock(x + _between(-0.6, 0.6), 9.6, 1.1, const Color(0xFFF1F7FD));
    }
    _snowman(-5.2, 8.2);
    _snowman(7.6, 8.5);
    _onlookers(gap: 1.5);
  }

  void _snowman(double x, double z) {
    const white = Color(0xFFFAFDFF);
    const coal = Color(0xFF20242C);
    for (final (y, size) in const [(0.42, 0.5), (1.12, 0.37), (1.65, 0.26)]) {
      _scenery.ball(Vector3(x, y, z), Vector3.all(size), white, sides: 12);
    }
    for (final eye in const [-0.09, 0.09]) {
      _scenery.ball(
        Vector3(x + eye, 1.72, z - 0.23),
        Vector3.all(0.035),
        coal,
        sides: 6,
        rows: 4,
      );
    }
    _scenery
      ..cord(
        [Vector3(x, 1.64, z - 0.22), Vector3(x + 0.05, 1.62, z - 0.55)],
        0.05,
        const Color(0xFFF08A2C),
        endRadius: 0.01,
      )
      ..loft(
        const [
          Slice.round(1.84, 0.33),
          Slice.round(1.88, 0.33),
          Slice.round(1.89, 0.2),
          Slice.round(2.2, 0.19),
        ],
        coal,
        at: Matrix4.translation(Vector3(x, 0, z)),
        sides: 10,
      );
  }
}
