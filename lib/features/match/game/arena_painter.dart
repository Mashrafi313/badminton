import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../../core/catalog.dart';
import '../domain/court.dart';
import 'court_view.dart';

/// Paints the static scenery. It is baked into one image, so detail is free.
/// [margin] is how far it continues past the screen.
void paintArena(
  Canvas canvas,
  CourtView view,
  Arena arena, {
  EdgeInsets margin = EdgeInsets.zero,
}) {
  final random = math.Random(4);
  final w = view.size.width;
  final h = view.size.height;
  final horizon = view.floor(0, -1).dy - view.scale * 0.35;
  final backdrop = Rect.fromLTRB(
    -20,
    -20,
    w + margin.horizontal + 20,
    horizon + margin.top,
  );

  // Slightly out of focus, so the players stand out.
  canvas
    ..saveLayer(
      null,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: view.scale * 0.025,
          sigmaY: view.scale * 0.025,
          tileMode: TileMode.decal,
        ),
    )
    ..translate(-margin.left, -margin.top);

  switch (arena) {
    case Arena.hall:
      _hall(canvas, view, backdrop, random);
    case Arena.beach:
      _beach(canvas, view, backdrop, random);
    case Arena.city:
      _city(canvas, view, backdrop, random);
    case Arena.village:
      _village(canvas, view, backdrop, random);
    case Arena.teaGarden:
      _teaGarden(canvas, view, backdrop, random);
    case Arena.forest:
      _forest(canvas, view, backdrop, random);
    case Arena.waterfall:
      _waterfall(canvas, view, backdrop, random);
    case Arena.snow:
      _snow(canvas, view, backdrop, random);
  }
  canvas.restore();

  final (floorTop, floorBottom, court, courtEdge) = switch (arena) {
    Arena.hall => (0xFFB9794A, 0xFF8A5430, 0xFF1F9E73, 0xFF167A5A),
    Arena.beach => (0xFFF6D69A, 0xFFDDAE6B, 0xFFEFC27E, 0xFFE3B06A),
    Arena.city => (0xFF2A2F55, 0xFF171A36, 0xFF3A56C5, 0xFF2B3F9A),
    Arena.village => (0xFFC99B63, 0xFFA06F3E, 0xFFB37F4A, 0xFFBE8D56),
    Arena.teaGarden => (0xFF7FAF4F, 0xFF55803A, 0xFFB97F4A, 0xFFA9713F),
    Arena.forest => (0xFF67833F, 0xFF43592C, 0xFF8F7049, 0xFF7C6240),
    Arena.waterfall => (0xFF6B9F55, 0xFF477640, 0xFF4F8F97, 0xFF6F8088),
    Arena.snow => (0xFFF3F8FD, 0xFFC4D9EA, 0xFF3F82BA, 0xFFA5C8E2),
  };
  final floor = Rect.fromLTRB(
    -20 - margin.left,
    horizon,
    w + margin.right + 20,
    h + margin.bottom + 20,
  );
  canvas.drawRect(
    floor,
    _gradient(floor, [Color(floorTop), Color(floorBottom)]),
  );
  if (arena == Arena.hall) _planks(canvas, view, floor);
  _court(canvas, view, Color(court), Color(courtEdge));
  _light(canvas, view, floor, arena);
}

/// Seams between the boards of a sports hall floor.
void _planks(Canvas canvas, CourtView view, Rect floor) {
  final seam = Paint()
    ..color = const Color(0x24401F0C)
    ..strokeWidth = math.max(1, view.scale * 0.014);
  var gap = view.scale * 0.1;
  for (var y = floor.top + gap; y < floor.bottom; y += gap) {
    canvas.drawLine(Offset(floor.left, y), Offset(floor.right, y), seam);
    gap *= 1.12;
  }
}

/// A pool of light over the court that fades towards the edges, and the glow
/// of the background on a polished floor.
void _light(Canvas canvas, CourtView view, Rect floor, Arena arena) {
  final s = view.scale;
  final (glow, sheen, dark) = switch (arena) {
    Arena.hall => (0x38FFFFFF, 0x4DBFE0FF, 0x66000000),
    Arena.beach => (0x26FFE2A8, 0x33FFB56B, 0x33402010),
    Arena.city => (0x3059C8FF, 0x4DFF4FB0, 0x73000010),
    Arena.village => (0x26FFF3C4, 0x1FFFFFFF, 0x33301800),
    Arena.teaGarden => (0x26FFF3C4, 0x1FFFFFFF, 0x33182800),
    Arena.forest => (0x30FFF0B0, 0x1FFFFFFF, 0x4D0A1A08),
    Arena.waterfall => (0x26E8FBFF, 0x40D8F6FF, 0x33082018),
    Arena.snow => (0x26FFFFFF, 0x40FFFFFF, 0x26103050),
  };
  canvas
    ..save()
    ..clipRect(floor)
    ..translate(view.size.width / 2, view.groundY)
    ..scale(s * 7.6, s * 1.9);
  const unit = Rect.fromLTRB(-1, -1, 1, 1);
  canvas
    ..drawRect(
      unit.inflate(3),
      Paint()
        ..shader = RadialGradient(
          colors: [Color(glow), Color(glow).withAlpha(0), Color(dark)],
          stops: const [0, 0.7, 1],
        ).createShader(unit),
    )
    ..restore();
  final strip = Rect.fromLTWH(floor.left, floor.top, floor.width, s * 0.5);
  canvas.drawRect(
    strip,
    _gradient(strip, [Color(sheen), Color(sheen).withAlpha(0)]),
  );
}

Paint _gradient(Rect rect, List<Color> colors) => Paint()
  ..shader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
  ).createShader(rect);

void _court(Canvas canvas, CourtView view, Color fill, Color edge) {
  Path quad(double x1, double x2, double z1, double z2) => Path()
    ..addPolygon([
      view.floor(x1, z1),
      view.floor(x2, z1),
      view.floor(x2, z2),
      view.floor(x1, z2),
    ], true);

  const l = Court.halfLength;
  canvas.drawPath(quad(-l - 0.5, l + 0.5, -1.25, 1.3), Paint()..color = edge);
  canvas.drawPath(quad(-l, l, -1, 1), Paint()..color = fill);
  final line = Paint()
    ..color = const Color(0xF2FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(2, view.scale * 0.045)
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(quad(-l, l, -1, 1), line);
  for (final x in [-l + 0.6, -1.7, 1.7, l - 0.6]) {
    canvas.drawLine(view.floor(x, -1), view.floor(x, 1), line);
  }
  canvas.drawLine(view.floor(-l, 0), view.floor(-1.7, 0), line);
  canvas.drawLine(view.floor(1.7, 0), view.floor(l, 0), line);
}

void _hall(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  canvas.drawRect(
    area,
    _gradient(area, const [Color(0xFF0E2744), Color(0xFF2A5B86)]),
  );
  // Light beams from the roof.
  for (var i = 0; i < 5; i++) {
    final x = area.width * (i + 0.5) / 5 - 20;
    final beam = Path()
      ..moveTo(x - s * 0.25, area.top)
      ..lineTo(x + s * 0.25, area.top)
      ..lineTo(x + s * 1.5, area.bottom)
      ..lineTo(x - s * 1.5, area.bottom)
      ..close();
    canvas.drawPath(
      beam,
      _gradient(area, const [Color(0x40DFF3FF), Color(0x00DFF3FF)]),
    );
  }
  // Rows of spectators.
  const shirts = [
    0xFFE4687A,
    0xFF6FC3FF,
    0xFFFFD166,
    0xFF9BE3B4,
    0xFFC5A3FF,
    0xFFF1F1F1,
  ];
  const skins = [0xFFE8B088, 0xFFC98A5E, 0xFF8D5A3B, 0xFFF3C9A8];
  const rows = 4;
  for (var row = 0; row < rows; row++) {
    final y = area.bottom - s * (2.0 - row * 0.42);
    canvas.drawRect(
      Rect.fromLTRB(area.left, y + s * 0.12, area.right, y + s * 0.6),
      Paint()
        ..color = Color.lerp(
          const Color(0xFF17395A),
          const Color(0xFF214E78),
          row / rows,
        )!,
    );
    for (
      var x = area.left + (row.isEven ? 0 : s * 0.2);
      x < area.right;
      x += s * 0.4
    ) {
      if (random.nextDouble() < 0.12) continue;
      final dim = 0.42 - row * 0.05;
      Color shade(int c) => Color.lerp(Color(c), const Color(0xFF17395A), dim)!;
      final cx = x + random.nextDouble() * s * 0.08;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, y + s * 0.18),
            width: s * 0.3,
            height: s * 0.32,
          ),
          Radius.circular(s * 0.1),
        ),
        Paint()..color = shade(shirts[random.nextInt(shirts.length)]),
      );
      canvas.drawCircle(
        Offset(cx, y - s * 0.06),
        s * 0.105,
        Paint()..color = shade(skins[random.nextInt(skins.length)]),
      );
    }
  }
  // Barrier in front of the stands.
  final barrier = Rect.fromLTRB(
    area.left,
    area.bottom - s * 0.42,
    area.right,
    area.bottom,
  );
  canvas.drawRect(
    barrier,
    _gradient(barrier, const [Color(0xFF14304D), Color(0xFF0C2136)]),
  );
  canvas.drawRect(
    Rect.fromLTWH(barrier.left, barrier.top, barrier.width, s * 0.05),
    Paint()..color = const Color(0xFFC8F03C),
  );
}

void _beach(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  canvas.drawRect(
    area,
    _gradient(area, const [
      Color(0xFF4A3F8C),
      Color(0xFFE8688A),
      Color(0xFFFFB56B),
    ]),
  );
  final sea = Rect.fromLTRB(
    area.left,
    area.bottom - s * 0.95,
    area.right,
    area.bottom,
  );
  final sun = Offset(area.width * 0.64, sea.top);
  canvas.drawCircle(sun, s * 1.5, Paint()..color = const Color(0x33FFF1B8));
  canvas.drawCircle(sun, s * 0.95, Paint()..color = const Color(0xFFFFE9A3));
  canvas.drawRect(
    sea,
    _gradient(sea, const [Color(0xFFD9738A), Color(0xFF3C6FA8)]),
  );
  for (var i = 0; i < 46; i++) {
    final depth = random.nextDouble();
    final width = s * (0.15 + depth * 0.6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          random.nextDouble() * area.width - 20,
          sea.top + depth * sea.height * 0.95,
          width,
          s * 0.03,
        ),
        Radius.circular(s),
      ),
      Paint()..color = const Color(0x66FFE9C4),
    );
  }
  for (var i = 0; i < 5; i++) {
    final x = area.width * (i + random.nextDouble() * 0.6) / 5;
    final y = s * (0.5 + random.nextDouble() * 1.3);
    final cloud = Paint()..color = const Color(0x40FFFFFF);
    for (var j = 0; j < 4; j++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x + j * s * 0.38, y + (j.isEven ? 0 : -s * 0.1)),
          width: s * 0.8,
          height: s * 0.28,
        ),
        cloud,
      );
    }
  }
  _palm(canvas, Offset(area.width * 0.06, area.bottom + s * 0.2), s * 1.1, 1);
  _palm(canvas, Offset(area.width * 0.95, area.bottom + s * 0.2), s, -1);
}

void _palm(
  Canvas canvas,
  Offset base,
  double s,
  double lean, {
  Color trunk = const Color(0xFF3A2347),
  Color leaf = const Color(0xFF3A2347),
}) {
  final top = base + Offset(lean * s * 0.7, -s * 3);
  canvas.drawPath(
    Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(base.dx, base.dy - s * 1.8, top.dx, top.dy),
    Paint()
      ..color = trunk
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.16
      ..strokeCap = StrokeCap.round,
  );
  for (var i = 0; i < 7; i++) {
    final a = math.pi * (i / 6);
    final tip = top + Offset(math.cos(a) * s * 1.35, -math.sin(a) * s * 0.6);
    final end = tip + Offset(math.cos(a) * s * 0.15, s * 0.55);
    final bend = top + Offset(math.cos(a) * s * 0.75, -math.sin(a) * s - 4);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, end.dx, end.dy)
        ..quadraticBezierTo(bend.dx, bend.dy + s * 0.32, top.dx, top.dy),
      Paint()..color = leaf,
    );
  }
}

void _city(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  canvas.drawRect(
    area,
    _gradient(area, const [
      Color(0xFF0A0B26),
      Color(0xFF2B1F5C),
      Color(0xFF6B2F7D),
    ]),
  );
  for (var i = 0; i < 80; i++) {
    canvas.drawCircle(
      Offset(
        random.nextDouble() * area.width,
        random.nextDouble() * area.height * 0.6,
      ),
      0.6 + random.nextDouble(),
      Paint()..color = const Color(0xB3FFFFFF),
    );
  }
  final moon = Offset(area.width * 0.24, s * 0.95);
  canvas.drawCircle(moon, s * 0.6, Paint()..color = const Color(0x26FFFFFF));
  canvas.drawCircle(moon, s * 0.4, Paint()..color = const Color(0xFFF5EFD6));

  for (var layer = 0; layer < 2; layer++) {
    final color = Color([0xFF2C2360, 0xFF15133A][layer]);
    var x = area.left;
    while (x < area.right) {
      final width = s * (0.7 + random.nextDouble() * 0.7);
      final height = s * ((layer == 0 ? 1.7 : 0.9) + random.nextDouble() * 1.3);
      final tower = Rect.fromLTWH(x, area.bottom - height, width, height);
      canvas.drawRect(tower, Paint()..color = color);
      final gap = s * 0.19;
      for (var wy = tower.top + gap; wy < area.bottom - gap; wy += gap) {
        for (var wx = x + gap * 0.6; wx < tower.right - gap * 0.6; wx += gap) {
          if (random.nextDouble() > 0.36) continue;
          canvas.drawRect(
            Rect.fromLTWH(wx, wy, s * 0.075, s * 0.09),
            Paint()
              ..color = Color(
                [0xCCFFD479, 0xAA7FE3FF, 0xAAFF8AD1][random.nextInt(3)],
              ),
          );
        }
      }
      x += width + s * 0.06;
    }
  }
  // Neon railing.
  for (final (offset, color) in [(0.5, 0xFFFF4FB0), (0.3, 0xFF3FE0FF)]) {
    final y = area.bottom - s * offset;
    void line(double width, int alpha) => canvas.drawLine(
      Offset(area.left, y),
      Offset(area.right, y),
      Paint()
        ..color = Color(color).withAlpha(alpha)
        ..strokeWidth = width,
    );
    line(s * 0.16, 50);
    line(s * 0.05, 255);
  }
}

void _village(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  final w = area.width;
  final ground = area.bottom;
  canvas.drawRect(
    area,
    _gradient(area, const [Color(0xFF3F97D3), Color(0xFFBFE3EA)]),
  );
  for (final (x, y) in const [(0.2, 1.0), (0.5, 0.75), (0.8, 1.15)]) {
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * x + i * s * 0.4, s * (y - (i.isOdd ? 0.12 : 0))),
          width: s * 0.9,
          height: s * 0.36,
        ),
        Paint()..color = const Color(0x73FFFFFF),
      );
    }
  }

  // Distant trees, then the paddy field.
  for (var x = area.left; x < area.right + s; x += s * 0.55) {
    canvas.drawCircle(
      Offset(x, ground - s * (1.15 + random.nextDouble() * 0.35)),
      s * (0.5 + random.nextDouble() * 0.25),
      Paint()
        ..color = random.nextBool()
            ? const Color(0xFF4F8F5B)
            : const Color(0xFF437F52),
    );
  }
  final field = Rect.fromLTRB(area.left, ground - s, area.right, ground);
  canvas.drawRect(
    field,
    _gradient(field, const [Color(0xFF9CCB4B), Color(0xFF6BA23A)]),
  );

  _palm(
    canvas,
    Offset(w * 0.33, ground),
    s * 1.05,
    -0.6,
    trunk: const Color(0xFF7A5B3C),
    leaf: const Color(0xFF2F7A3E),
  );
  _palm(
    canvas,
    Offset(w * 0.68, ground),
    s * 0.95,
    0.7,
    trunk: const Color(0xFF7A5B3C),
    leaf: const Color(0xFF37864A),
  );

  _hut(
    canvas,
    Offset(w * 0.12, ground),
    s,
    wall: const Color(0xFFC98D58),
    door: const Color(0xFF2F7F86),
  );
  _hut(
    canvas,
    Offset(w * 0.86, ground),
    s * 1.08,
    wall: const Color(0xFFD9A878),
    door: const Color(0xFF9A3F35),
  );
  _bananaPlant(canvas, Offset(w * 0.25, ground), s);
  _bananaPlant(canvas, Offset(w * 0.745, ground), s * 0.9);
  _clothesline(canvas, Offset(w * 0.4, ground), Offset(w * 0.6, ground), s);
  _bambooFence(canvas, area, s);
  _bulbs(canvas, area, s);
}

/// A mud house with a corrugated tin roof.
void _hut(
  Canvas canvas,
  Offset base,
  double s, {
  required Color wall,
  required Color door,
}) {
  Rect box(double x1, double x2, double y1, double y2) => Rect.fromLTRB(
    base.dx + x1 * s,
    base.dy - y2 * s,
    base.dx + x2 * s,
    base.dy - y1 * s,
  );
  Offset at(double x, double y) => base + Offset(x * s, -y * s);

  canvas.drawRect(box(-1.25, 1.25, 0, 1.45), Paint()..color = wall);
  canvas.drawRect(
    box(-1.25, 1.25, 0, 0.3),
    Paint()..color = Color.lerp(wall, const Color(0xFF5A3A22), 0.4)!,
  );
  canvas.drawRect(box(-0.3, 0.3, 0, 1.05), Paint()..color = door);
  for (final x in const [-0.98, 0.56]) {
    canvas.drawRect(
      box(x, x + 0.42, 0.6, 1.02),
      Paint()..color = const Color(0xFF4A3324),
    );
    for (final bar in const [0.14, 0.28]) {
      canvas.drawRect(
        box(x + bar - 0.015, x + bar + 0.015, 0.6, 1.02),
        Paint()..color = const Color(0xFFD8C3A0),
      );
    }
  }
  canvas.drawPath(
    Path()..addPolygon([
      at(-1.55, 1.35),
      at(-1.05, 2.15),
      at(1.05, 2.15),
      at(1.55, 1.35),
    ], true),
    Paint()..color = const Color(0xFF8FA3AD),
  );
  for (var i = -7; i <= 7; i++) {
    canvas.drawLine(
      at(i * 0.15, 2.15),
      at(i * 0.221, 1.35),
      Paint()
        ..color = i.isEven ? const Color(0xFFB4C4CB) : const Color(0xFF74878F)
        ..strokeWidth = s * 0.04,
    );
  }
  // A rusty sheet, and shade under the eaves.
  canvas.drawPath(
    Path()..addPolygon([
      at(0.3, 2.15),
      at(0.6, 2.15),
      at(0.885, 1.35),
      at(0.442, 1.35),
    ], true),
    Paint()..color = const Color(0x80A8562E),
  );
  canvas.drawRect(
    box(-1.25, 1.25, 1.23, 1.35),
    Paint()..color = const Color(0x40000000),
  );
}

void _bananaPlant(Canvas canvas, Offset base, double s) {
  final top = base + Offset(0, -s * 1.15);
  canvas.drawLine(
    base,
    top,
    Paint()
      ..color = const Color(0xFF9DB86A)
      ..strokeWidth = s * 0.17
      ..strokeCap = StrokeCap.round,
  );
  for (final (x, y, dark) in const [
    (-0.95, 0.15, true),
    (0.95, 0.2, true),
    (-0.75, 0.75, false),
    (0.7, 0.8, false),
    (0.05, 1.1, true),
  ]) {
    final tip = top + Offset(x * s, -y * s);
    final side = Offset(y + 0.25, x) * s * 0.24;
    final middle = Offset.lerp(top, tip, 0.55)! + Offset(0, -s * 0.18);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(
          middle.dx + side.dx,
          middle.dy + side.dy,
          tip.dx,
          tip.dy,
        )
        ..quadraticBezierTo(
          middle.dx - side.dx,
          middle.dy - side.dy,
          top.dx,
          top.dy,
        ),
      Paint()..color = dark ? const Color(0xFF3F9147) : const Color(0xFF5BB052),
    );
  }
}

void _clothesline(Canvas canvas, Offset from, Offset to, double s) {
  final pole = Paint()
    ..color = const Color(0xFF8C6A3F)
    ..strokeWidth = s * 0.07;
  final a = from + Offset(0, -s * 1.5);
  final b = to + Offset(0, -s * 1.5);
  canvas
    ..drawLine(from, a, pole)
    ..drawLine(to, b, pole)
    ..drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFFEFE6D2)
        ..strokeWidth = s * 0.025,
    );
  const cloths = [0xFFD8415B, 0xFFF3C13A, 0xFF2E8F8A, 0xFFF2EFE6, 0xFF7A4FA3];
  final slot = (b.dx - a.dx) / cloths.length;
  for (var i = 0; i < cloths.length; i++) {
    final cloth = Rect.fromLTWH(
      a.dx + slot * (i + 0.14),
      a.dy,
      slot * 0.72,
      s * (i.isEven ? 0.72 : 0.52),
    );
    canvas.drawRect(cloth, Paint()..color = Color(cloths[i]));
    canvas.drawRect(
      Rect.fromLTWH(cloth.left, cloth.bottom - s * 0.12, cloth.width, s * 0.05),
      Paint()..color = const Color(0x80FFFFFF),
    );
  }
}

void _bambooFence(Canvas canvas, Rect area, double s) {
  final top = area.bottom - s * 0.55;
  for (var x = area.left; x < area.right; x += s * 0.2) {
    final isDark = ((x - area.left) / (s * 0.2)).round().isOdd;
    canvas.drawRect(
      Rect.fromLTRB(
        x,
        top - (isDark ? 0 : s * 0.06),
        x + s * 0.12,
        area.bottom,
      ),
      Paint()
        ..color = isDark ? const Color(0xFFB08A4C) : const Color(0xFFCBA562),
    );
  }
  for (final y in const [0.16, 0.38]) {
    canvas.drawRect(
      Rect.fromLTWH(area.left, area.bottom - s * y, area.width, s * 0.06),
      Paint()..color = const Color(0xFF8C6A3F),
    );
  }
}

/// Bulbs strung over the court, as for winter evening games.
void _bulbs(Canvas canvas, Rect area, double s) {
  const spans = 3;
  final width = area.width / spans;
  final y = area.bottom - s * 3.15;
  final wire = Paint()
    ..color = const Color(0xFF39434B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = s * 0.025;
  for (var i = 0; i < spans; i++) {
    final x = area.left + width * i;
    final sag = s * 0.75;
    canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + width / 2, y + sag, x + width, y),
      wire,
    );
    for (var j = 1; j < 7; j++) {
      final t = j / 7;
      final at = Offset(x + width * t, y + 2 * t * (1 - t) * sag + s * 0.08);
      canvas.drawCircle(at, s * 0.17, Paint()..color = const Color(0x40FFE58A));
      canvas.drawCircle(
        at,
        s * 0.075,
        Paint()..color = const Color(0xFFFFE27A),
      );
    }
  }
}

/// A soft hill or cliff top, [tall] above the bottom of [area].
void _hill(
  Canvas canvas,
  Rect area,
  double center,
  double wide,
  double tall,
  Color color,
) => canvas.drawOval(
  Rect.fromCenter(
    center: Offset(center, area.bottom),
    width: wide * 2,
    height: tall * 2,
  ),
  Paint()..color = color,
);

void _teaGarden(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  final w = area.width;
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(
      area,
      _gradient(area, const [Color(0xFF6BB2DF), Color(0xFFFFF3D6)]),
    );
  _hill(canvas, area, w * 0.2, s * 5, s * 3.6, const Color(0xFF9DCAB4));
  _hill(canvas, area, w * 0.75, s * 6, s * 4.1, const Color(0xFF86B79A));
  // Rows of clipped tea, the far ones smaller and paler.
  const rows = 8;
  for (var row = 0; row < rows; row++) {
    final near = row / (rows - 1);
    final y = area.bottom - s * (2.3 - near * 2.15);
    final size = s * (0.2 + near * 0.2);
    canvas.drawRect(
      Rect.fromLTRB(area.left, y, area.right, area.bottom),
      Paint()..color = const Color(0xFF7F6238),
    );
    final green = Color.lerp(
      const Color(0xFF86BE4E),
      const Color(0xFF3F8F3A),
      near,
    )!;
    for (
      var x = area.left + (row.isEven ? 0 : size);
      x < area.right + size;
      x += size * 1.7
    ) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: size * 2.1,
          height: size * 1.2,
        ),
        Paint()
          ..color = Color.lerp(
            green,
            const Color(0xFF2F7A35),
            random.nextDouble() * 0.4,
          )!,
      );
    }
  }
  for (final (x, size) in const [(0.1, 1.0), (0.36, 0.7), (0.9, 1.1)]) {
    _roundTree(canvas, Offset(w * x, area.bottom), s * size);
  }
  canvas.restore();
}

void _roundTree(Canvas canvas, Offset base, double s) {
  canvas.drawLine(
    base,
    base + Offset(0, -s * 1.7),
    Paint()
      ..color = const Color(0xFF7A5330)
      ..strokeWidth = s * 0.2,
  );
  for (final (x, y, dark) in const [
    (-0.5, 1.8, true),
    (0.5, 1.85, true),
    (0.0, 2.3, false),
  ]) {
    canvas.drawCircle(
      base + Offset(x * s, -y * s),
      s * 0.68,
      Paint()..color = dark ? const Color(0xFF3E8A3F) : const Color(0xFF63A347),
    );
  }
}

void _pine(
  Canvas canvas,
  Offset base,
  double s,
  Color color, {
  bool isSnowy = false,
}) {
  canvas.drawLine(
    base,
    base + Offset(0, -s * 0.6),
    Paint()
      ..color = const Color(0xFF5E422B)
      ..strokeWidth = s * 0.16,
  );
  void layer(double low, double wide, double high, Color fill) =>
      canvas.drawPath(
        Path()..addPolygon([
          base + Offset(-wide * s, -low * s),
          base + Offset(0, -high * s),
          base + Offset(wide * s, -low * s),
        ], true),
        Paint()..color = fill,
      );
  for (var i = 0; i < 4; i++) {
    final low = 0.4 + i * 0.52;
    final wide = 0.78 - i * 0.16;
    layer(low, wide, low + 0.95, color);
    if (isSnowy) {
      layer(low + 0.42, wide * 0.56, low + 0.97, const Color(0xFFF7FBFF));
    }
  }
}

void _forest(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(
      area,
      _gradient(area, const [Color(0xFF5FA6B5), Color(0xFFFFF0C2)]),
    );
  for (final (size, color) in const [
    (1.7, Color(0xFF8DB8A0)),
    (1.4, Color(0xFF548A68)),
    (1.05, Color(0xFF2C6442)),
  ]) {
    for (
      var x = area.left;
      x < area.right + s;
      x += s * (0.6 + random.nextDouble() * 0.5)
    ) {
      final tall = s * size * (0.85 + random.nextDouble() * 0.35);
      _pine(canvas, Offset(x, area.bottom), tall, color);
    }
  }
  // Bushes hide the gaps between the trunks.
  for (var x = area.left; x < area.right + s; x += s * 0.4) {
    canvas.drawCircle(
      Offset(x, area.bottom),
      s * (0.3 + random.nextDouble() * 0.15),
      Paint()..color = const Color(0xFF2C5A36),
    );
  }
  // Sunlight falling between the trees.
  for (final x in const [0.22, 0.5, 0.74]) {
    canvas.drawPath(
      Path()..addPolygon([
        Offset(area.width * x, area.top),
        Offset(area.width * x + s * 0.7, area.top),
        Offset(area.width * x - s * 0.6, area.bottom),
        Offset(area.width * x - s * 2.2, area.bottom),
      ], true),
      _gradient(area, const [Color(0x47FFF3C0), Color(0x00FFF3C0)]),
    );
  }
  canvas.restore();
}

void _waterfall(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  final w = area.width;
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(
      area,
      _gradient(area, const [Color(0xFF55A6DA), Color(0xFFE6F7F4)]),
    );
  final top = area.bottom - s * 3.3;
  for (var x = area.left; x < area.right; x += s * 0.7) {
    final y = top + s * (random.nextDouble() * 0.5 - 0.3);
    canvas
      ..drawRect(
        Rect.fromLTRB(x, y, x + s * 0.72, area.bottom),
        Paint()
          ..color = Color.lerp(
            const Color(0xFF6D7672),
            const Color(0xFF4E5856),
            random.nextDouble(),
          )!,
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(x + s * 0.35, y),
          width: s * 1.1,
          height: s * 0.5,
        ),
        Paint()..color = const Color(0xFF4F9B45),
      );
  }
  final fall = Rect.fromLTRB(w * 0.5 - s, top, w * 0.5 + s, area.bottom);
  canvas.drawRect(
    fall,
    _gradient(fall, const [Color(0xFF8FD3EC), Color(0xFFF1FCFF)]),
  );
  for (var i = 0; i < 16; i++) {
    final x = fall.left + random.nextDouble() * fall.width;
    canvas.drawLine(
      Offset(x, fall.top),
      Offset(x, fall.bottom),
      Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = s * (0.02 + random.nextDouble() * 0.05),
    );
  }
  final pool = Rect.fromLTRB(
    area.left,
    area.bottom - s * 0.45,
    area.right,
    area.bottom,
  );
  canvas.drawRect(
    pool,
    _gradient(pool, const [Color(0xFF8AD8E3), Color(0xFF2E93A8)]),
  );
  for (var i = 0; i < 14; i++) {
    canvas.drawCircle(
      Offset(
        w * 0.5 + (random.nextDouble() - 0.5) * s * 2.8,
        pool.top + random.nextDouble() * s * 0.12,
      ),
      s * (0.1 + random.nextDouble() * 0.15),
      Paint()..color = const Color(0xD9FFFFFF),
    );
  }
  const trunk = Color(0xFF7A5B3C);
  const leaf = Color(0xFF2F7A3E);
  _palm(
    canvas,
    Offset(w * 0.08, area.bottom),
    s,
    0.8,
    trunk: trunk,
    leaf: leaf,
  );
  _palm(
    canvas,
    Offset(w * 0.92, area.bottom),
    s * 1.05,
    -0.8,
    trunk: trunk,
    leaf: leaf,
  );
  canvas.restore();
}

void _snow(Canvas canvas, CourtView view, Rect area, math.Random random) {
  final s = view.scale;
  final w = area.width;
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(
      area,
      _gradient(area, const [Color(0xFF5B9BD6), Color(0xFFFFE9D6)]),
    );
  for (final (x, wide, tall) in const [
    (0.08, 2.6, 3.0),
    (0.62, 2.7, 3.2),
    (0.32, 3.0, 3.9),
    (0.9, 3.0, 4.1),
  ]) {
    final peak = Offset(w * x, area.bottom - tall * s);
    Offset down(double side, double part) =>
        peak + Offset(side * wide * s * part, tall * s * part);
    canvas
      ..drawPath(
        Path()..addPolygon([down(-1, 1), peak, down(1, 1)], true),
        Paint()..color = const Color(0xFF7890AE),
      )
      ..drawPath(
        Path()..addPolygon([
          down(-1, 0.45),
          peak,
          down(1, 0.45),
          down(0.5, 0.36),
          down(0.12, 0.5),
          down(-0.4, 0.37),
        ], true),
        Paint()..color = const Color(0xFFFAFDFF),
      );
  }
  _hill(canvas, area, w * 0.25, s * 5, s * 1.1, const Color(0xFFDCE9F5));
  _hill(canvas, area, w * 0.8, s * 6, s * 1.3, const Color(0xFFE6F0F9));
  for (var x = area.left; x < area.right + s; x += s * 1.25) {
    _pine(
      canvas,
      Offset(x + random.nextDouble() * s * 0.5, area.bottom),
      s * (0.7 + random.nextDouble() * 0.4),
      const Color(0xFF2F6B52),
      isSnowy: true,
    );
  }
  for (var i = 0; i < 90; i++) {
    canvas.drawCircle(
      Offset(random.nextDouble() * w, random.nextDouble() * area.height),
      s * (0.012 + random.nextDouble() * 0.02),
      Paint()..color = const Color(0xCCFFFFFF),
    );
  }
  canvas.restore();
}
