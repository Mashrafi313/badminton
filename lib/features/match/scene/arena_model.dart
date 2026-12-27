import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../../core/catalog.dart';
import '../../../core/graphics_quality.dart';
import '../domain/court.dart';
import 'arena_light.dart';
import 'nature.dart';
import 'solid.dart';

/// Everything around the players, built from code. Its light is painted on
/// once, so that only the court has to work out real shadows.
class ArenaModel {
  ArenaModel(this.arena, this.profile, {required Material floor})
    : _light = ArenaLight.of(arena),
      _nature = Nature(ArenaLight.of(arena), profile) {
    switch (arena) {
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
    _court();
    _finish(floor);
  }

  static const double _halfWidth = 2.59;

  /// Where the grass starts.
  static const double _edgeX = Court.halfLength + 1.6;
  static const double _edgeZ = _halfWidth + 1.4;

  /// Metres in each strip of scenery. A strip out of the picture costs nothing.
  static const double _strip = 9;

  /// How far a treetop of one metre high moves in the wind.
  static const double _wind = 0.011;
  static const double _snowRoom = 9;

  final Arena arena;
  final GraphicsProfile profile;
  final ArenaLight _light;
  final Node node = Node(name: 'arena');
  final Node _swaying = Node(name: 'leaves');
  final Node _clouds = Node(name: 'clouds');
  final Node _people = Node(name: 'people');
  final Node _birds = Node(name: 'birds');
  final Node _snowfall = Node(name: 'snowfall');
  double _time = 0;

  /// Only needed while building.
  Nature? _nature;
  final Solid _ground = Solid();
  final Solid _watchers = Solid();

  Nature get _grow => _nature!;
  Solid get _scenery => _grow.scenery;
  Solid get _glow => _grow.glow;

  void _finish(Material floor) {
    final nature = _grow;
    final painted = UnlitMaterial();
    final shining = UnlitMaterial()..doubleSided = true;
    if (!profile.hasRealShadows) _ground.bake(_light.on);
    for (final solid in [_scenery, nature.crowns, _watchers]) {
      solid.bake(_light.on);
    }
    nature.crowns.absorb(nature.blades);
    for (final solid in [_scenery, nature.crowns]) {
      solid.haze(_light.air, near: 14, far: 66, most: 0.5);
    }

    void add(Node to, Solid solid, Material paint, {bool isCut = false}) {
      if (solid.isEmpty) return;
      for (final part in isCut ? solid.strips(_strip) : [solid]) {
        to.add(part.node(paint)..shadowCastingMode = ShadowCastingMode.off);
      }
    }

    add(node, _ground, profile.hasRealShadows ? floor : painted);
    add(node, _scenery, painted, isCut: true);
    add(node, _glow, shining);
    add(_swaying, nature.crowns, painted, isCut: true);
    add(_clouds, nature.clouds, painted);
    add(_people, _watchers, painted);
    add(_birds, _flock(), shining);
    if (arena == Arena.snow) add(_snowfall, _flakes(), shining);
    node.addAll([_swaying, _clouds, _people, _birds, _snowfall]);
    _nature = null;
  }

  /// People jump when [excitement] nears 1.
  void update(double dt, double excitement) {
    _time += dt;
    final bounce = math.sin(_time * 7).abs();
    _people.position = Vector3(0, bounce * 0.16 * excitement, 0);

    // Leans everything over, more the higher it is. That moves every leaf for
    // the price of one.
    final gust = math.sin(_time * 1.3) * 0.7 + math.sin(_time * 2.9 + 1) * 0.3;
    _swaying.localTransform = Matrix4.identity()..setEntry(0, 1, gust * _wind);

    _clouds.position = Vector3(math.sin(_time * 0.012) * 9, 0, 0);
    final across = (_time * 1.9 + 34) % 90 - 45;
    _birds.localTransform = Matrix4.translation(
      Vector3(across, 8.2 + math.sin(_time * 0.6), 52),
    )..scaleByVector3(Vector3(1, math.sin(_time * 9) * 0.8, 1));
    if (arena == Arena.snow) {
      _snowfall.position = Vector3(
        math.sin(_time * 0.5) * 0.5,
        -(_time * 0.8) % _snowRoom - _snowRoom,
        0,
      );
    }
  }

  Solid _flock() {
    final flock = Solid();
    if (arena == Arena.snow || profile == GraphicsProfile.low) return flock;
    final ink = Solid.linear(const Color(0xFF3C4A57));
    for (final (x, z, size) in const [
      (0.0, 0.0, 0.55),
      (-1.7, 1.0, 0.5),
      (-3.2, 2.2, 0.5),
      (-1.9, -2.0, 0.45),
      (-4.8, 3.0, 0.42),
    ]) {
      for (final side in const [-1.0, 1.0]) {
        flock.blade(
          Vector3(x - 0.12 * size, 0, z),
          Vector3(x + side * size, 0.5 * size, z),
          Vector3(x + 0.12 * size, 0, z),
          ink,
          ink,
        );
      }
    }
    return flock;
  }

  /// Two layers of the same flakes, so that they can fall for ever.
  Solid _flakes() {
    final flakes = Solid();
    final random = math.Random(9);
    final white = Solid.linear(const Color(0xFFFFFFFF));
    for (var i = 0; i < 260 * profile.nature; i++) {
      // Behind the court, where they can't be taken for the shuttle.
      final z = 4.5 + random.nextDouble() * 14;
      final x = (random.nextDouble() * 2 - 1) * (9 + z);
      final y = random.nextDouble() * _snowRoom;
      final r = 0.025 + random.nextDouble() * 0.03;
      for (final layer in const [1, 2]) {
        final at = Vector3(x, y + layer * _snowRoom, z);
        flakes
          ..blade(
            at - Vector3(r, 0, 0),
            at + Vector3(0, r, 0),
            at + Vector3(r, 0, 0),
            white,
            white,
          )
          ..blade(
            at + Vector3(r, 0, 0),
            at - Vector3(0, r, 0),
            at - Vector3(r, 0, 0),
            white,
            white,
          );
      }
    }
    return flakes;
  }

  static const Map<Arena, (int, int, int)> _floors = {
    Arena.village: (0xFF7BA24F, 0xFFB08759, 0xFFBE9160),
    Arena.teaGarden: (0xFF6E9E45, 0xFFA3764A, 0xFFB38355),
    Arena.forest: (0xFF5B7A40, 0xFF7F6849, 0xFF927653),
    Arena.waterfall: (0xFF619150, 0xFF6F8088, 0xFF4F8F97),
    // Not quite white, or a white shuttle could not be seen.
    Arena.snow: (0xFFC3D8EA, 0xFF9CC0DC, 0xFF3478B2),
  };

  /// The colour of the ground around the court, in natural patches.
  Color _outside(double x, double z) {
    final base = Color(_floors[arena]!.$1);
    final broad = Nature.patches(x * 0.22 + 40, z * 0.22 + 40);
    final fine = Nature.patches(x * 0.9 + 7, z * 0.9 + 90);
    final (dry, lush) = arena == Arena.snow
        ? (const Color(0xFFE4EFF8), const Color(0xFFA9C5DE))
        : (const Color(0xFFB9B45E), const Color(0xFF3E7A35));
    var color = Color.lerp(
      base,
      broad > 0.5 ? dry : lush,
      (broad - 0.5).abs(),
    )!;
    color = Color.lerp(color, lush, fine * 0.22)!;
    // Rice fields in long plots behind the village.
    if (arena == Arena.village && z > 21) {
      final plot = ((z - 21) / 4).floor() + ((x + 60) / 15).floor();
      color = Color.lerp(
        color,
        [
          const Color(0xFFA5CB4A),
          const Color(0xFF7DB648),
          const Color(0xFFC9CF5B),
        ][plot % 3],
        0.75,
      )!;
    }
    return color;
  }

  Color _shaded(Color color, double x, double z) =>
      Color.lerp(color, const Color(0xFF10240F), _grow.shadeAt(x, z) * 0.42)!;

  /// Lines closer together near the court, from [from] to [to].
  List<double> _lines(double from, double to, double edge) {
    final lines = <double>[];
    void run(double start, double end) {
      for (var at = start; at < end - 0.01;) {
        lines.add(at);
        final away = math.max(0.0, at.abs() - edge);
        at += profile.groundStep * (1 + away / 9);
      }
    }

    run(from, -edge);
    run(-edge, edge);
    run(edge, to);
    return lines..add(to);
  }

  void _court() {
    final (_, around, inside) = _floors[arena]!;
    const l = Court.halfLength;
    Color worn(int color, double x, double z) {
      final patch = Nature.patches(x * 0.7 + 20, z * 0.9 + 20);
      return _shaded(
        Color.lerp(
          Color(color),
          patch > 0.5 ? const Color(0xFFFFFFFF) : const Color(0xFF2A1A0A),
          (patch - 0.5).abs() * 0.22,
        )!,
        x,
        z,
      );
    }

    // Pieces lie side by side, because overlapping ones would flicker.
    _ground
      ..ground(_lines(-62, 62, _edgeX), _lines(-15, 72, _edgeZ), (x, z) {
        // The bare earth runs out into the grass.
        final away = math.max(x.abs() - _edgeX, z.abs() - _edgeZ);
        final ragged = away - Nature.patches(x * 1.3, z * 1.3) * 0.9;
        final color = _outside(x, z);
        return _shaded(
          Color.lerp(Color(around), color, (ragged + 0.6).clamp(0.0, 1.0))!,
          x,
          z,
        );
      }, has: (x, z) => x.abs() > _edgeX || z.abs() > _edgeZ)
      ..ground(
        _lines(-_edgeX, _edgeX, l),
        _lines(-_edgeZ, _edgeZ, _halfWidth),
        (x, z) => worn(around, x, z),
        has: (x, z) => x.abs() > l || z.abs() > _halfWidth,
      )
      ..ground(
        _lines(-l, l, l),
        _lines(-_halfWidth, _halfWidth, _halfWidth),
        (x, z) => worn(inside, x, z),
      );

    final line = profile.hasThickLines ? 0.06 : 0.04;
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

  /// The few people who watch, side by side from [x].
  void _onlookers(double x, double z, {double seat = 0}) {
    const kits = [
      (Color(0xFF3F7FD0), Color(0xFFC98B5E)),
      (Color(0xFFE0A93C), Color(0xFF9A6240)),
    ];
    for (var i = 0; i < math.min(profile.watchers, kits.length); i++) {
      final (shirt, skin) = kits[i];
      _person(Vector3(x + i * 0.95, seat, z), shirt, skin, isSeated: seat > 0);
    }
  }

  void _person(
    Vector3 feet,
    Color shirt,
    Color skin, {
    required bool isSeated,
  }) {
    final base = isSeated ? 0.0 : 0.62;
    final at = Matrix4.translation(feet);
    if (!isSeated) {
      _watchers.loft(
        const [Slice(0, 0.09, 0.1), Slice(0.66, 0.13, 0.14)],
        const Color(0xFF2B3446),
        at: at,
        sides: 8,
      );
    }
    _watchers
      ..loft(
        [
          Slice(base, 0.17, 0.13),
          Slice(base + 0.42, 0.21, 0.12),
          Slice(base + 0.54, 0.09, 0.08),
        ],
        shirt,
        at: at,
        sides: 10,
      )
      ..ball(
        Vector3(0, base + 0.67, 0),
        Vector3(0.1, 0.125, 0.11),
        skin,
        at: at,
        sides: 10,
      )
      ..ball(
        Vector3(0, base + 0.715, 0.025),
        Vector3(0.112, 0.105, 0.112),
        const Color(0xFF241A16),
        at: at,
        sides: 10,
      );
    _grow.shadeBelow(feet.x, feet.z, 0.5);
  }

  /// A fallen trunk to sit on.
  void _log(double x, double z) {
    _scenery.cord(
      [Vector3(x - 1.6, 0.24, z), Vector3(x + 1.6, 0.24, z + 0.1)],
      0.24,
      const Color(0xFF7A5C40),
      sides: 9,
    );
    _grow.shadeBelow(x, z, 1.7);
  }

  static const _meadow = [
    Color(0xFFFFFFFF),
    Color(0xFFFFD84D),
    Color(0xFFF58BB5),
    Color(0xFFB79BF0),
  ];

  void _village() {
    final grow = _grow
      ..sky(const [
        Color(0xFFE6F4FB),
        Color(0xFFC3E4F7),
        Color(0xFF8CC9F0),
        Color(0xFF5BA9E3),
      ])
      ..hill(-30, 60, 27, 6.4, const Color(0xFF7FB081))
      ..hill(14, 63, 32, 7.6, const Color(0xFF8ABB8E))
      ..hill(44, 58, 22, 6, const Color(0xFF75A877))
      ..pond(5.4, 10.6, 3.7, 1.9);
    _hut(-10.8, 14.5, const Color(0xFFCF9F70));
    _hut(14.6, 16.5, const Color(0xFFD9B384));
    for (final (x, z, size) in const [
      (-16.5, 13.0, 1.25),
      (-5.2, 18.0, 1.3),
      (1.4, 20.5, 1.2),
      (19.5, 14.0, 1.3),
      (-23.0, 17.0, 1.5),
      (26.0, 18.0, 1.5),
      (9.6, 22.0, 1.35),
    ]) {
      grow.tree(x, z, size);
    }
    grow
      ..palm(-2.2, 15.5, 5.2, 0.9)
      ..palm(10.6, 15, 5.6, -1)
      ..palm(-20, 21, 6, 0.8)
      ..banana(-7, 13, 1.15)
      ..banana(-14.6, 12.6, 1)
      ..banana(11.6, 13.2, 1.1);
    _haystack(-1.3, 12.6);
    // A bamboo fence with a gap for the pond.
    for (var x = -18.0; x < 18; x += 1.5) {
      if (x > -0.5 && x < 9.5) continue;
      const bamboo = Color(0xFFB09258);
      _scenery
        ..cord([Vector3(x, 0, 9), Vector3(x, 0.95, 9)], 0.045, bamboo, sides: 5)
        ..cord(
          [Vector3(x, 0.72, 9), Vector3(x + 1.5, 0.7, 9)],
          0.032,
          bamboo,
          sides: 5,
        );
    }
    _log(-5.2, 7);
    _onlookers(-5.7, 7, seat: 0.46);
    grow
      ..hedge(11.2, from: -19, to: -1)
      ..hedge(13.6, from: 7, to: 22)
      ..grass(_outside)
      ..flowers(_meadow);
  }

  void _haystack(double x, double z) {
    _scenery.loft(
      const [
        Slice.round(0, 0.95),
        Slice.round(0.6, 1.1),
        Slice.round(1.3, 0.75),
        Slice.round(1.9, 0.08),
      ],
      const Color(0xFFB28C43),
      top: const Color(0xFFE3C56F),
      at: Matrix4.translation(Vector3(x, 0, z)),
      sides: 14,
    );
    _grow.shadeBelow(x, z, 1.5);
  }

  void _hut(double x, double z, Color wall) {
    const wide = 2.3;
    const deep = 1.7;
    const high = 2.1;
    const wood = Color(0xFF6B4A30);
    _scenery
      ..box(
        Vector3(x - wide, 0.22, z - deep),
        Vector3(x + wide, high, z + deep),
        wall,
      )
      // The raised mud floor that every village house has.
      ..box(
        Vector3(x - wide - 0.35, 0, z - deep - 0.55),
        Vector3(x + wide + 0.35, 0.22, z + deep + 0.3),
        const Color(0xFFA98A66),
      )
      ..box(
        Vector3(x - 0.42, 0.22, z - deep - 0.03),
        Vector3(x + 0.42, 1.7, z - deep),
        wood,
      );
    for (final side in const [-1.0, 1.0]) {
      final middle = x + side * 1.4;
      _scenery
        ..box(
          Vector3(middle - 0.38, 0.92, z - deep - 0.03),
          Vector3(middle + 0.38, 1.58, z - deep),
          wood,
        )
        ..box(
          Vector3(middle - 0.3, 1, z - deep - 0.05),
          Vector3(middle + 0.3, 1.5, z - deep - 0.03),
          const Color(0xFF3F565C),
        )
        ..cord(
          [
            Vector3(x + side * (wide + 0.15), 0.2, z - deep - 0.42),
            Vector3(x + side * (wide + 0.15), high, z - deep - 0.42),
          ],
          0.06,
          wood,
          sides: 6,
        );
    }
    // Layers of straw, each lying over the one below.
    const layers = 5;
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < layers; i++) {
        final low = i / layers;
        final high2 = (i + 1.25) / layers;
        Vector3 at(double end, double up, double lift) => Vector3(
          x + end * (wide + 0.6 - up * 0.45),
          high - 0.2 + up * 1.55 + lift,
          z + side * (deep + 0.75) * (1 - up),
        );
        final corners = [
          at(-1, low, 0.09),
          at(-1, math.min(1, high2), 0),
          at(1, math.min(1, high2), 0),
          at(1, low, 0.09),
        ];
        const dark = Color(0xFF7D6640);
        const pale = Color(0xFFBBA06A);
        _scenery.sheet(
          side < 0 ? corners : corners.reversed.toList(),
          side < 0
              ? const [pale, dark, dark, pale]
              : const [pale, dark, dark, pale],
        );
      }
    }
    _grow.shadeBelow(x, z - deep, 3.4);
  }

  void _teaGarden() {
    final grow = _grow
      ..sky(const [
        Color(0xFFFFF6DF),
        Color(0xFFDDEFE8),
        Color(0xFFA6D5EA),
        Color(0xFF6FB4DF),
      ])
      ..hill(-34, 64, 30, 8.6, const Color(0xFF86B796))
      ..hill(6, 66, 30, 10, const Color(0xFF93C1A6))
      ..hill(44, 62, 26, 8.2, const Color(0xFF7DAF8B))
      ..hill(-14, 48, 24, 6.2, const Color(0xFF6FA862))
      ..hill(26, 46, 24, 5.9, const Color(0xFF7BB067));
    // Terraces that climb the hill, each with a clipped row of tea.
    const rows = 9;
    for (var row = 0; row < rows; row++) {
      final z = 10.5 + row * 2.2;
      final y = 0.1 + row * 0.36;
      final reach = 15 + z;
      _scenery.box(
        Vector3(-reach - 8, -0.5, z),
        Vector3(reach + 8, y, z + 2.3),
        row.isEven ? const Color(0xFF7E6A45) : const Color(0xFF74623F),
      );
      final green = Nature.mix(
        const Color(0xFF3F8A3B),
        const Color(0xFF7DB44B),
        row / rows,
      );
      final isNear = row < 4;
      for (var x = -reach; x < reach; x += 1.45) {
        final bush = Vector3(
          x + (row.isEven ? 0 : 0.7) + grow.between(-0.1, 0.1),
          y + 0.2,
          z + 0.95 + grow.between(-0.08, 0.08),
        );
        final radii = Vector3(0.95, grow.between(0.52, 0.64), 0.72);
        final color = Nature.mix(
          green,
          const Color(0xFF2F7A35),
          grow.between(0, 0.35),
        );
        if (isNear) {
          grow.foliage(bush, radii, color, leaves: 0.42);
        } else {
          _scenery.blob(
            bush,
            radii,
            Nature.mix(color, const Color(0xFF17401F), 0.45),
            top: Nature.mix(color, const Color(0xFFB9DC62), 0.2),
            seed: x,
            sides: 8,
            rows: 4,
          );
        }
      }
    }
    // Shade trees stand between the tea, as in Sylhet.
    for (final (x, z, size) in const [
      (-15.0, 14.5, 1.15),
      (-6.5, 21.0, 1.1),
      (6.5, 19.0, 1.1),
      (15.0, 14.0, 1.2),
      (25.0, 21.0, 1.35),
      (-26.0, 20.0, 1.35),
    ]) {
      grow.tree(x, z, size, color: const Color(0xFF5B9A48));
    }
    _log(5.4, 7);
    _onlookers(4.9, 7, seat: 0.46);
    grow
      ..rock(-7.4, 8.6, 0.5)
      ..rock(-6.6, 8.9, 0.32)
      ..rock(9.6, 8.8, 0.55)
      ..hedge(9.2, from: -19, to: 19)
      ..grass(_outside)
      ..flowers(_meadow);
  }

  void _forest() {
    final grow = _grow
      ..sky(const [
        Color(0xFFFFF3CC),
        Color(0xFFD9ECCB),
        Color(0xFFA3D2CC),
        Color(0xFF6DB1C4),
      ])
      ..hill(-28, 62, 30, 9, const Color(0xFF6FA08A))
      ..hill(14, 64, 34, 10.5, const Color(0xFF7BAA96))
      ..hill(48, 60, 24, 8.5, const Color(0xFF679A80));
    for (final (z, gap, size) in const [
      (36.0, 4.0, 1.35),
      (26.0, 4.3, 1.25),
      (17.0, 5.2, 1.1),
    ]) {
      for (var x = -(12 + z); x < 12 + z; x += gap) {
        grow.pine(
          x + grow.between(-1.2, 1.2),
          z + grow.between(-2.4, 2.4),
          size * grow.between(0.75, 1.25),
        );
      }
    }
    for (final (x, z, size) in const [
      (-12.0, 10.0, 0.8),
      (-4.2, 11.0, 0.55),
      (-3.5, 11.3, 0.35),
      (6.5, 10.5, 0.7),
      (13.5, 9.8, 0.9),
    ]) {
      grow.rock(x, z, size);
    }
    _log(-6.5, 7.4);
    _log(7.2, 8);
    _onlookers(-7, 7.4, seat: 0.48);
    for (var i = 0; i < 16; i++) {
      grow.mushroom(grow.between(-16, 16), grow.between(8.6, 11.5));
    }
    grow
      ..hedge(12.4, from: -20, to: 20, color: const Color(0xFF3F7A3C))
      ..grass(_outside, tall: 1.2)
      ..flowers(const [Color(0xFFFFFFFF), Color(0xFFB79BF0)], normal: 90);
  }

  void _waterfall() {
    final grow = _grow
      ..sky(const [
        Color(0xFFE9F7F6),
        Color(0xFFBCE4EF),
        Color(0xFF85C8E8),
        Color(0xFF58A8DB),
      ])
      ..hill(-30, 58, 28, 7.6, const Color(0xFF6FA47F))
      ..hill(24, 60, 32, 8.4, const Color(0xFF7BAE8B));
    // Cliffs on both sides of the water, with plants on every ledge.
    const fall = 5.3;
    for (var x = -46.0; x < 46; x += 2.3) {
      final isGap = (x + 1.15).abs() < 3;
      final tall = isGap ? fall + 0.15 : fall + grow.between(-0.7, 0.9);
      final z = isGap ? 24.8 : 23.4 + grow.between(-0.9, 0.9);
      final stone = Nature.mix(
        const Color(0xFF7A837C),
        const Color(0xFF59645F),
        grow.between(0, 1),
      );
      for (final (low, high, out) in [
        (-0.1, 0.42, 0.0),
        (0.38, 0.75, 0.5),
        (0.7, 1.0, 0.9),
      ]) {
        _scenery.blob(
          Vector3(x + 1.15, tall * (low + high) / 2, z + 1.6 + out),
          Vector3(1.75, tall * (high - low) * 0.72, 1.9),
          Nature.mix(stone, const Color(0xFF2F3B37), 0.4),
          top: Nature.mix(stone, const Color(0xFFFFFFFF), 0.1),
          bump: 0.2,
          seed: x + low * 9,
          sides: 9,
        );
      }
      if (isGap) continue;
      grow.foliage(
        Vector3(x + 1.15, tall + 0.25, z + 1.6),
        Vector3(1.7, 0.85, 1.4),
        const Color(0xFF4C8F3F),
        leaves: 0.7,
      );
      if (grow.chance(0.6)) {
        grow.foliage(
          Vector3(x + grow.between(0.3, 2), tall * 0.45, z - 0.1),
          Vector3(0.75, 0.45, 0.5),
          const Color(0xFF5C9C45),
          leaves: 0.35,
        );
      }
    }
    void water(double left, double right, double z, Color low, Color high) =>
        _glow.sheet(
          [
            Vector3(left, 0.1, z),
            Vector3(left, fall, z + 0.4),
            Vector3(right, fall, z + 0.4),
            Vector3(right, 0.1, z),
          ],
          [low, high, high, low],
        );
    water(-2.7, 2.7, 22.4, const Color(0xFFE9FAFF), const Color(0xFF8FD3EC));
    for (var i = 0; i < 22; i++) {
      final x = grow.between(-2.6, 2.4);
      water(
        x,
        x + grow.between(0.04, 0.2),
        22.34 - i * 0.005,
        const Color(0xFFFFFFFF),
        Nature.mix(
          const Color(0xFFBDE8F6),
          const Color(0xFFFFFFFF),
          grow.between(0, 1),
        ),
      );
    }
    // The pool, with foam where the water lands.
    grow.pond(0, 16.6, 13.5, 5.6);
    for (var i = 0; i < 20; i++) {
      _glow.ball(
        Vector3(grow.between(-3.3, 3.3), 0.12, grow.between(20.9, 21.9)),
        Vector3(grow.between(0.3, 0.8), grow.between(0.15, 0.5), 0.4),
        const Color(0xFFF3FCFF),
        sides: 10,
        rows: 5,
      );
    }
    for (var x = -15.0; x <= 15; x += 2.3) {
      grow.rock(
        x + grow.between(-0.6, 0.6),
        10.9 + x.abs() * 0.12 + grow.between(-0.4, 0.3),
        grow.between(0.35, 0.8),
      );
    }
    grow
      ..palm(-13.5, 10.5, 5.6, 1.3)
      ..palm(-19, 13.5, 6.2, 1)
      ..palm(13, 10.5, 5.8, -1.2)
      ..palm(19, 13.5, 6.4, -0.9)
      ..banana(-10.4, 10.2, 1.1)
      ..banana(10.2, 10.6, 1.1)
      ..tree(-24, 16, 1.5)
      ..tree(24, 16, 1.5)
      ..tree(-16.5, 18, 1.2)
      ..tree(16.5, 18, 1.2);
    _log(-5.2, 7.2);
    _onlookers(-5.7, 7.2, seat: 0.46);
    grow
      ..hedge(9.7, from: -18, to: -5)
      ..hedge(9.7, from: 5, to: 18)
      ..grass(_outside)
      ..flowers(_meadow);
  }

  void _snow() {
    final grow = _grow
      ..sky(const [
        Color(0xFFFFEDDC),
        Color(0xFFE2EDF8),
        Color(0xFFA5CDED),
        Color(0xFF629FD7),
      ]);
    for (final (x, z, wide, tall) in const [
      (-42.0, 62.0, 15.0, 11.5),
      (-24.0, 65.0, 16.0, 14.0),
      (-6.0, 62.0, 13.0, 10.5),
      (12.0, 65.0, 17.0, 14.5),
      (31.0, 62.0, 14.0, 11.0),
      (48.0, 65.0, 16.0, 13.0),
    ]) {
      _peak(x, z, wide, tall);
    }
    grow
      ..hill(-24, 46, 28, 3.6, const Color(0xFFDCE9F5), woods: 0)
      ..hill(20, 46, 32, 4, const Color(0xFFDCE9F5), woods: 0);
    for (final (z, gap, size) in const [(29.0, 5.4, 1.2), (16.5, 6.2, 1.0)]) {
      for (var x = -(12 + z); x < 12 + z; x += gap) {
        grow.pine(
          x + grow.between(-1.6, 1.6),
          z + grow.between(-2.4, 2.4),
          size * grow.between(0.75, 1.2),
          isSnowy: true,
        );
      }
    }
    for (var x = -15.0; x <= 15; x += 4.2) {
      grow.rock(
        x + grow.between(-0.9, 0.9),
        10 + grow.between(-0.6, 0.8),
        grow.between(0.6, 1.1),
        color: const Color(0xFFF1F7FD),
      );
    }
    _snowman(-5.2, 8.4);
    _onlookers(6.2, 7.4);
  }

  /// A mountain of ridges, with snow that reaches further down the gullies.
  void _peak(double x, double z, double wide, double tall) {
    const rock = Color(0xFF7D92AD);
    const shadow = Color(0xFF5F7593);
    const white = Color(0xFFFAFDFF);
    const steps = 9;
    const ridges = 14;
    Vector3 at(int ridge, int step) {
      final share = step / steps;
      final around = math.pi + ridge / ridges * math.pi;
      final rough = Nature.patches(ridge * 1.7 + x, step * 0.9 + 3) - 0.5;
      final r = (1 - share) * (1 + rough * 0.42);
      return Vector3(
        x + math.cos(around) * wide * r + rough * share * 1.4,
        tall * share * (1 + rough * 0.1),
        z + math.sin(around) * 5 * r,
      );
    }

    for (var ridge = 0; ridge < ridges; ridge++) {
      final snowLine = 0.42 + Nature.patches(ridge * 2.3 + x, 5) * 0.3;
      Color paint(int step) =>
          step / steps > snowLine ? white : (ridge.isEven ? rock : shadow);
      for (var step = 0; step < steps; step++) {
        final color = paint(step + 1);
        _scenery.sheet([
          at(ridge, step),
          at(ridge, step + 1),
          at(ridge + 1, step + 1),
          at(ridge + 1, step),
        ], List.filled(4, color));
      }
    }
  }

  void _snowman(double x, double z) {
    const white = Color(0xFFFAFDFF);
    const coal = Color(0xFF20242C);
    for (final (y, size) in const [(0.42, 0.5), (1.12, 0.37), (1.65, 0.26)]) {
      _scenery.ball(Vector3(x, y, z), Vector3.all(size), white, sides: 16);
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
        sides: 14,
      );
    _grow.shadeBelow(x, z, 0.9);
  }
}
