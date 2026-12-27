import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart';

import '../../../core/graphics_quality.dart';
import 'arena_light.dart';
import 'solid.dart';

/// Shade below something that stands on the ground.
typedef _Shade = ({double x, double z, double reach});

/// Grows plants, rocks and water into a few big shapes, so that a whole
/// landscape takes only a handful of drawing steps.
class Nature {
  Nature(this.light, this.profile)
    : _sunlit = light.on(Vector3(0, 1, 0)),
      _slope = (light.direction.$1, light.direction.$3);

  final ArenaLight light;
  final GraphicsProfile profile;
  final math.Random _random = math.Random(4);
  final Vector3 _sunlit;

  /// How far a shadow moves for each metre of height.
  final (double, double) _slope;

  /// Things that stand still.
  final Solid scenery = Solid();

  /// Leaves and treetops, which move in the wind.
  final Solid crowns = Solid();

  /// Single leaves and grass. Their light is already worked out.
  final Solid blades = Solid();

  /// Water, sky and anything else that needs no light.
  final Solid glow = Solid();
  final Solid clouds = Solid();

  final List<_Shade> _shades = [];
  final List<({double x, double z, double rx, double rz})> _water = [];

  static const _white = Color(0xFFFFFFFF);
  static const _bark = Color(0xFF75553A);

  double between(double low, double high) =>
      low + (high - low) * _random.nextDouble();
  bool chance(double share) => _random.nextDouble() < share;
  T pick<T>(List<T> from) => from[_random.nextInt(from.length)];
  static Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// How many to make of something that normally comes in [normal] pieces.
  int _some(num normal) => (normal * profile.nature).round();

  /// Smooth patches between 0 and 1, the same for the same place.
  static double patches(double x, double z) {
    double corner(int i, int j) {
      final v = math.sin(i * 127.1 + j * 311.7) * 43758.5453;
      return v - v.floorToDouble();
    }

    final i = x.floor();
    final j = z.floor();
    double ease(double t) => t * t * (3 - 2 * t);
    final u = ease(x - i);
    final v = ease(z - j);
    final near = corner(i, j) + (corner(i + 1, j) - corner(i, j)) * u;
    final far =
        corner(i, j + 1) + (corner(i + 1, j + 1) - corner(i, j + 1)) * u;
    return near + (far - near) * v;
  }

  void _shade(double x, double z, double reach, double height) => _shades.add((
    x: x + _slope.$1 * height * 0.6,
    z: z + _slope.$2 * height * 0.6,
    reach: reach,
  ));

  /// How dark the ground is at a place, from 0 to 1.
  double shadeAt(double x, double z) {
    var dark = 0.0;
    for (final s in _shades) {
      final dx = (x - s.x) / s.reach;
      final dz = (z - s.z) / s.reach;
      final near = 1 - dx * dx - dz * dz;
      if (near > 0) dark = math.max(dark, math.sqrt(near));
    }
    return dark;
  }

  bool isWet(double x, double z, [double margin = 1.12]) => _water.any((w) {
    final dx = (x - w.x) / (w.rx * margin);
    final dz = (z - w.z) / (w.rz * margin);
    return dx * dx + dz * dz < 1;
  });

  Vector4 _lit(Color color, Vector3 light) {
    final c = Solid.linear(color);
    return Vector4(c.x * light.x, c.y * light.y, c.z * light.z, 1);
  }

  /// A tall picture far behind everything, listed from the bottom up.
  void sky(List<Color> bands) {
    const distance = 72.0;
    const wide = 130.0;
    const top = 19.0;
    double height(int i) => i == 0 ? -6 : top * i / (bands.length - 1);
    for (var i = 0; i + 1 < bands.length; i++) {
      final low = height(i);
      final high = i + 2 == bands.length ? 60.0 : height(i + 1);
      glow.sheet(
        [
          Vector3(-wide, low, distance),
          Vector3(-wide, high, distance),
          Vector3(wide, high, distance),
          Vector3(wide, low, distance),
        ],
        [bands[i], bands[i + 1], bands[i + 1], bands[i]],
      );
    }
    for (var i = 0; i < 9; i++) {
      _cloud(
        -52 + i * 13 + between(-3, 3),
        between(9, 12.5),
        between(0.6, 1.1),
      );
    }
  }

  void _cloud(double x, double y, double size) {
    for (var i = 0; i < 5; i++) {
      final out = (i - 2) * 1.5 * size;
      final tall = (1.25 - (i - 2).abs() * 0.3) * size;
      clouds.blob(
        Vector3(x + out, y + tall * 0.35, 70 + i * 0.1),
        Vector3(1.6 * size, tall * 0.75, 0.5),
        const Color(0xFFDCEAF5),
        top: _white,
        seed: x + i,
        sides: 12,
        rows: 4,
      );
    }
  }

  /// A far hill, with a wood growing on it.
  void hill(
    double x,
    double z,
    double wide,
    double tall,
    Color color, {
    double woods = 1,
    Color wood = const Color(0xFF3F7F46),
  }) {
    final center = Vector3(x, 0, z);
    scenery.blob(
      center,
      Vector3(wide, tall, 6),
      mix(color, const Color(0xFF2F5A3A), 0.12),
      top: color,
      bump: 0.08,
      seed: x,
      sides: 30,
      rows: 9,
    );
    for (var i = 0; i < _some(150 * woods); i++) {
      final nx = between(-0.8, 0.8);
      final ny = between(0.1, 0.97) * math.sqrt(1 - nx * nx);
      final nz = -math.sqrt(math.max(0, 1 - nx * nx - ny * ny));
      final size = between(0.4, 0.8);
      // In full light, as the shady side of a far wood would look like stones.
      blades.blob(
        center + Vector3(nx * wide, ny * tall + size * 0.3, nz * 6),
        Vector3(size * 1.5, size * 0.8, size * 0.8),
        mix(color, wood, 0.85),
        top: mix(mix(color, wood, 0.4), const Color(0xFFA9CF74), 0.35),
        seed: i.toDouble(),
        sides: 8,
        rows: 4,
      );
    }
  }

  /// A ball of leaves. The ball itself is dark, like the inside of a bush, and
  /// the single leaves around it catch the light.
  void foliage(
    Vector3 center,
    Vector3 radii,
    Color color, {
    double leaves = 1,
  }) {
    const dark = Color(0xFF17401F);
    const fresh = Color(0xFFB9DC62);
    final isPlain = profile.leaves == 0;
    final isSimple = !profile.hasRealShadows;
    crowns.blob(
      center,
      radii,
      mix(color, dark, 0.5),
      top: mix(color, fresh, isPlain ? 0.22 : 0.06),
      seed: center.x * 3 + center.y,
      sides: isSimple ? 8 : 10,
      rows: isSimple ? 5 : 6,
    );
    final size = (radii.x + radii.y) / 2;
    final count = (95 * profile.leaves * leaves).round();
    for (var i = 0; i < count; i++) {
      // Only on the side that the camera sees.
      final around = between(math.pi * 0.95, math.pi * 2.05);
      final up = between(-0.75, 1);
      final flat = math.sqrt(1 - up * up);
      final out = Vector3(math.cos(around) * flat, up, math.sin(around) * flat);
      final reach = between(0.94, 1.14);
      final at =
          center +
          Vector3(
            out.x * radii.x * reach,
            out.y * radii.y * reach,
            out.z * radii.z * reach,
          );
      final paint = _lit(
        mix(
          mix(color, dark, between(0, 0.35)),
          fresh,
          math.max(0, up) * between(0, 0.45),
        ),
        light.on(out),
      );
      _leaf(at, size * between(0.13, 0.24), between(0, math.pi * 2), paint);
    }
  }

  void _leaf(Vector3 at, double size, double turn, Vector4 paint) {
    Vector3 corner(double angle, double reach) =>
        at + Vector3(math.cos(angle), math.sin(angle), 0) * (size * reach);
    blades.blade(
      corner(turn, 0.62),
      corner(turn - 2.4, 1.1),
      corner(turn - 4, 0.62),
      paint,
      paint,
    );
  }

  void tree(double x, double z, double size, {Color? color}) {
    final green =
        color ??
        mix(const Color(0xFF3B8240), const Color(0xFF6FA944), between(0, 1));
    final lean = between(-0.25, 0.25) * size;
    final fork = Vector3(x + lean * 0.5, 1.7 * size, z);
    scenery.cord(
      [Vector3(x, 0, z), Vector3(x + lean * 0.2, 0.8 * size, z), fork],
      0.2 * size,
      _bark,
      endRadius: 0.13 * size,
      sides: 8,
    );
    for (final side in const [-1.0, 1.0]) {
      scenery.cord(
        [fork, Vector3(x + lean + side * 0.7 * size, 2.7 * size, z)],
        0.1 * size,
        _bark,
        endRadius: 0.05 * size,
        sides: 6,
      );
    }
    for (final (dx, y, dz, r) in const [
      (0.0, 3.05, 0.35, 1.05),
      (-1.0, 2.75, 0.0, 0.85),
      (1.02, 2.8, 0.05, 0.88),
      (-0.5, 3.6, 0.1, 0.85),
      (0.55, 3.65, 0.05, 0.82),
      (0.05, 2.7, -0.55, 0.8),
      (0.02, 4.1, 0.1, 0.62),
    ]) {
      foliage(
        Vector3(x + lean + dx * size, y * size, z + dz * size),
        Vector3(r * 1.08, r * 0.82, r * 0.95) * size,
        mix(green, const Color(0xFF8FBE4C), between(0, 0.3)),
      );
    }
    _shade(x, z, 2.1 * size, 2.2 * size);
  }

  void bush(double x, double z, double size, {Color? color}) {
    final green = color ?? const Color(0xFF4C8F3F);
    for (final (dx, r) in const [(0.0, 1.0), (-0.75, 0.7), (0.7, 0.75)]) {
      foliage(
        Vector3(x + dx * size, r * 0.42 * size, z),
        Vector3(r * 0.8, r * 0.62, r * 0.65) * size,
        mix(green, const Color(0xFF86B84A), between(0, 0.35)),
        leaves: 0.45,
      );
    }
    _shade(x, z, 1.4 * size, 0.2);
  }

  /// Bushes spread along both sides of a line at [z].
  void hedge(
    double z, {
    required double from,
    required double to,
    Color? color,
  }) {
    final count = math.max(3, _some(9));
    for (var i = 0; i < count; i++) {
      final x = from + (to - from) * (i + between(0.1, 0.9)) / count;
      final depth = z + between(-0.5, 0.9);
      if (isWet(x, depth, 1.3)) continue;
      bush(x, depth, between(0.5, 0.95), color: color);
    }
  }

  void pine(double x, double z, double size, {bool isSnowy = false}) {
    final green = mix(
      const Color(0xFF1F5B3A),
      const Color(0xFF3F8450),
      between(0, 1),
    );
    scenery.cord(
      [Vector3(x, 0, z), Vector3(x, 1.7 * size, z)],
      0.17 * size,
      const Color(0xFF6A4A30),
      sides: 6,
    );
    const layers = 6;
    for (var i = 0; i < layers; i++) {
      final low = (0.8 + i * 0.72) * size;
      final wide = (1.4 - i * 0.21) * size;
      final high = low + 1.35 * size;
      _branches(
        Vector3(x, low, z),
        wide,
        high - low,
        mix(green, const Color(0xFF123524), 0.45),
        mix(green, const Color(0xFF8CC06A), 0.12 + i * 0.05),
      );
      if (!isSnowy) continue;
      // Lies on the upper part of each layer.
      _branches(
        Vector3(x, low + 0.42 * size, z - 0.03),
        wide * 0.74,
        high - low - 0.38 * size,
        const Color(0xFFDDEAF6),
        _white,
      );
    }
    _shade(x, z, 1.7 * size, 1.4 * size);
  }

  /// A ring of branches that ends in points.
  void _branches(Vector3 at, double wide, double tall, Color low, Color high) {
    const points = 9;
    final turn = between(0, 1);
    final top = at + Vector3(0, tall, 0);
    final corners = [
      for (var i = 0; i < points * 2; i++)
        () {
          final around = (i + turn) / points * math.pi;
          final isTip = i.isEven;
          final r = wide * (isTip ? between(0.94, 1.1) : 0.74);
          return at +
              Vector3(
                math.cos(around) * r,
                isTip ? -0.06 * tall : 0.1 * tall,
                math.sin(around) * r,
              );
        }(),
    ];
    for (var i = 0; i < corners.length; i++) {
      crowns.facet(
        [corners[i], top, corners[(i + 1) % corners.length]],
        [low, high, low],
      );
    }
  }

  void palm(double x, double z, double tall, double lean) {
    final top = Vector3(x + lean, tall, z);
    scenery.cord(
      [
        for (var i = 0; i <= 7; i++)
          Vector3(x + lean * (i / 7) * (i / 7), tall * i / 7, z),
      ],
      0.17,
      const Color(0xFF8C6B47),
      endRadius: 0.1,
      sides: 7,
    );
    _fronds(
      top,
      count: 13,
      long: 2.3,
      wide: 0.26,
      rise: 0.9,
      droop: 2.1,
      colors: const [Color(0xFF2F8148), Color(0xFF79AE47)],
    );
    for (var i = 0; i < 3; i++) {
      scenery.ball(
        top + Vector3(math.cos(i * 2.1) * 0.2, -0.18, math.sin(i * 2.1) * 0.2),
        Vector3.all(0.14),
        const Color(0xFF7A8A3A),
        sides: 8,
        rows: 5,
      );
    }
    _shade(x, z, 1.8, tall * 0.7);
  }

  /// Broad leaves that grow straight from the ground.
  void banana(double x, double z, double size) {
    scenery.cord(
      [Vector3(x, 0, z), Vector3(x, 1.2 * size, z)],
      0.13 * size,
      const Color(0xFF93A85C),
      endRadius: 0.08 * size,
      sides: 7,
    );
    _fronds(
      Vector3(x, 1.15 * size, z),
      count: 8,
      long: 1.5 * size,
      wide: 0.34 * size,
      rise: 1.9 * size,
      droop: 1.9 * size,
      colors: const [Color(0xFF3F9447), Color(0xFF8CC653)],
    );
    _shade(x, z, 1.4 * size, 0.5);
  }

  void _fronds(
    Vector3 top, {
    required int count,
    required double long,
    required double wide,
    required double rise,
    required double droop,
    required List<Color> colors,
  }) {
    for (var i = 0; i < count; i++) {
      final around = i / count * math.pi * 2 + top.x;
      final out = Vector3(math.cos(around), 0, math.sin(around));
      final across = Vector3(-out.z, 0, out.x) * wide;
      final green = mix(colors.first, colors.last, between(0, 1));
      final reach = between(0.85, 1.12);
      Vector3 along(double t) =>
          top +
          out * (long * reach * t) +
          Vector3(0, rise * t - droop * t * t, 0);
      double breadth(double t) => math.sin(math.pi * (0.12 + 0.86 * t));
      const parts = 5;
      for (var part = 0; part < parts; part++) {
        final a = along(part / parts);
        final b = along((part + 1) / parts);
        final from = across * breadth(part / parts);
        final to = across * breadth((part + 1) / parts);
        final fold = Vector3(0, -wide * 0.45, 0);
        // Folded along the middle, and seen from below too.
        for (final side in const [1.0, -1.0]) {
          final edge = [a, b, b + to * side + fold, a + from * side + fold];
          final paints = [
            mix(green, const Color(0xFFD5E58A), 0.25),
            mix(green, const Color(0xFFD5E58A), 0.25),
            green,
            green,
          ];
          crowns
            ..sheet(edge, paints)
            ..sheet(edge.reversed.toList(), paints.reversed.toList());
        }
      }
    }
  }

  void rock(double x, double z, double size, {Color? color}) {
    final grey =
        color ??
        mix(const Color(0xFF8A918C), const Color(0xFF6A726F), between(0, 1));
    scenery.blob(
      Vector3(x, 0.12 * size, z),
      Vector3(size, 0.68 * size, 0.8 * size),
      mix(grey, const Color(0xFF3B4540), 0.35),
      top: mix(grey, _white, 0.12),
      bump: 0.22,
      seed: x * 5,
      sides: 9,
      rows: 5,
    );
    _shade(x, z, 1.35 * size, 0.1);
  }

  /// Blades of grass all around the court.
  void grass(Color Function(double x, double z) ground, {double tall = 1}) {
    final tufts = _some(2300);
    for (var i = 0; i < tufts; i++) {
      final (x, z) = _besideCourt();
      if (isWet(x, z)) continue;
      final green = ground(x, z);
      final low = _lit(mix(green, const Color(0xFF1F3F17), 0.25), _sunlit);
      final high = _lit(
        mix(green, const Color(0xFFD9EA83), between(0.1, 0.5)),
        _sunlit,
      );
      // Fewer blades further away, but wide enough to still be seen.
      final wide = 0.028 + math.max(0, z) * 0.0022;
      for (var k = 0; k < 4; k++) {
        final at = Vector3(
          x + between(-0.13, 0.13),
          0,
          z + between(-0.08, 0.08),
        );
        final height = between(0.1, 0.27) * tall;
        blades.blade(
          at - Vector3(wide, 0, 0),
          at + Vector3(between(-0.1, 0.1), height, 0),
          at + Vector3(wide, 0, 0),
          low,
          high,
        );
      }
    }
  }

  /// Somewhere on the ground that the camera sees, but not on the court.
  (double, double) _besideCourt() {
    final where = _random.nextDouble();
    if (where < 0.1) return (between(-11, 11), between(-6.5, -4.3));
    if (where < 0.24) {
      final x = between(8.6, 14);
      return (_random.nextBool() ? x : -x, between(-4.2, 4.3));
    }
    final depth = _random.nextDouble();
    final z = 4.3 + depth * depth * 15;
    return (between(-1, 1) * (10 + z), z);
  }

  void flowers(List<Color> colors, {double normal = 170}) {
    for (var i = 0; i < _some(normal); i++) {
      final (x, z) = _besideCourt();
      if (z < -4.3 || isWet(x, z)) continue;
      final at = Vector3(x, between(0.16, 0.3), z);
      final paint = _lit(pick(colors), _sunlit);
      final r = between(0.045, 0.075) + z * 0.002;
      final left = at - Vector3(r, 0, 0);
      final right = at + Vector3(r, 0, 0);
      blades
        ..blade(left, at + Vector3(0, r, 0), right, paint, paint)
        ..blade(right, at - Vector3(0, r, 0), left, paint, paint)
        ..blade(
          Vector3(x - 0.012, 0, z + 0.01),
          at,
          Vector3(x + 0.012, 0, z + 0.01),
          _lit(const Color(0xFF3C7034), _sunlit),
          _lit(const Color(0xFF5B9440), _sunlit),
        );
    }
  }

  /// Still water with reeds and water lilies.
  void pond(double x, double z, double rx, double rz) {
    _water.add((x: x, z: z, rx: rx, rz: rz));
    glow
      ..disc(
        Vector3(x, 0.015, z),
        rx * 1.07,
        rz * 1.1,
        const Color(0xFF7C6A45),
        const Color(0xFF87774C),
        bump: 0.05,
      )
      ..disc(
        Vector3(x, 0.03, z),
        rx,
        rz,
        const Color(0xFF9FD2E2),
        const Color(0xFF3F8C9A),
        bump: 0.05,
      );
    for (var i = 0; i < 6; i++) {
      final from = x + between(-0.6, 0.3) * rx;
      final depth = z + between(-0.5, 0.6) * rz;
      glow.floor(
        from,
        from + between(0.12, 0.35) * rx,
        depth,
        depth + 0.035,
        0.045,
        const Color(0xFFD8F1F6),
      );
    }
    for (var i = 0; i < 14; i++) {
      final around = between(0, math.pi * 2);
      final out = between(0.45, 0.85);
      final at = Vector3(
        x + math.cos(around) * rx * out,
        0.055 + i * 0.001,
        z + math.sin(around) * rz * out,
      );
      final size = between(0.16, 0.3);
      glow.disc(
        at,
        size,
        size * 0.8,
        const Color(0xFF6FB04E),
        const Color(0xFF3E8440),
        sides: 9,
      );
      if (i % 3 != 0) continue;
      for (var petal = 0; petal < 5; petal++) {
        final side = (petal - 2) * 0.05;
        final paint = Solid.linear(const Color(0xFFF7A9C8));
        blades.blade(
          at + Vector3(side - 0.035, 0.01, 0),
          at + Vector3(side * 1.9, 0.17 - side.abs() * 0.5, -0.01),
          at + Vector3(side + 0.035, 0.01, 0),
          Solid.linear(const Color(0xFFFFE9F1)),
          paint,
        );
      }
    }
    for (var i = 0; i < _some(90); i++) {
      final around = between(-0.3, math.pi + 0.3);
      final at = Vector3(
        x + math.cos(around) * rx * between(0.94, 1.1),
        0,
        z + math.sin(around) * rz * between(0.94, 1.1),
      );
      blades.blade(
        at - Vector3(0.03, 0, 0),
        at + Vector3(between(-0.18, 0.18), between(0.5, 1.05), 0),
        at + Vector3(0.03, 0, 0),
        _lit(const Color(0xFF3F6E33), _sunlit),
        _lit(const Color(0xFFA9BF5C), _sunlit),
      );
    }
  }

  void mushroom(double x, double z) => scenery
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

  /// For something that isn't a plant but still keeps the sun off the ground.
  void shadeBelow(double x, double z, double reach) => _shade(x, z, reach, 0.4);
}
