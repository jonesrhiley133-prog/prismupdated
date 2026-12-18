import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Hand-drawn icon scenes: a themed backdrop, the Prism mark in the middle,
/// and decorations that sit on the Prism itself (a snow cap on its peak,
/// lights along its edges, a lantern hanging from its base...). Everything
/// is drawn in code; nothing is an emoji.
///
/// The Prism is always the same glass pyramid as the original icon, so every
/// design reads as Prism at a glance.

// ── Prism geometry ─────────────────────────────────────────────────────

/// Where the Prism sits on an [s]×[s] icon, with its corners measured from
/// the logo artwork (1024 px source).
class PrismGeo {
  PrismGeo(this.s, {double scale = 0.56, double cy = 0.535, double cx = 0.5})
    : size = s * scale,
      center = Offset(s * cx, s * cy);
  final double s;
  final double size;
  final Offset center;

  Offset p(double x, double y) => Offset(
    center.dx + (x - 512) / 1024 * size,
    center.dy + (y - 512) / 1024 * size,
  );

  Offset get apex => p(520, 192);
  Offset get left => p(196, 728);
  Offset get front => p(612, 808);
  Offset get right => p(830, 674);
  Offset get back => p(445, 610);
  Rect get rect => Rect.fromCenter(center: center, width: size, height: size);

  /// One percent of the Prism's drawn size.
  double get u => size / 100;

  Path get leftFace => Path()
    ..moveTo(apex.dx, apex.dy)
    ..lineTo(left.dx, left.dy)
    ..lineTo(front.dx, front.dy)
    ..close();
  Path get rightFace => Path()
    ..moveTo(apex.dx, apex.dy)
    ..lineTo(front.dx, front.dy)
    ..lineTo(right.dx, right.dy)
    ..close();
  Path get outline => Path()
    ..moveTo(apex.dx, apex.dy)
    ..lineTo(left.dx, left.dy)
    ..lineTo(front.dx, front.dy)
    ..lineTo(right.dx, right.dy)
    ..close();
}

Offset _lerp(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;

double _rnd(int seed, int i) {
  var h = seed * 374761393 + i * 668265263;
  h = (h ^ (h >> 13)) * 1274126177;
  return ((h ^ (h >> 16)) & 0xffff) / 0xffff;
}

Color _c(int v) => Color(v);
Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Paint _fill(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
Paint _glow(Color c, double r) => Paint()
  ..color = c
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, r);

// ── Drawing the Prism ──────────────────────────────────────────────────

/// Draws the Prism mark: a soft shadow, an optional glow, then the glass
/// pyramid. [tint] multiplies the glass colour (white keeps it as is).
void drawScenePrism(
  Canvas c,
  PrismGeo g,
  ui.Image? logo, {
  Color tint = const Color(0xFFFFFFFF),
  Color? glow,
  String mode = 'color',
  Color? solid,
}) {
  final u = g.u;
  // Ground shadow so the Prism sits in its scene.
  c.drawOval(
    Rect.fromCenter(
      center: _lerp(g.left, g.right, 0.5) + Offset(0, u * 6),
      width: g.size * 0.78,
      height: g.size * 0.16,
    ),
    _glow(const Color(0x55000000), u * 4),
  );
  if (glow != null) {
    c.drawCircle(
      g.center + Offset(0, u * 6),
      g.size * 0.42,
      _glow(glow.withValues(alpha: 0.55), u * 16),
    );
  }
  if (logo == null) {
    _fallbackPrism(c, g, tint: solid ?? tint, flat: solid != null);
    return;
  }
  final src = Rect.fromLTWH(
    0,
    0,
    logo.width.toDouble(),
    logo.height.toDouble(),
  );
  final paint = Paint()..filterQuality = FilterQuality.high;
  if (solid != null) {
    paint.colorFilter = ColorFilter.mode(solid, BlendMode.srcIn);
  } else if (tint != const Color(0xFFFFFFFF)) {
    paint.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
  }
  if (mode == 'pixel') {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      logo,
      src,
      const Rect.fromLTWH(0, 0, 22, 22),
      paint..filterQuality = FilterQuality.medium,
    );
    final tiny = rec.endRecording().toImageSync(22, 22);
    c.drawImageRect(
      tiny,
      const Rect.fromLTWH(0, 0, 22, 22),
      g.rect,
      Paint()..filterQuality = FilterQuality.none,
    );
    tiny.dispose();
    return;
  }
  if (mode == 'outline') {
    c.drawPath(g.outline, _line(tint, u * 2.2));
    c.drawLine(g.apex, g.front, _line(tint, u * 2.2));
    return;
  }
  c.drawImageRect(logo, src, g.rect, paint);
}

void _fallbackPrism(Canvas c, PrismGeo g, {required Color tint, bool flat = false}) {
  final u = g.u;
  final l = _mix(const Color(0xFFFFFFFF), tint, 0.25);
  c.drawPath(
    g.leftFace,
    _fill((flat ? tint : _mix(l, const Color(0xFFDCE3F5), 0.3)).withValues(alpha: 0.92)),
  );
  c.drawPath(
    g.rightFace,
    _fill((flat ? tint : _mix(l, const Color(0xFFC9D2EE), 0.45)).withValues(alpha: 0.92)),
  );
  final edge = _line(flat ? tint : const Color(0xFFFFFFFF), u * 1.6);
  c.drawPath(g.outline, edge);
  c.drawLine(g.apex, g.front, edge);
}

// ── Small shapes ───────────────────────────────────────────────────────

Path _star(Offset o, double r, {int points = 5, double inner = 0.45}) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final a = -math.pi / 2 + i * math.pi / points;
    final rr = i.isEven ? r : r * inner;
    final pt = o + Offset(math.cos(a) * rr, math.sin(a) * rr);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

Path _heart(Offset o, double r) => Path()
  ..moveTo(o.dx, o.dy + r * 0.9)
  ..cubicTo(o.dx - r * 1.4, o.dy, o.dx - r * 0.8, o.dy - r, o.dx, o.dy - r * 0.35)
  ..cubicTo(o.dx + r * 0.8, o.dy - r, o.dx + r * 1.4, o.dy, o.dx, o.dy + r * 0.9)
  ..close();

void _sparkle(Canvas c, Offset o, double r, Color col) {
  final p = Path()
    ..moveTo(o.dx, o.dy - r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
    ..close();
  c.drawPath(p, _fill(col));
}

void _stars(Canvas c, double s, int n, Color col, int seed, {double maxY = 0.6}) {
  for (var i = 0; i < n; i++) {
    final o = Offset(_rnd(seed, i) * s, _rnd(seed, i + 99) * s * maxY);
    final r = s * (0.003 + _rnd(seed, i + 7) * 0.006);
    c.drawCircle(o, r, _fill(col.withValues(alpha: 0.5 + _rnd(seed, i + 3) * 0.5)));
  }
  for (var i = 0; i < 3; i++) {
    _sparkle(
      c,
      Offset(s * (0.2 + 0.3 * i + _rnd(seed, i + 40) * 0.1), s * (0.14 + _rnd(seed, i + 41) * 0.2)),
      s * 0.018,
      col,
    );
  }
}

void _sky(Canvas c, double s, List<Color> cs) => c.drawRect(
  Rect.fromLTWH(0, 0, s, s),
  Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: cs,
    ).createShader(Rect.fromLTWH(0, 0, s, s)),
);

void _hills(Canvas c, double s, double y, Color col, {double amp = 0.05, int seed = 1}) {
  final p = Path()..moveTo(0, s);
  p.lineTo(0, s * y);
  const n = 4;
  for (var i = 0; i < n; i++) {
    final x0 = s * i / n, x1 = s * (i + 1) / n;
    final h = s * (y - amp * (0.4 + _rnd(seed, i)));
    p.quadraticBezierTo((x0 + x1) / 2, h, x1, s * (y + (_rnd(seed, i + 5) - 0.5) * amp * 0.6));
  }
  p
    ..lineTo(s, s)
    ..close();
  c.drawPath(p, _fill(col));
}

void _pine(Canvas c, Offset base, double h, Color col, {Color? snow}) {
  final w = h * 0.55;
  for (var i = 0; i < 3; i++) {
    final top = base.dy - h + i * h * 0.26;
    final bw = w * (0.55 + i * 0.22);
    final bot = top + h * 0.42;
    final tier = Path()
      ..moveTo(base.dx, top)
      ..lineTo(base.dx + bw / 2, bot)
      ..lineTo(base.dx - bw / 2, bot)
      ..close();
    c.drawPath(tier, _fill(col));
    if (snow != null) {
      c.drawPath(
        Path()
          ..moveTo(base.dx, top)
          ..lineTo(base.dx + bw * 0.16, top + h * 0.1)
          ..lineTo(base.dx - bw * 0.16, top + h * 0.1)
          ..close(),
        _fill(snow),
      );
    }
  }
  c.drawRect(
    Rect.fromLTWH(base.dx - w * 0.07, base.dy - h * 0.06, w * 0.14, h * 0.08),
    _fill(_mix(col, const Color(0xFF3B2414), 0.6)),
  );
}

void _snowfall(Canvas c, double s, int n, int seed, {Color col = const Color(0xFFFFFFFF)}) {
  for (var i = 0; i < n; i++) {
    c.drawCircle(
      Offset(_rnd(seed, i) * s, _rnd(seed, i + 300) * s),
      s * (0.003 + _rnd(seed, i + 600) * 0.006),
      _fill(col.withValues(alpha: 0.55 + _rnd(seed, i + 9) * 0.45)),
    );
  }
}

void _moon(Canvas c, Offset o, double r, Color col, Color sky, {bool crescent = false}) {
  c.drawCircle(o, r * 1.9, _glow(col.withValues(alpha: 0.35), r * 0.8));
  c.drawCircle(o, r, _fill(col));
  if (crescent) {
    c.drawCircle(o + Offset(r * 0.45, -r * 0.2), r * 0.88, _fill(sky));
  } else {
    final crater = _fill(_mix(col, const Color(0xFF000000), 0.08));
    c.drawCircle(o + Offset(-r * 0.3, -r * 0.2), r * 0.18, crater);
    c.drawCircle(o + Offset(r * 0.25, r * 0.3), r * 0.13, crater);
  }
}

void _cloud(Canvas c, Offset o, double w, Color col) {
  final p = Paint()..color = col;
  c.drawOval(Rect.fromCenter(center: o, width: w, height: w * 0.34), p);
  c.drawCircle(o + Offset(-w * 0.16, -w * 0.12), w * 0.17, p);
  c.drawCircle(o + Offset(w * 0.1, -w * 0.16), w * 0.21, p);
}

void _bat(Canvas c, Offset o, double w, Color col) {
  final p = Path()
    ..moveTo(o.dx, o.dy)
    ..quadraticBezierTo(o.dx - w * 0.25, o.dy - w * 0.28, o.dx - w * 0.5, o.dy - w * 0.12)
    ..quadraticBezierTo(o.dx - w * 0.38, o.dy - w * 0.02, o.dx - w * 0.34, o.dy + w * 0.1)
    ..quadraticBezierTo(o.dx - w * 0.22, o.dy, o.dx - w * 0.14, o.dy + w * 0.1)
    ..quadraticBezierTo(o.dx - w * 0.06, o.dy + w * 0.02, o.dx, o.dy + w * 0.12)
    ..quadraticBezierTo(o.dx + w * 0.06, o.dy + w * 0.02, o.dx + w * 0.14, o.dy + w * 0.1)
    ..quadraticBezierTo(o.dx + w * 0.22, o.dy, o.dx + w * 0.34, o.dy + w * 0.1)
    ..quadraticBezierTo(o.dx + w * 0.38, o.dy - w * 0.02, o.dx + w * 0.5, o.dy - w * 0.12)
    ..quadraticBezierTo(o.dx + w * 0.25, o.dy - w * 0.28, o.dx, o.dy)
    ..close();
  c.drawPath(p, _fill(col));
  c.drawCircle(o + Offset(0, -w * 0.02), w * 0.07, _fill(col));
}

Path _leafPath(Offset o, double r, double angle) {
  final p = Path()
    ..moveTo(0, -r)
    ..quadraticBezierTo(r * 0.7, -r * 0.2, 0, r)
    ..quadraticBezierTo(-r * 0.7, -r * 0.2, 0, -r)
    ..close();
  final m = Matrix4Lite.rotate(angle, o);
  return p.transform(m);
}

/// A five-lobed maple leaf.
Path _maple(Offset o, double r, double angle) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final rr = i.isEven ? r : r * 0.48;
    final pt = Offset(math.cos(a) * rr, math.sin(a) * rr);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  p.close();
  p.addRect(Rect.fromLTWH(-r * 0.05, 0, r * 0.1, r * 1.1));
  return p.transform(Matrix4Lite.rotate(angle, o));
}

void _flower(Canvas c, Offset o, double r, Color petal, Color heart, {int petals = 5}) {
  for (var i = 0; i < petals; i++) {
    final a = i * 2 * math.pi / petals;
    c.drawCircle(o + Offset(math.cos(a) * r * 0.55, math.sin(a) * r * 0.55), r * 0.45, _fill(petal));
  }
  c.drawCircle(o, r * 0.3, _fill(heart));
}

void _firework(Canvas c, Offset o, double r, Color col, int seed) {
  const n = 14;
  for (var i = 0; i < n; i++) {
    final a = i * 2 * math.pi / n + _rnd(seed, i) * 0.2;
    final r0 = r * 0.25, r1 = r * (0.8 + _rnd(seed, i + 3) * 0.2);
    c.drawLine(
      o + Offset(math.cos(a) * r0, math.sin(a) * r0),
      o + Offset(math.cos(a) * r1, math.sin(a) * r1),
      _line(col, r * 0.05),
    );
    c.drawCircle(o + Offset(math.cos(a) * r1 * 1.08, math.sin(a) * r1 * 1.08), r * 0.04, _fill(col));
  }
  c.drawCircle(o, r * 0.5, _glow(col.withValues(alpha: 0.35), r * 0.3));
}

void _confetti(Canvas c, double s, List<Color> cols, int seed, int n) {
  for (var i = 0; i < n; i++) {
    final o = Offset(_rnd(seed, i) * s, _rnd(seed, i + 50) * s);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(_rnd(seed, i + 9) * math.pi);
    c.drawRect(
      Rect.fromCenter(center: Offset.zero, width: s * 0.022, height: s * 0.009),
      _fill(cols[i % cols.length]),
    );
    c.restore();
  }
}

/// A round Chinese-style lantern hanging from [top].
void _lantern(Canvas c, Offset top, double r, Color body, Color gold, {double string = 0}) {
  if (string > 0) c.drawLine(top, top + Offset(0, string), _line(gold, r * 0.08));
  final o = top + Offset(0, string + r);
  c.drawCircle(o, r * 1.6, _glow(body.withValues(alpha: 0.45), r * 0.7));
  c.drawRect(Rect.fromCenter(center: o - Offset(0, r * 0.82), width: r * 0.8, height: r * 0.22), _fill(gold));
  c.drawOval(Rect.fromCenter(center: o, width: r * 2.1, height: r * 1.7), _fill(body));
  final rib = _line(_mix(body, const Color(0xFF000000), 0.25), r * 0.06);
  c.drawOval(Rect.fromCenter(center: o, width: r * 1.1, height: r * 1.7), rib);
  c.drawLine(o - Offset(0, r * 0.85), o + Offset(0, r * 0.85), rib);
  c.drawRect(Rect.fromCenter(center: o + Offset(0, r * 0.82), width: r * 0.8, height: r * 0.22), _fill(gold));
  for (var i = -1; i <= 1; i++) {
    c.drawLine(o + Offset(i * r * 0.15, r * 0.95), o + Offset(i * r * 0.15, r * 1.6), _line(gold, r * 0.07));
  }
}

/// An oil lamp (diya) with its flame.
void _diya(Canvas c, Offset o, double r, Color clay, Color flame) {
  c.drawCircle(o - Offset(0, r * 0.9), r * 0.9, _glow(flame.withValues(alpha: 0.6), r * 0.6));
  final bowl = Path()
    ..moveTo(o.dx - r, o.dy - r * 0.2)
    ..quadraticBezierTo(o.dx, o.dy + r * 0.9, o.dx + r * 1.2, o.dy - r * 0.35)
    ..lineTo(o.dx + r * 0.9, o.dy - r * 0.18)
    ..close();
  c.drawPath(bowl, _fill(clay));
  c.drawLine(o + Offset(-r * 0.8, -r * 0.1), o + Offset(r * 0.7, -r * 0.12), _line(const Color(0xFFFFD27A), r * 0.12));
  _flame(c, o + Offset(r * 0.6, -r * 0.35), r * 0.6, flame);
}

void _flame(Canvas c, Offset base, double h, Color col) {
  c.drawCircle(base - Offset(0, h * 0.4), h * 0.6, _glow(col.withValues(alpha: 0.6), h * 0.4));
  final p = Path()
    ..moveTo(base.dx, base.dy - h)
    ..quadraticBezierTo(base.dx + h * 0.45, base.dy - h * 0.3, base.dx, base.dy)
    ..quadraticBezierTo(base.dx - h * 0.45, base.dy - h * 0.3, base.dx, base.dy - h)
    ..close();
  c.drawPath(p, _fill(col));
  c.drawPath(
    Path()
      ..moveTo(base.dx, base.dy - h * 0.55)
      ..quadraticBezierTo(base.dx + h * 0.2, base.dy - h * 0.15, base.dx, base.dy)
      ..quadraticBezierTo(base.dx - h * 0.2, base.dy - h * 0.15, base.dx, base.dy - h * 0.55)
      ..close(),
    _fill(const Color(0xFFFFF4C2)),
  );
}

void _candle(Canvas c, Offset base, double h, double w, Color wax, Color flame) {
  c.drawRect(Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h), _fill(wax));
  c.drawRect(
    Rect.fromLTWH(base.dx - w / 2, base.dy - h, w * 0.3, h),
    _fill(const Color(0x33FFFFFF)),
  );
  _flame(c, base - Offset(0, h + w * 0.1), w * 1.5, flame);
}

/// A string of bunting/papel picado flags hanging between two points.
void _bunting(Canvas c, Offset a, Offset b, double sag, List<Color> cols, {bool cut = false}) {
  final ctrl = _lerp(a, b, 0.5) + Offset(0, sag * 2);
  final path = Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
  c.drawPath(path, _line(const Color(0xCCFFFFFF), (b - a).distance * 0.006));
  const n = 7;
  final w = (b - a).distance / n;
  for (var i = 0; i < n; i++) {
    final t = (i + 0.5) / n;
    final pt = _quad(a, ctrl, b, t);
    final col = cols[i % cols.length];
    if (cut) {
      final r = Rect.fromLTWH(pt.dx - w * 0.42, pt.dy, w * 0.84, w * 0.95);
      c.drawRect(r, _fill(col));
      final hole = _fill(const Color(0x55000000));
      c.drawCircle(r.center, w * 0.14, hole);
      c.drawPath(
        Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left + r.width * 0.25, r.bottom - w * 0.18)
          ..lineTo(r.left + r.width * 0.5, r.bottom)
          ..lineTo(r.left + r.width * 0.75, r.bottom - w * 0.18)
          ..lineTo(r.right, r.bottom),
        _line(const Color(0x55000000), w * 0.04),
      );
    } else {
      c.drawPath(
        Path()
          ..moveTo(pt.dx - w * 0.4, pt.dy)
          ..lineTo(pt.dx + w * 0.4, pt.dy)
          ..lineTo(pt.dx, pt.dy + w * 0.9)
          ..close(),
        _fill(col),
      );
    }
  }
}

Offset _quad(Offset a, Offset c, Offset b, double t) {
  final u = 1 - t;
  return a * (u * u) + c * (2 * u * t) + b * (t * t);
}

void _rays(Canvas c, Offset o, double r, int n, Color col, {double turn = 0}) {
  for (var i = 0; i < n; i++) {
    final a0 = turn + i * 2 * math.pi / n;
    final a1 = a0 + math.pi / n;
    c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a0) * r, o.dy + math.sin(a0) * r)
        ..lineTo(o.dx + math.cos(a1) * r, o.dy + math.sin(a1) * r)
        ..close(),
      _fill(col),
    );
  }
}

void _clover(Canvas c, Offset o, double r, Color col) {
  for (var i = 0; i < 3; i++) {
    final a = -math.pi / 2 + i * 2 * math.pi / 3;
    c.drawPath(_heart(o + Offset(math.cos(a) * r * 0.5, math.sin(a) * r * 0.5), r * 0.55).transform(Matrix4Lite.rotate(a + math.pi / 2, o + Offset(math.cos(a) * r * 0.5, math.sin(a) * r * 0.5))), _fill(col));
  }
  c.drawLine(o, o + Offset(r * 0.3, r * 1.1), _line(col, r * 0.14));
}

void _egg(Canvas c, Offset o, double r, Color a, Color b) {
  final rect = Rect.fromCenter(center: o, width: r * 1.5, height: r * 2);
  c.save();
  c.clipPath(Path()..addOval(rect));
  c.drawRect(rect, _fill(a));
  for (var i = 0; i < 3; i++) {
    final y = rect.top + rect.height * (0.3 + i * 0.22);
    final zig = Path()..moveTo(rect.left, y);
    for (var k = 0; k <= 6; k++) {
      zig.lineTo(rect.left + rect.width * k / 6, y + (k.isEven ? 0 : r * 0.18));
    }
    c.drawPath(zig, _line(b, r * 0.12));
  }
  c.restore();
}

void _wave(Canvas c, double s, double y, double amp, Color col, {double phase = 0}) {
  final p = Path()..moveTo(0, s);
  p.lineTo(0, s * y);
  for (var i = 0; i <= 8; i++) {
    final x = s * i / 8;
    p.lineTo(x, s * y + math.sin(i * 0.9 + phase) * amp * s);
  }
  p
    ..lineTo(s, s)
    ..close();
  c.drawPath(p, _fill(col));
}

void _rain(Canvas c, double s, int n, Color col, int seed) {
  for (var i = 0; i < n; i++) {
    final o = Offset(_rnd(seed, i) * s, _rnd(seed, i + 77) * s);
    c.drawLine(o, o + Offset(-s * 0.012, s * 0.05), _line(col, s * 0.005));
  }
}

void _skyline(Canvas c, double s, double y, Color col, {bool domes = false, int seed = 3}) {
  final p = Path()..moveTo(0, s);
  var x = 0.0;
  var i = 0;
  while (x < s) {
    final w = s * (0.06 + _rnd(seed, i) * 0.07);
    final h = s * (0.06 + _rnd(seed, i + 9) * 0.12);
    p.lineTo(x, s * y - h);
    if (domes && i % 3 == 1) {
      p.arcToPoint(Offset(x + w, s * y - h), radius: Radius.circular(w / 2));
      // a slender minaret
      p.lineTo(x + w, s * y - h - s * 0.05);
      p.lineTo(x + w + s * 0.01, s * y - h - s * 0.07);
      p.lineTo(x + w + s * 0.02, s * y - h - s * 0.05);
      p.lineTo(x + w + s * 0.02, s * y - h);
      x += s * 0.02;
    } else {
      p.lineTo(x + w, s * y - h);
    }
    x += w;
    i++;
  }
  p
    ..lineTo(s, s)
    ..close();
  c.drawPath(p, _fill(col));
}

void _mountains(Canvas c, double s, double y, Color col, Color snow, int seed) {
  for (var i = 0; i < 3; i++) {
    final cx = s * (0.1 + i * 0.4 + _rnd(seed, i) * 0.1);
    final h = s * (0.22 + _rnd(seed, i + 4) * 0.12);
    final w = s * 0.42;
    final peak = Offset(cx, s * y - h);
    c.drawPath(
      Path()
        ..moveTo(cx - w, s * y)
        ..lineTo(peak.dx, peak.dy)
        ..lineTo(cx + w, s * y)
        ..close(),
      _fill(col),
    );
    c.drawPath(
      Path()
        ..moveTo(peak.dx, peak.dy)
        ..lineTo(peak.dx + w * 0.22, peak.dy + h * 0.24)
        ..lineTo(peak.dx + w * 0.08, peak.dy + h * 0.2)
        ..lineTo(peak.dx, peak.dy + h * 0.28)
        ..lineTo(peak.dx - w * 0.1, peak.dy + h * 0.2)
        ..lineTo(peak.dx - w * 0.22, peak.dy + h * 0.24)
        ..close(),
      _fill(snow),
    );
  }
  c.drawRect(Rect.fromLTWH(0, s * y, s, s), _fill(col));
}

/// Light rays and a rainbow fanning out of the Prism (refraction).
void _refraction(Canvas c, PrismGeo g, double s, {double alpha = 0.85}) {
  final from = _lerp(g.apex, g.right, 0.55);
  const cols = [
    Color(0xFFFF3B3B),
    Color(0xFFFF9F1C),
    Color(0xFFFFE14D),
    Color(0xFF3DDC84),
    Color(0xFF3A86FF),
    Color(0xFF8338EC),
  ];
  for (var i = 0; i < cols.length; i++) {
    final a = -0.12 + i * 0.07;
    final w = s * 0.045;
    final end = from + Offset(math.cos(a) * s * 0.7, math.sin(a) * s * 0.7);
    c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(end.dx, end.dy - w / 2)
        ..lineTo(end.dx, end.dy + w / 2)
        ..close(),
      _fill(cols[i].withValues(alpha: alpha)),
    );
  }
  final into = _lerp(g.apex, g.left, 0.5);
  c.drawLine(Offset(-s * 0.05, into.dy + s * 0.06), into, _line(const Color(0xEEFFFFFF), s * 0.012));
}

// ── Decorations on the Prism ───────────────────────────────────────────

/// Draws [draw] scaled by [k] about [anchor] (so peak decorations grow
/// without drifting off the peak).
void _scaled(Canvas c, Offset anchor, double k, void Function() draw) {
  c.save();
  c.translate(anchor.dx, anchor.dy);
  c.scale(k);
  c.translate(-anchor.dx, -anchor.dy);
  draw();
  c.restore();
}

/// Bulbs strung along the Prism's edges.
void _stringLights(Canvas c, PrismGeo g, List<Color> cols, {bool base = true}) {
  final u = g.u;
  final wire = _line(const Color(0xFF1F3B2A), u * 0.8);
  final edges = [
    (g.apex, g.left),
    (g.apex, g.front),
    (g.apex, g.right),
    if (base) (g.left, g.front),
    if (base) (g.front, g.right),
  ];
  var k = 0;
  for (final (a, b) in edges) {
    final mid = _lerp(a, b, 0.5) + Offset(0, u * 2.4);
    c.drawPath(Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy), wire);
    for (var i = 1; i < 5; i++) {
      final pt = _quad(a, mid, b, i / 5);
      final col = cols[k++ % cols.length];
      c.drawCircle(pt + Offset(0, u * 1.8), u * 3.2, _glow(col.withValues(alpha: 0.7), u * 2.2));
      c.drawOval(Rect.fromCenter(center: pt + Offset(0, u * 1.8), width: u * 2.4, height: u * 3.2), _fill(col));
    }
  }
}

/// A cap of snow on the Prism's peak, with drips down each edge.
void _snowCap(Canvas c, PrismGeo g) {
  final u = g.u;
  final a = g.apex;
  final l = _lerp(a, g.left, 0.26), f = _lerp(a, g.front, 0.24), r = _lerp(a, g.right, 0.27);
  final p = Path()
    ..moveTo(a.dx, a.dy - u * 2.5)
    ..quadraticBezierTo(a.dx - u * 6, a.dy, l.dx - u * 2, l.dy)
    ..quadraticBezierTo(l.dx + u * 3, l.dy + u * 6, _lerp(l, f, 0.5).dx, _lerp(l, f, 0.5).dy + u * 1)
    ..quadraticBezierTo(f.dx - u * 2, f.dy + u * 7, f.dx + u * 1, f.dy + u * 1)
    ..quadraticBezierTo(_lerp(f, r, 0.5).dx, _lerp(f, r, 0.5).dy + u * 5, r.dx + u * 2, r.dy)
    ..quadraticBezierTo(a.dx + u * 6, a.dy, a.dx, a.dy - u * 2.5)
    ..close();
  c.drawPath(p.shift(Offset(0, u * 0.8)), _fill(const Color(0x33203050)));
  c.drawPath(p, _fill(const Color(0xFFFDFEFF)));
  c.drawCircle(a + Offset(-u * 2, u * 3), u * 1.4, _fill(const Color(0xFFDDEBFA)));
}

void _icicles(Canvas c, PrismGeo g) {
  final u = g.u;
  for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
    for (var i = 1; i < 6; i++) {
      final pt = _lerp(a, b, i / 6);
      final h = u * (4 + (i * 37 % 5));
      c.drawPath(
        Path()
          ..moveTo(pt.dx - u * 1.3, pt.dy)
          ..lineTo(pt.dx + u * 1.3, pt.dy)
          ..lineTo(pt.dx, pt.dy + h)
          ..close(),
        _fill(const Color(0xE6E8F6FF)),
      );
    }
  }
}

void _topStar(Canvas c, PrismGeo g, Color col, {double size = 7}) {
  final u = g.u;
  final o = g.apex - Offset(0, u * size * 0.8);
  c.drawCircle(o, u * size * 1.6, _glow(col.withValues(alpha: 0.7), u * size * 0.8));
  c.drawPath(_star(o, u * size), _fill(col));
  c.drawPath(_star(o, u * size * 0.45), _fill(const Color(0xAAFFFFFF)));
}

/// Baubles hanging from the Prism's base edge.
void _baubles(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  var k = 0;
  for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
    for (final t in [0.3, 0.7]) {
      final top = _lerp(a, b, t);
      final len = u * (5 + (k % 2) * 4);
      final o = top + Offset(0, len + u * 4);
      final col = cols[k++ % cols.length];
      c.drawLine(top, top + Offset(0, len), _line(const Color(0xFFE8C55A), u * 0.6));
      c.drawRect(Rect.fromCenter(center: top + Offset(0, len), width: u * 2.2, height: u * 1.4), _fill(const Color(0xFFE8C55A)));
      c.drawCircle(o, u * 4, _fill(col));
      c.drawCircle(o + Offset(-u * 1.3, -u * 1.3), u * 1.1, _fill(const Color(0x88FFFFFF)));
    }
  }
}

/// A gift ribbon wrapped over the Prism with a bow at the peak.
void _giftRibbon(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final shade = _mix(col, const Color(0xFF000000), 0.3);
  final light = _mix(col, const Color(0xFFFFFFFF), 0.4);
  Path quad(Offset a, Offset b, Offset c2, Offset d) => Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(c2.dx, c2.dy)
    ..lineTo(d.dx, d.dy)
    ..close();
  // A flat ribbon lying on the two front faces: one band straight down the
  // front ridge, one band wrapped around the middle. The left face is in
  // shadow, so its half of each band is darker, like real satin.
  const w = 0.16;
  final ridgeL = Path()
    ..moveTo(g.apex.dx, g.apex.dy)
    ..lineTo(_lerp(g.front, g.left, w).dx, _lerp(g.front, g.left, w).dy)
    ..lineTo(g.front.dx, g.front.dy)
    ..close();
  final ridgeR = Path()
    ..moveTo(g.apex.dx, g.apex.dy)
    ..lineTo(g.front.dx, g.front.dy)
    ..lineTo(_lerp(g.front, g.right, w).dx, _lerp(g.front, g.right, w).dy)
    ..close();
  const t1 = 0.56, t2 = 0.7;
  final wrapL = quad(_lerp(g.apex, g.left, t1), _lerp(g.apex, g.front, t1), _lerp(g.apex, g.front, t2), _lerp(g.apex, g.left, t2));
  final wrapR = quad(_lerp(g.apex, g.front, t1), _lerp(g.apex, g.right, t1), _lerp(g.apex, g.right, t2), _lerp(g.apex, g.front, t2));
  c.drawPath(wrapL, _fill(shade));
  c.drawPath(wrapR, _fill(col));
  c.drawPath(ridgeL, _fill(shade));
  c.drawPath(ridgeR, _fill(col));
  // Satin sheen along the ridge and the band's edges.
  c.drawLine(g.apex, g.front, _line(light.withValues(alpha: 0.9), u * 0.9));
  final edge = _line(light.withValues(alpha: 0.6), u * 0.5);
  for (final t in [t1, t2]) {
    c.drawLine(_lerp(g.apex, g.front, t), _lerp(g.apex, g.right, t), edge);
  }
  // Tails falling from the knot, then the bow itself.
  final knot = g.apex + Offset(0, u * 1);
  for (final side in [-1.0, 1.0]) {
    final tail = Path()
      ..moveTo(knot.dx, knot.dy)
      ..quadraticBezierTo(knot.dx + side * u * 4, knot.dy + u * 8, knot.dx + side * u * 9, knot.dy + u * 15)
      ..lineTo(knot.dx + side * u * 6, knot.dy + u * 14)
      ..lineTo(knot.dx + side * u * 5.5, knot.dy + u * 17)
      ..quadraticBezierTo(knot.dx + side * u * 1.5, knot.dy + u * 9, knot.dx - side * u * 0.5, knot.dy + u * 1.5)
      ..close();
    c.drawPath(tail, _fill(side < 0 ? shade : col));
  }
  _loopBow(c, knot, u * 7, col, shade, light);
}

/// A full bow with two rounded loops and a knot (seen from the front).
void _loopBow(Canvas c, Offset o, double r, Color col, Color shade, Color light) {
  for (final side in [-1.0, 1.0]) {
    final loop = Path()
      ..moveTo(o.dx, o.dy)
      ..cubicTo(o.dx + side * r * 0.4, o.dy - r * 1.3, o.dx + side * r * 1.7, o.dy - r * 1.1, o.dx + side * r * 1.5, o.dy - r * 0.1)
      ..cubicTo(o.dx + side * r * 1.4, o.dy + r * 0.6, o.dx + side * r * 0.5, o.dy + r * 0.5, o.dx, o.dy)
      ..close();
    c.drawPath(loop, _fill(side < 0 ? shade : col));
    // The loop's inner fold.
    final fold = Path()
      ..moveTo(o.dx + side * r * 0.3, o.dy - r * 0.1)
      ..quadraticBezierTo(o.dx + side * r * 0.9, o.dy - r * 0.7, o.dx + side * r * 1.2, o.dy - r * 0.2);
    c.drawPath(fold, _line(_mix(shade, const Color(0xFF000000), 0.25), r * 0.12));
    c.drawPath(loop, _line(light.withValues(alpha: 0.5), r * 0.07));
  }
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: r * 0.7, height: r * 0.8), Radius.circular(r * 0.2)), _fill(col));
  c.drawLine(o + Offset(-r * 0.15, -r * 0.25), o + Offset(-r * 0.15, r * 0.25), _line(light, r * 0.1));
}

/// A string of red firecrackers hanging from [top].
void _firecrackers(Canvas c, Offset top, double len, double r) {
  c.drawLine(top, top + Offset(0, len), _line(const Color(0xFFE8C55A), r * 0.12));
  final n = (len / (r * 1.5)).floor();
  for (var i = 1; i <= n; i++) {
    final y = top.dy + i * r * 1.5;
    for (final side in [-1.0, 1.0]) {
      final o = Offset(top.dx + side * r * 0.55, y);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(side * 0.5);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r * 0.55, height: r * 1.3), Radius.circular(r * 0.12)), _fill(const Color(0xFFE0241E)));
      c.drawRect(Rect.fromCenter(center: Offset(0, -r * 0.5), width: r * 0.55, height: r * 0.14), _fill(const Color(0xFFE8C55A)));
      c.restore();
    }
  }
  c.drawPath(_star(top + Offset(0, len + r * 0.8), r * 0.9, points: 4, inner: 0.5), _fill(const Color(0xFFE8C55A)));
}

/// A curved hanok-style tiled roof spanning the width at height [y].
void _hanokRoof(Canvas c, double s, double y, double x0, double x1, Color tile, Color wall) {
  final w = x1 - x0;
  final eaves = Path()
    ..moveTo(s * (x0 - 0.03), s * (y - 0.035))
    ..quadraticBezierTo(s * (x0 + w * 0.12), s * (y + 0.02), s * (x0 + w * 0.5), s * (y + 0.02))
    ..quadraticBezierTo(s * (x0 + w * 0.88), s * (y + 0.02), s * (x1 + 0.03), s * (y - 0.035))
    ..lineTo(s * (x1 - w * 0.12), s * (y - 0.1))
    ..quadraticBezierTo(s * (x0 + w * 0.5), s * (y - 0.08), s * (x0 + w * 0.12), s * (y - 0.1))
    ..close();
  c.drawRect(Rect.fromLTRB(s * (x0 + w * 0.1), s * (y + 0.01), s * (x1 - w * 0.1), s * 1.05), _fill(wall));
  // Wooden posts and lattice windows.
  for (var i = 0; i <= 4; i++) {
    final x = s * (x0 + w * 0.1 + (w * 0.8) * i / 4);
    c.drawLine(Offset(x, s * (y + 0.01)), Offset(x, s), _line(const Color(0xFF6B3A22), s * 0.008));
  }
  c.drawPath(eaves, _fill(tile));
  for (var i = 0; i < 12; i++) {
    final x = s * (x0 + w * (0.08 + i * 0.077));
    c.drawLine(Offset(x, s * (y - 0.075)), Offset(x, s * (y + 0.005)), _line(_mix(tile, const Color(0xFFFFFFFF), 0.18), s * 0.003));
  }
}

/// Saekdong: the rainbow stripes of a hanbok sleeve.
const _saekdong = [Color(0xFFE63946), Color(0xFFFFD34D), Color(0xFF2EC45A), Color(0xFF3A7BD5), Color(0xFFFF8FB1), Color(0xFFFFFFFF)];

/// A Korean shield kite (bangpae-yeon): a rectangle with a round hole.
void _yeon(Canvas c, Offset o, double w, double angle) {
  c.save();
  c.translate(o.dx, o.dy);
  c.rotate(angle);
  final r = Rect.fromCenter(center: Offset.zero, width: w, height: w * 1.3);
  c.drawRect(r, _fill(const Color(0xFFFFFBF0)));
  c.drawRect(Rect.fromLTWH(r.left, r.top, w, w * 0.3), _fill(const Color(0xFFE63946)));
  c.drawArc(Rect.fromCenter(center: Offset(0, r.top + w * 0.3), width: w * 0.5, height: w * 0.4), 0, math.pi, true, _fill(const Color(0xFF3A7BD5)));
  c.drawRect(Rect.fromLTWH(r.left, r.bottom - w * 0.12, w, w * 0.12), _fill(const Color(0xFF2EC45A)));
  c.drawCircle(Offset(0, w * 0.12), w * 0.2, _fill(const Color(0x33000000)));
  c.drawRect(r, _line(const Color(0xFF6B3A22), w * 0.03));
  c.drawLine(Offset(r.left, r.top), Offset(r.right, r.bottom), _line(const Color(0x556B3A22), w * 0.02));
  c.drawLine(Offset(r.right, r.top), Offset(r.left, r.bottom), _line(const Color(0x556B3A22), w * 0.02));
  final tail = Path()..moveTo(0, r.bottom);
  for (var i = 1; i <= 6; i++) {
    tail.lineTo((i.isEven ? 1 : -1) * w * 0.12, r.bottom + i * w * 0.22);
  }
  c.drawPath(tail, _line(const Color(0xFFE63946), w * 0.04));
  c.restore();
}

/// A round mooncake with a pressed pattern.
void _mooncake(Canvas c, Offset o, double r) {
  c.drawOval(Rect.fromCenter(center: o + Offset(0, r * 0.25), width: r * 2.1, height: r * 1.1), _fill(const Color(0xFF8A4F1E)));
  c.drawOval(Rect.fromCenter(center: o, width: r * 2.1, height: r * 1.1), _fill(const Color(0xFFD9962F)));
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    c.drawCircle(o + Offset(math.cos(a) * r * 0.92, math.sin(a) * r * 0.48), r * 0.1, _fill(const Color(0xFFB8741F)));
  }
  c.drawOval(Rect.fromCenter(center: o, width: r * 1.2, height: r * 0.62), _line(const Color(0xFF9A5A18), r * 0.08));
  c.drawPath(_star(o, r * 0.3, points: 4, inner: 0.4), _fill(const Color(0xFF9A5A18)));
}

/// A rabbit sitting, seen side on (for the moon).
void _rabbit(Canvas c, Offset o, double r, Color col) {
  final p = _fill(col);
  c.drawOval(Rect.fromCenter(center: o, width: r * 1.6, height: r * 1.2), p);
  c.drawCircle(o + Offset(r * 0.75, -r * 0.55), r * 0.45, p);
  for (final dx in [0.6, 0.85]) {
    c.save();
    c.translate(o.dx + r * dx, o.dy - r * 0.8);
    c.rotate(-0.35 + dx * 0.3);
    c.drawOval(Rect.fromCenter(center: Offset(0, -r * 0.45), width: r * 0.26, height: r * 0.95), p);
    c.restore();
  }
  c.drawCircle(o + Offset(-r * 0.8, r * 0.05), r * 0.22, p);
}

/// Stylised auspicious clouds: stacked curls.
void _auspiciousCloud(Canvas c, Offset o, double w, Color col, Color edge) {
  for (final (dx, dy, r) in [(-0.3, 0.05, 0.2), (0.0, -0.05, 0.26), (0.3, 0.05, 0.2)]) {
    final cc = o + Offset(dx * w, dy * w);
    c.drawCircle(cc, r * w, _fill(col));
    c.drawArc(Rect.fromCircle(center: cc, radius: r * w * 0.6), math.pi, math.pi * 1.5, false, _line(edge, w * 0.025));
  }
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + Offset(0, w * 0.14), width: w * 1.1, height: w * 0.16), Radius.circular(w * 0.08)), _fill(col));
}

void _palm(Canvas c, Offset base, double h, Color col, {double lean = 0.15}) {
  final top = base + Offset(h * lean, -h);
  final trunk = Path()
    ..moveTo(base.dx - h * 0.035, base.dy)
    ..quadraticBezierTo(base.dx + h * lean * 0.2, base.dy - h * 0.5, top.dx - h * 0.015, top.dy)
    ..lineTo(top.dx + h * 0.015, top.dy)
    ..quadraticBezierTo(base.dx + h * lean * 0.2 + h * 0.05, base.dy - h * 0.5, base.dx + h * 0.035, base.dy)
    ..close();
  c.drawPath(trunk, _fill(col));
  for (var i = 0; i < 7; i++) {
    final a = -math.pi + i * math.pi / 6 + (i.isEven ? 0.08 : -0.05);
    final len = h * (0.36 + (i % 3) * 0.05);
    final tip = top + Offset(math.cos(a) * len, math.sin(a) * len * 0.55 + len * 0.35);
    final mid = top + Offset(math.cos(a) * len * 0.5, math.sin(a) * len * 0.5 - len * 0.05);
    final leaf = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(mid.dx, mid.dy - h * 0.04, tip.dx, tip.dy)
      ..quadraticBezierTo(mid.dx, mid.dy + h * 0.04, top.dx, top.dy)
      ..close();
    c.drawPath(leaf, _fill(col));
  }
}

void _sheep(Canvas c, Offset o, double r, Color wool, Color dark, {bool left = false}) {
  final d = left ? -1.0 : 1.0;
  for (final x in [-0.4, 0.4]) {
    c.drawLine(o + Offset(x * r, r * 0.3), o + Offset(x * r, r * 0.95), _line(dark, r * 0.16));
  }
  for (final (dx, dy, rr) in [(-0.45, 0.0, 0.42), (0.0, -0.2, 0.5), (0.45, 0.0, 0.42), (0.0, 0.2, 0.48), (-0.2, 0.15, 0.4), (0.25, 0.15, 0.4)]) {
    c.drawCircle(o + Offset(dx * r, dy * r), rr * r, _fill(wool));
  }
  final head = o + Offset(d * r * 0.85, -r * 0.2);
  c.drawOval(Rect.fromCenter(center: head, width: r * 0.55, height: r * 0.42), _fill(dark));
  c.drawOval(Rect.fromCenter(center: head + Offset(-d * r * 0.15, -r * 0.18), width: r * 0.3, height: r * 0.14), _fill(dark));
}

/// A pointed (Moorish-style) arch outline, from the floor up.
Path _pointedArch(double s, double cx, double w, double base, double spring, double top) {
  final l = s * (cx - w / 2), r = s * (cx + w / 2), m = s * cx;
  return Path()
    ..moveTo(l, s * base)
    ..lineTo(l, s * spring)
    ..quadraticBezierTo(l, s * (spring + top) / 2 - s * 0.06, m, s * top)
    ..quadraticBezierTo(r, s * (spring + top) / 2 - s * 0.06, r, s * spring)
    ..lineTo(r, s * base);
}

void _bow(Canvas c, Offset o, double r, Color col) {
  final dark = _mix(col, const Color(0xFF000000), 0.25);
  for (final side in [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy)
        ..quadraticBezierTo(o.dx + side * r * 1.2, o.dy - r * 1.0, o.dx + side * r * 1.1, o.dy + r * 0.1)
        ..close(),
      _fill(col),
    );
    c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + side * r * 0.6, o.dy + r * 1.0)
        ..lineTo(o.dx + side * r * 0.3, o.dy + r * 0.9)
        ..close(),
      _fill(dark),
    );
  }
  c.drawCircle(o, r * 0.28, _fill(dark));
}

/// A garland of leaves swagged across the base.
void _garland(Canvas c, PrismGeo g, Color leaf, List<Color> berries) {
  final u = g.u;
  var k = 0;
  for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
    final mid = _lerp(a, b, 0.5) + Offset(0, u * 6);
    for (var i = 0; i <= 8; i++) {
      final pt = _quad(a, mid, b, i / 8);
      c.drawPath(_leafPath(pt, u * 3.2, (i.isEven ? 0.9 : -0.9) + i * 0.3), _fill(leaf));
      if (i % 2 == 1) c.drawCircle(pt + Offset(0, u * 1.5), u * 1.5, _fill(berries[k++ % berries.length]));
    }
  }
}

void _witchHat(Canvas c, PrismGeo g, Color hat, Color band) {
  final u = g.u;
  final a = g.apex + Offset(0, u * 3);
  c.drawOval(Rect.fromCenter(center: a, width: u * 30, height: u * 7), _fill(hat));
  c.drawPath(
    Path()
      ..moveTo(a.dx - u * 10, a.dy)
      ..quadraticBezierTo(a.dx - u * 4, a.dy - u * 14, a.dx + u * 2, a.dy - u * 26)
      ..quadraticBezierTo(a.dx + u * 3, a.dy - u * 22, a.dx + u * 8, a.dy - u * 22)
      ..quadraticBezierTo(a.dx + u * 3, a.dy - u * 16, a.dx + u * 10, a.dy)
      ..close(),
    _fill(hat),
  );
  c.drawRect(Rect.fromLTWH(a.dx - u * 9.5, a.dy - u * 5, u * 19, u * 3.2), _fill(band));
  c.drawRect(Rect.fromCenter(center: a + Offset(0, -u * 3.4), width: u * 3.4, height: u * 3.4), _line(const Color(0xFFFFD34D), u * 0.9));
}

void _partyHat(Canvas c, PrismGeo g, Color a1, Color a2) {
  final u = g.u;
  final b = g.apex + Offset(0, u * 2);
  final cone = Path()
    ..moveTo(b.dx - u * 7, b.dy)
    ..lineTo(b.dx, b.dy - u * 19)
    ..lineTo(b.dx + u * 7, b.dy)
    ..close();
  c.drawPath(cone, _fill(a1));
  c.save();
  c.clipPath(cone);
  for (var i = 0; i < 5; i++) {
    c.drawLine(Offset(b.dx - u * 12, b.dy - i * u * 5), Offset(b.dx + u * 12, b.dy - i * u * 5 - u * 6), _line(a2, u * 1.6));
  }
  c.restore();
  c.drawCircle(b - Offset(0, u * 19), u * 2.6, _fill(a2));
}

void _topHat(Canvas c, PrismGeo g, Color hat, Color band) {
  final u = g.u;
  final b = g.apex + Offset(0, u * 2.5);
  c.drawOval(Rect.fromCenter(center: b, width: u * 22, height: u * 5), _fill(hat));
  c.drawRect(Rect.fromLTWH(b.dx - u * 7, b.dy - u * 15, u * 14, u * 15), _fill(hat));
  c.drawOval(Rect.fromCenter(center: b - Offset(0, u * 15), width: u * 14, height: u * 3), _fill(_mix(hat, const Color(0xFFFFFFFF), 0.15)));
  c.drawRect(Rect.fromLTWH(b.dx - u * 7, b.dy - u * 5, u * 14, u * 3), _fill(band));
}

void _bunnyEars(Canvas c, PrismGeo g, Color fur, Color inner) {
  final u = g.u;
  final a = g.apex;
  for (final side in [-1.0, 1.0]) {
    final base = a + Offset(side * u * 3, u * 1);
    final tip = base + Offset(side * u * 7, -u * 22);
    final ear = Path()
      ..moveTo(base.dx - u * 3, base.dy)
      ..quadraticBezierTo(tip.dx - u * 6, tip.dy + u * 4, tip.dx, tip.dy)
      ..quadraticBezierTo(tip.dx + u * 6, tip.dy + u * 4, base.dx + u * 3, base.dy)
      ..close();
    c.drawPath(ear, _fill(fur));
    c.save();
    c.translate(base.dx, base.dy);
    c.scale(0.55);
    c.translate(-base.dx, -base.dy);
    c.drawPath(ear.shift(Offset(0, -u * 3)), _fill(inner));
    c.restore();
  }
}

/// Flowers resting along the base and a small crown at the peak.
void _flowerCrown(Canvas c, PrismGeo g, List<Color> petals, Color heart, {bool base = true, bool top = true}) {
  final u = g.u;
  var k = 0;
  if (base) {
    for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
      for (final t in [0.15, 0.5, 0.85]) {
        final pt = _lerp(a, b, t);
        c.drawPath(_leafPath(pt + Offset(u * 3, u * 1), u * 2.6, 1.2), _fill(const Color(0xFF4E8B48)));
        _flower(c, pt, u * 4, petals[k++ % petals.length], heart);
      }
    }
  }
  if (top) {
    for (var i = -1; i <= 1; i++) {
      _flower(c, g.apex + Offset(i * u * 4.5, u * 1 + i.abs() * u * 2), u * 3.4, petals[k++ % petals.length], heart);
    }
  }
}

/// Coloured slime or paint dripping down from the peak.
void _drips(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final a = g.apex;
  final l = _lerp(a, g.left, 0.3), r = _lerp(a, g.right, 0.3), f = _lerp(a, g.front, 0.32);
  final p = Path()
    ..moveTo(a.dx, a.dy - u)
    ..lineTo(l.dx, l.dy)
    ..lineTo(l.dx + u * 2, l.dy + u * 6)
    ..arcToPoint(Offset(l.dx + u * 5, l.dy + u * 6), radius: Radius.circular(u * 1.5), clockwise: false)
    ..lineTo(_lerp(l, f, 0.5).dx, _lerp(l, f, 0.5).dy)
    ..lineTo(f.dx - u, f.dy + u * 10)
    ..arcToPoint(Offset(f.dx + u * 2.4, f.dy + u * 10), radius: Radius.circular(u * 1.7), clockwise: false)
    ..lineTo(_lerp(f, r, 0.5).dx, _lerp(f, r, 0.5).dy + u * 2)
    ..lineTo(r.dx - u * 2, r.dy + u * 4)
    ..arcToPoint(Offset(r.dx + u * 1, r.dy + u * 4), radius: Radius.circular(u * 1.5), clockwise: false)
    ..lineTo(r.dx, r.dy)
    ..close();
  c.drawPath(p, _fill(col));
  c.drawCircle(a + Offset(-u * 2, u * 4), u * 1.1, _fill(const Color(0x66FFFFFF)));
}

/// A spider hanging on its thread from the peak.
void _spider(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final top = g.apex;
  final o = _lerp(g.apex, g.right, 0.55) + Offset(u * 14, u * 2);
  c.drawLine(Offset(o.dx, top.dy - u * 30), o, _line(const Color(0xCCFFFFFF), u * 0.5));
  for (final side in [-1.0, 1.0]) {
    for (var i = 0; i < 4; i++) {
      final y = o.dy - u * 1.5 + i * u * 1.2;
      c.drawPath(
        Path()
          ..moveTo(o.dx, y)
          ..quadraticBezierTo(o.dx + side * u * 4, y - u * 3, o.dx + side * u * 6, y + u * (i - 1)),
        _line(col, u * 0.7),
      );
    }
  }
  c.drawCircle(o, u * 2.6, _fill(col));
  c.drawCircle(o + Offset(0, -u * 2.6), u * 1.6, _fill(col));
}

void _cobweb(Canvas c, PrismGeo g) {
  final u = g.u;
  final o = g.left;
  final line = _line(const Color(0x88FFFFFF), u * 0.5);
  for (var i = 0; i < 5; i++) {
    final a = -math.pi * 0.5 - i * math.pi * 0.12;
    c.drawLine(o, o + Offset(math.cos(a) * u * 22, math.sin(a) * u * 22), line);
  }
  for (var r = 6.0; r < 22; r += 5) {
    c.drawArc(Rect.fromCircle(center: o, radius: u * r), -math.pi * 0.98, math.pi * 0.5, false, line);
  }
}

/// A glowing jack-o'-lantern face on the front faces.
void _pumpkinGlow(Canvas c, PrismGeo g) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  c.drawPath(g.outline, _fill(const Color(0x99FF8A1F)));
  final o = _lerp(g.apex, g.front, 0.62);
  final face = _fill(const Color(0xFF3A1406));
  c.drawCircle(o, g.size * 0.3, _glow(const Color(0x66FFE16B), u * 6));
  for (final side in [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(o.dx + side * u * 9, o.dy - u * 6)
        ..lineTo(o.dx + side * u * 4, o.dy - u * 6)
        ..lineTo(o.dx + side * u * 6.5, o.dy - u * 11)
        ..close(),
      face,
    );
  }
  final mouth = Path()..moveTo(o.dx - u * 11, o.dy);
  for (var i = 0; i <= 6; i++) {
    mouth.lineTo(o.dx - u * 11 + i * u * 22 / 6, o.dy + (i.isEven ? u * 3 : u * 7));
  }
  mouth.quadraticBezierTo(o.dx, o.dy + u * 12, o.dx - u * 11, o.dy);
  c.drawPath(mouth, face);
  c.restore();
}

void _confettiOn(Canvas c, PrismGeo g, List<Color> cols, int seed) {
  final u = g.u;
  for (var i = 0; i < 18; i++) {
    final o = g.center + Offset((_rnd(seed, i) - 0.5) * g.size * 0.9, (_rnd(seed, i + 30) - 0.6) * g.size * 0.8);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(_rnd(seed, i + 3) * math.pi);
    c.drawRect(Rect.fromCenter(center: Offset.zero, width: u * 3.4, height: u * 1.4), _fill(cols[i % cols.length]));
    c.restore();
  }
}

/// Streamers spiralling around the Prism.
void _streamers(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  for (var i = 0; i < cols.length; i++) {
    final y0 = _lerp(g.apex, g.front, 0.25 + i * 0.2).dy;
    final p = Path()..moveTo(g.left.dx - u * 6, y0 + u * 6);
    p.cubicTo(g.center.dx - u * 10, y0 - u * 12, g.center.dx + u * 10, y0 + u * 14, g.right.dx + u * 6, y0 - u * 2);
    c.drawPath(p, _line(cols[i], u * 2));
  }
}

/// Bead necklaces draped over the peak.
void _beads(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  for (var k = 0; k < cols.length; k++) {
    final dy = u * (6 + k * 5);
    final a = _lerp(g.apex, g.left, 0.25 + k * 0.1);
    final b = _lerp(g.apex, g.right, 0.25 + k * 0.1);
    final mid = _lerp(a, b, 0.5) + Offset(0, dy * 2.2);
    for (var i = 0; i <= 12; i++) {
      final pt = _quad(a, mid, b, i / 12);
      c.drawCircle(pt, u * 1.6, _fill(cols[k]));
      c.drawCircle(pt + Offset(-u * 0.5, -u * 0.5), u * 0.5, _fill(const Color(0x99FFFFFF)));
    }
  }
}

/// A feathered carnival mask on the front.
void _mask(Canvas c, PrismGeo g, Color col, Color feather) {
  final u = g.u;
  final o = _lerp(g.apex, g.front, 0.55);
  for (var i = 0; i < 3; i++) {
    c.drawPath(_leafPath(o + Offset(u * (6 + i * 3), -u * (9 + i)), u * 6, 0.5 + i * 0.25), _fill(feather));
  }
  final m = Path()
    ..moveTo(o.dx - u * 13, o.dy - u * 2)
    ..quadraticBezierTo(o.dx - u * 7, o.dy - u * 9, o.dx, o.dy - u * 3)
    ..quadraticBezierTo(o.dx + u * 7, o.dy - u * 9, o.dx + u * 13, o.dy - u * 2)
    ..quadraticBezierTo(o.dx + u * 9, o.dy + u * 7, o.dx + u * 2, o.dy + u * 2)
    ..lineTo(o.dx - u * 2, o.dy + u * 2)
    ..quadraticBezierTo(o.dx - u * 9, o.dy + u * 7, o.dx - u * 13, o.dy - u * 2)
    ..close();
  c.drawPath(m, _fill(col));
  final eye = _fill(const Color(0xFF1A1030));
  c.drawOval(Rect.fromCenter(center: o + Offset(-u * 6, -u * 1.5), width: u * 6, height: u * 3), eye);
  c.drawOval(Rect.fromCenter(center: o + Offset(u * 6, -u * 1.5), width: u * 6, height: u * 3), eye);
  c.drawPath(m, _line(const Color(0xFFFFD34D), u * 0.8));
}

/// A golden tassel hanging from the peak and a gold trim along the edges.
void _goldTrim(Canvas c, PrismGeo g, Color gold, {bool tassel = true}) {
  final u = g.u;
  final line = _line(gold, u * 1.5);
  c.drawPath(g.outline, line);
  c.drawLine(g.apex, g.front, line);
  if (tassel) {
    final top = _lerp(g.front, g.right, 0.45);
    c.drawLine(top, top + Offset(0, u * 5), _line(gold, u * 1.1));
    // A decorative knot with a long tassel.
    final k = top + Offset(0, u * 9);
    c.drawPath(_star(k, u * 5.5, points: 4, inner: 0.55), _fill(_c(0xFFD7263D)));
    c.drawPath(_star(k, u * 5.5, points: 4, inner: 0.55), _line(gold, u * 0.7));
    c.drawCircle(k, u * 2, _fill(gold));
    c.drawRect(Rect.fromCenter(center: k + Offset(0, u * 7), width: u * 3, height: u * 2.4), _fill(gold));
    for (var i = -3; i <= 3; i++) {
      c.drawLine(k + Offset(i * u * 0.5, u * 8), k + Offset(i * u * 0.8, u * 18), _line(_c(0xFFD7263D), u * 0.9));
    }
  }
}

/// A crescent moon and star resting on the peak.
void _crescentTop(Canvas c, PrismGeo g, Color gold, Color sky) {
  final u = g.u;
  final o = g.apex - Offset(0, u * 9);
  c.drawCircle(o, u * 10, _glow(gold.withValues(alpha: 0.5), u * 5));
  c.drawCircle(o, u * 6.5, _fill(gold));
  c.drawCircle(o + Offset(u * 3, -u * 1.2), u * 5.6, _fill(sky));
  c.drawPath(_star(o + Offset(u * 4.5, -u * 1), u * 2.4), _fill(gold));
}

/// A slender lantern (fanous) hanging from the base corner.
void _fanous(Canvas c, PrismGeo g, Color gold, Color glass) {
  final u = g.u;
  for (final (pt, len) in [(g.left, 8.0), (g.right, 12.0)]) {
    final top = pt + Offset(0, u * 1);
    final o = top + Offset(0, u * len);
    c.drawLine(top, o, _line(gold, u * 0.7));
    c.drawCircle(o + Offset(0, u * 6), u * 8, _glow(glass.withValues(alpha: 0.55), u * 4));
    final body = Path()
      ..moveTo(o.dx, o.dy)
      ..lineTo(o.dx + u * 3.5, o.dy + u * 3)
      ..lineTo(o.dx + u * 3.5, o.dy + u * 8)
      ..lineTo(o.dx, o.dy + u * 11)
      ..lineTo(o.dx - u * 3.5, o.dy + u * 8)
      ..lineTo(o.dx - u * 3.5, o.dy + u * 3)
      ..close();
    c.drawPath(body, _fill(glass));
    c.drawPath(body, _line(gold, u * 0.8));
    c.drawLine(o + Offset(0, u * 1), o + Offset(0, u * 10), _line(gold, u * 0.5));
  }
}

/// A geometric eight-point star pattern on the faces.
void _starPattern(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var y = g.apex.dy; y < g.front.dy + u * 6; y += u * 9) {
    for (var x = g.left.dx; x < g.right.dx; x += u * 9) {
      c.drawPath(_star(Offset(x, y), u * 2.6, points: 8, inner: 0.55), _line(col, u * 0.5));
    }
  }
  c.restore();
}

/// A flame burning on the Prism's peak.
void _topFlame(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  _flame(c, g.apex + Offset(0, u * 0.5), u * 12, col);
}

/// Marigolds strung along the base edges.
void _marigolds(Canvas c, PrismGeo g, {bool top = false}) {
  final u = g.u;
  final cols = [_c(0xFFFF9F1C), _c(0xFFFFC300), _c(0xFFF26B38)];
  var k = 0;
  for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
    final mid = _lerp(a, b, 0.5) + Offset(0, u * 5);
    for (var i = 0; i <= 7; i++) {
      final pt = _quad(a, mid, b, i / 7);
      final col = cols[k++ % 3];
      c.drawCircle(pt, u * 2.8, _fill(col));
      c.drawCircle(pt, u * 1.7, _fill(_mix(col, const Color(0xFF8A3B00), 0.3)));
    }
  }
  if (top) {
    for (var i = -1; i <= 1; i++) {
      final pt = g.apex + Offset(i * u * 4, u * 2 + i.abs() * u * 2);
      c.drawCircle(pt, u * 3, _fill(cols[(i + 1) % 3]));
      c.drawCircle(pt, u * 1.8, _fill(_c(0xFFB34700)));
    }
  }
}

/// Papel picado draped between the peak and both base corners.
void _papelOn(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  _bunting(c, g.left + Offset(-u * 4, -u * 14), g.right + Offset(u * 4, -u * 18), u * 4, cols, cut: true);
}

/// Bright powder-paint splashes on the faces.
void _paintSplash(Canvas c, PrismGeo g, List<Color> cols, int seed) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var i = 0; i < 7; i++) {
    final o = g.center + Offset((_rnd(seed, i) - 0.5) * g.size * 0.6, (_rnd(seed, i + 8) - 0.3) * g.size * 0.5);
    final r = u * (5 + _rnd(seed, i + 2) * 6);
    c.drawCircle(o, r, _fill(cols[i % cols.length].withValues(alpha: 0.75)));
    for (var k = 0; k < 4; k++) {
      final a = _rnd(seed, i * 5 + k) * math.pi * 2;
      c.drawCircle(o + Offset(math.cos(a) * r * 1.4, math.sin(a) * r * 1.4), r * 0.25, _fill(cols[i % cols.length].withValues(alpha: 0.75)));
    }
  }
  c.restore();
}

/// A band of woven pattern (kente-like) around the lower Prism.
void _wovenBand(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  final y0 = _lerp(g.apex, g.front, 0.62).dy;
  final band = Rect.fromLTRB(g.left.dx - u * 10, y0, g.right.dx + u * 10, y0 + u * 12);
  c.drawRect(band, _fill(cols[0]));
  for (var x = band.left; x < band.right; x += u * 6) {
    c.drawRect(Rect.fromLTWH(x, band.top, u * 3, u * 4), _fill(cols[1]));
    c.drawRect(Rect.fromLTWH(x + u * 3, band.top + u * 4, u * 3, u * 4), _fill(cols[2]));
    c.drawRect(Rect.fromLTWH(x, band.top + u * 8, u * 3, u * 4), _fill(cols[1]));
  }
  c.restore();
}

void _eggStripes(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var i = 0; i < 4; i++) {
    final y = _lerp(g.apex, g.front, 0.28 + i * 0.18).dy;
    final zig = Path()..moveTo(g.left.dx - u * 6, y);
    for (var k = 0; k <= 16; k++) {
      zig.lineTo(g.left.dx - u * 6 + k * (g.right.dx - g.left.dx + u * 12) / 16, y + (k.isEven ? 0 : u * 3));
    }
    c.drawPath(zig, _line(cols[i % cols.length].withValues(alpha: 0.85), u * 1.8));
  }
  c.restore();
}

void _leavesOnBase(Canvas c, PrismGeo g, List<Color> cols, {bool maple = true}) {
  final u = g.u;
  var k = 0;
  for (final (a, b) in [(g.left, g.front), (g.front, g.right)]) {
    for (final t in [0.12, 0.45, 0.8]) {
      final pt = _lerp(a, b, t) + Offset(0, u * 1.5);
      final col = cols[k % cols.length];
      c.drawPath(
        maple ? _maple(pt, u * 4.6, -0.6 + k * 0.5) : _leafPath(pt, u * 4.5, -0.8 + k * 0.6),
        _fill(col),
      );
      k++;
    }
  }
  c.drawPath(_maple(g.apex + Offset(u * 2, u * 1), u * 4, 0.4), _fill(cols.last));
}

/// Vines climbing the edges with a sprout on top.
void _vines(Canvas c, PrismGeo g, Color leaf, {bool sprout = true}) {
  final u = g.u;
  for (final b in [g.left, g.right, g.front]) {
    final path = Path()..moveTo(b.dx, b.dy);
    final mid = _lerp(b, g.apex, 0.5) + Offset(u * 3, 0);
    path.quadraticBezierTo(mid.dx, mid.dy, _lerp(b, g.apex, 0.85).dx, _lerp(b, g.apex, 0.85).dy);
    c.drawPath(path, _line(_mix(leaf, const Color(0xFF203010), 0.3), u * 0.9));
    for (var i = 1; i < 6; i++) {
      final pt = _quad(b, mid, _lerp(b, g.apex, 0.85), i / 6);
      c.drawPath(_leafPath(pt, u * 2.6, i.isEven ? 0.9 : -0.9), _fill(leaf));
    }
  }
  if (sprout) {
    final a = g.apex;
    c.drawLine(a, a - Offset(0, u * 9), _line(leaf, u * 1.2));
    c.drawPath(_leafPath(a - Offset(u * 3.5, u * 9), u * 4, -1.0), _fill(leaf));
    c.drawPath(_leafPath(a - Offset(-u * 3.5, u * 10), u * 4, 1.0), _fill(leaf));
  }
}

/// Cherry blossoms on the peak and corners, petals drifting.
void _blossomsOn(Canvas c, PrismGeo g, Color petal, int seed) {
  final u = g.u;
  final heart = _mix(petal, const Color(0xFFB0305A), 0.5);
  for (final (o, r) in [(g.apex, 6.0), (g.left, 5.5), (g.right, 5.0), (_lerp(g.apex, g.right, 0.4), 4.2), (_lerp(g.apex, g.left, 0.55), 3.6), (g.front, 4.6)]) {
    _flower(c, o, u * r, petal, heart);
  }
  for (var i = 0; i < 6; i++) {
    final o = g.center + Offset((_rnd(seed, i) - 0.5) * g.size, (_rnd(seed, i + 5) - 0.2) * g.size * 0.6);
    c.drawOval(Rect.fromCenter(center: o, width: u * 2.6, height: u * 1.6), _fill(petal));
  }
}

/// Water drops beading on the faces.
void _dropsOn(Canvas c, PrismGeo g, int seed) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var i = 0; i < 9; i++) {
    final o = g.center + Offset((_rnd(seed, i) - 0.5) * g.size * 0.55, (_rnd(seed, i + 9) - 0.25) * g.size * 0.5);
    final r = u * (1.4 + _rnd(seed, i + 3) * 1.8);
    c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy - r * 1.8)
        ..quadraticBezierTo(o.dx + r * 1.2, o.dy, o.dx, o.dy + r)
        ..quadraticBezierTo(o.dx - r * 1.2, o.dy, o.dx, o.dy - r * 1.8)
        ..close(),
      _fill(const Color(0x88DDF2FF)),
    );
    c.drawCircle(o + Offset(-r * 0.3, -r * 0.4), r * 0.3, _fill(const Color(0xCCFFFFFF)));
  }
  c.restore();
}

/// A small umbrella sheltering the peak.
void _umbrella(Canvas c, PrismGeo g, Color canopy) {
  final u = g.u;
  final o = g.apex - Offset(-u * 2, u * 14);
  c.drawLine(o, o + Offset(0, u * 14), _line(const Color(0xFF3A3A3A), u * 1));
  c.drawArc(Rect.fromCircle(center: o + Offset(u * 1.5, u * 14), radius: u * 1.5), 0, math.pi, false, _line(const Color(0xFF3A3A3A), u * 1));
  final p = Path()..moveTo(o.dx - u * 14, o.dy + u * 3);
  p.quadraticBezierTo(o.dx - u * 12, o.dy - u * 9, o.dx, o.dy - u * 9);
  p.quadraticBezierTo(o.dx + u * 12, o.dy - u * 9, o.dx + u * 14, o.dy + u * 3);
  for (var i = 0; i < 4; i++) {
    final x0 = o.dx + u * 14 - i * u * 7;
    p.quadraticBezierTo(x0 - u * 3.5, o.dy - u * 1, x0 - u * 7, o.dy + u * 3);
  }
  p.close();
  c.drawPath(p, _fill(canopy));
  c.drawLine(o + Offset(0, -u * 9), o + Offset(0, u * 2), _line(_mix(canopy, const Color(0xFF000000), 0.25), u * 0.7));
}

/// A kite tied to the peak.
void _kite(Canvas c, PrismGeo g, Color a, Color b) {
  final u = g.u;
  final o = g.apex + Offset(u * 22, -u * 18);
  final p = Path()
    ..moveTo(o.dx, o.dy - u * 8)
    ..lineTo(o.dx + u * 6, o.dy)
    ..lineTo(o.dx, o.dy + u * 10)
    ..lineTo(o.dx - u * 6, o.dy)
    ..close();
  c.drawPath(p, _fill(a));
  c.drawPath(
    Path()
      ..moveTo(o.dx, o.dy - u * 8)
      ..lineTo(o.dx + u * 6, o.dy)
      ..lineTo(o.dx, o.dy)
      ..close(),
    _fill(b),
  );
  c.drawPath(
    Path()
      ..moveTo(g.apex.dx, g.apex.dy)
      ..quadraticBezierTo(o.dx - u * 4, o.dy + u * 18, o.dx, o.dy + u * 10),
    _line(const Color(0xCCFFFFFF), u * 0.6),
  );
  for (var i = 0; i < 3; i++) {
    c.drawPath(_bowTie(o + Offset(-u * 2 - i * u * 3, u * 12 + i * u * 3), u * 1.8), _fill(i.isEven ? a : b));
  }
}

Path _bowTie(Offset o, double r) => Path()
  ..moveTo(o.dx - r, o.dy - r * 0.7)
  ..lineTo(o.dx + r, o.dy + r * 0.7)
  ..lineTo(o.dx + r, o.dy - r * 0.7)
  ..lineTo(o.dx - r, o.dy + r * 0.7)
  ..close();

/// A carp streamer (koinobori) flying from a pole at the peak.
void _carp(Canvas c, Offset head, double len, Color body, Color fin) {
  final p = Path()
    ..moveTo(head.dx, head.dy - len * 0.16)
    ..quadraticBezierTo(head.dx + len * 0.6, head.dy - len * 0.2, head.dx + len, head.dy - len * 0.16)
    ..lineTo(head.dx + len * 0.86, head.dy)
    ..lineTo(head.dx + len, head.dy + len * 0.16)
    ..quadraticBezierTo(head.dx + len * 0.6, head.dy + len * 0.2, head.dx, head.dy + len * 0.16)
    ..close();
  c.drawPath(p, _fill(body));
  for (var i = 1; i < 4; i++) {
    c.drawArc(Rect.fromCircle(center: head + Offset(len * 0.22 * i, 0), radius: len * 0.1), -math.pi / 2, math.pi, false, _line(fin, len * 0.03));
  }
  c.drawCircle(head + Offset(len * 0.1, -len * 0.03), len * 0.06, _fill(const Color(0xFFFFFFFF)));
  c.drawCircle(head + Offset(len * 0.1, -len * 0.03), len * 0.03, _fill(const Color(0xFF111111)));
}

/// Rainbow edges (each edge a different colour).
void _rainbowEdges(Canvas c, PrismGeo g) {
  final u = g.u;
  final cols = [_c(0xFFFF3B3B), _c(0xFFFF9F1C), _c(0xFFFFE14D), _c(0xFF3DDC84), _c(0xFF3A86FF), _c(0xFF8338EC)];
  final edges = [(g.apex, g.left), (g.apex, g.front), (g.apex, g.right), (g.left, g.front), (g.front, g.right)];
  for (var i = 0; i < edges.length; i++) {
    c.drawLine(edges[i].$1, edges[i].$2, _line(cols[i], u * 1.8));
  }
  c.drawCircle(g.apex, u * 2, _fill(cols.last));
}

void _coins(Canvas c, PrismGeo g) {
  final u = g.u;
  for (var i = 0; i < 7; i++) {
    final o = _lerp(g.left, g.right, 0.08 + i * 0.14) + Offset(0, u * (4 + (i % 3) * 2));
    c.drawOval(Rect.fromCenter(center: o, width: u * 6, height: u * 3.4), _fill(_c(0xFFB8860B)));
    c.drawOval(Rect.fromCenter(center: o - Offset(0, u * 0.8), width: u * 6, height: u * 3.4), _fill(_c(0xFFFFD34D)));
  }
}

void _clovers(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  _clover(c, _lerp(g.apex, g.front, 0.5), u * 7, col);
  _clover(c, g.apex - Offset(0, u * 3), u * 4, col);
}

void _sunglassesSun(Canvas c, PrismGeo g) {
  final u = g.u;
  final o = _lerp(g.apex, g.front, 0.42);
  final lens = _fill(const Color(0xEE1A1A2E));
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + Offset(-u * 6, 0), width: u * 10, height: u * 6.5), Radius.circular(u * 3)), lens);
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + Offset(u * 6, 0), width: u * 10, height: u * 6.5), Radius.circular(u * 3)), lens);
  c.drawLine(o + Offset(-u * 1, -u * 1), o + Offset(u * 1, -u * 1), _line(const Color(0xFF1A1A2E), u * 1));
  c.drawLine(o + Offset(-u * 9, -u * 2), o + Offset(-u * 7, -u * 1), _line(const Color(0x88FFFFFF), u * 0.9));
}

void _lei(Canvas c, PrismGeo g) {
  _flowerCrown(c, g, [_c(0xFFFF6FA5), _c(0xFFFFD34D), _c(0xFFFF8A5C), _c(0xFFFFFFFF)], _c(0xFFFFC300), top: false);
}

void _shells(Canvas c, PrismGeo g) {
  final u = g.u;
  for (final (o, col) in [(g.left + Offset(-u * 3, u * 5), _c(0xFFFFC2A8)), (g.right + Offset(u * 2, u * 6), _c(0xFFFFE0C2))]) {
    final p = Path()..moveTo(o.dx - u * 5, o.dy);
    p.quadraticBezierTo(o.dx, o.dy - u * 9, o.dx + u * 5, o.dy);
    p.close();
    c.drawPath(p, _fill(col));
    for (var i = -2; i <= 2; i++) {
      c.drawLine(o + Offset(i * u * 1.6, 0), o + Offset(i * u * 0.5, -u * 5.5), _line(_mix(col, const Color(0xFF8A4A2A), 0.4), u * 0.6));
    }
  }
}

void _scarf(Canvas c, PrismGeo g, Color a, Color b) {
  final u = g.u;
  final y = _lerp(g.apex, g.front, 0.32).dy;
  final l = Offset(_lerp(g.apex, g.left, 0.32).dx - u * 1, y);
  final r = Offset(_lerp(g.apex, g.right, 0.32).dx + u * 1, _lerp(g.apex, g.right, 0.32).dy);
  final band = Path()
    ..moveTo(l.dx, l.dy - u * 3)
    ..quadraticBezierTo(g.apex.dx, y + u * 4, r.dx, r.dy - u * 3)
    ..lineTo(r.dx, r.dy + u * 3)
    ..quadraticBezierTo(g.apex.dx, y + u * 10, l.dx, l.dy + u * 3)
    ..close();
  c.drawPath(band, _fill(a));
  final tail = Path()
    ..moveTo(g.apex.dx + u * 2, y + u * 6)
    ..lineTo(g.apex.dx + u * 8, y + u * 22)
    ..lineTo(g.apex.dx + u * 14, y + u * 20)
    ..lineTo(g.apex.dx + u * 7, y + u * 5)
    ..close();
  c.drawPath(tail, _fill(a));
  for (var i = 0; i < 3; i++) {
    c.drawLine(Offset(g.apex.dx + u * (8.5 + i * 0.6), y + u * (10 + i * 4)), Offset(g.apex.dx + u * (13.5 + i * 0.4), y + u * (9 + i * 4)), _line(b, u * 1.2));
  }
}

void _menorahGlow(Canvas c, PrismGeo g, Color flame) {
  final u = g.u;
  // A menorah standing in front: arms, stem and nine candles.
  final base = _lerp(g.left, g.right, 0.5) + Offset(0, u * 22);
  final gold = _line(const Color(0xFFD8DEE8), u * 1.6);
  c.drawLine(base, base - Offset(0, u * 14), gold);
  c.drawLine(base + Offset(-u * 7, 0), base + Offset(u * 7, 0), gold..strokeWidth = u * 2.2);
  gold.strokeWidth = u * 1.4;
  for (var i = 1; i <= 4; i++) {
    final w = i * u * 6.5;
    c.drawArc(Rect.fromCenter(center: base - Offset(0, u * 14), width: w * 2, height: w * 1.2), 0, math.pi, false, gold);
  }
  for (var i = -4; i <= 4; i++) {
    final x = base.dx + i * u * 6.5;
    final y = base.dy - u * 14 - (i == 0 ? u * 4 : 0);
    _candle(c, Offset(x, y), u * 6, u * 2.4, i == 0 ? _c(0xFFE8F1FF) : _c(0xFFB9D3F7), flame);
  }
}

void _kinaraCandles(Canvas c, PrismGeo g) {
  final u = g.u;
  final cols = [_c(0xFFC8102E), _c(0xFFC8102E), _c(0xFFC8102E), _c(0xFF111111), _c(0xFF0B8A3E), _c(0xFF0B8A3E), _c(0xFF0B8A3E)];
  final mid = _lerp(g.left, g.right, 0.5) + Offset(0, u * 24);
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: mid, width: g.size * 0.95, height: u * 4.5), Radius.circular(u * 1.5)),
    _fill(_c(0xFF6B3E1E)),
  );
  for (var i = 0; i < 7; i++) {
    final base = Offset(mid.dx + (i - 3) * u * 7.6, mid.dy - u * 2);
    _candle(c, base, u * (i == 3 ? 13 : 10), u * 3.4, cols[i], _c(0xFFFFB627));
  }
}

void _sugarSkull(Canvas c, PrismGeo g) {
  final u = g.u;
  final o = _lerp(g.apex, g.front, 0.6);
  c.drawCircle(o, u * 9, _fill(const Color(0xF2FFFFFF)));
  c.drawRect(Rect.fromCenter(center: o + Offset(0, u * 8), width: u * 9, height: u * 5), _fill(const Color(0xF2FFFFFF)));
  for (final side in [-1.0, 1.0]) {
    c.drawCircle(o + Offset(side * u * 3.6, 0), u * 2.8, _fill(_c(0xFF2A1B3D)));
    _flower(c, o + Offset(side * u * 3.6, 0), u * 1.6, _c(0xFFFF6FA5), _c(0xFFFFD34D));
  }
  c.drawPath(_heart(o + Offset(0, u * 4), u * 1.4), _fill(_c(0xFF2A1B3D)));
  for (var i = -2; i <= 2; i++) {
    c.drawLine(o + Offset(i * u * 1.6, u * 7), o + Offset(i * u * 1.6, u * 10), _line(_c(0xFF2A1B3D), u * 0.6));
  }
  _flower(c, o + Offset(0, -u * 6), u * 2.4, _c(0xFF3AA6FF), _c(0xFFFF9F1C));
}

void _ringAround(Canvas c, PrismGeo g, Color col, {bool front = false}) {
  final u = g.u;
  final rect = Rect.fromCenter(center: g.center + Offset(0, u * 6), width: g.size * 1.15, height: g.size * 0.3);
  c.save();
  c.translate(rect.center.dx, rect.center.dy);
  c.rotate(-0.18);
  c.translate(-rect.center.dx, -rect.center.dy);
  c.drawArc(rect, front ? 0 : math.pi, math.pi, false, _line(col, u * 3));
  c.drawArc(rect.deflate(u * 3), front ? 0 : math.pi, math.pi, false, _line(col.withValues(alpha: 0.5), u * 1.4));
  c.restore();
}

void _orbitMoons(Canvas c, PrismGeo g, List<Color> cols, {bool front = false}) {
  final u = g.u;
  final rect = Rect.fromCenter(center: g.center + Offset(0, u * 4), width: g.size * 1.2, height: g.size * 0.4);
  if (!front) c.drawOval(rect, _line(const Color(0x66FFFFFF), u * 0.6));
  for (var i = 0; i < cols.length; i++) {
    final a = i * 2 * math.pi / cols.length + 0.5;
    final pt = rect.center + Offset(math.cos(a) * rect.width / 2, math.sin(a) * rect.height / 2);
    final inFront = math.sin(a) > 0;
    if (inFront != front) continue;
    c.drawCircle(pt, u * 3.6, _glow(cols[i].withValues(alpha: 0.6), u * 2));
    c.drawCircle(pt, u * 3, _fill(cols[i]));
  }
}

/// Small companion prisms around the main one.
void _companions(Canvas c, PrismGeo g, ui.Image? logo, List<Color> tints) {
  final spots = [(-0.36, 0.18, 0.4), (0.38, 0.14, 0.34), (-0.2, -0.3, 0.26), (0.3, -0.28, 0.22)];
  for (var i = 0; i < math.min(tints.length, spots.length); i++) {
    final (dx, dy, sc) = spots[i];
    final sub = PrismGeo(
      g.s,
      scale: g.size / g.s * sc,
      cy: (g.center.dy + dy * g.size) / g.s,
      cx: (g.center.dx + dx * g.size) / g.s,
    );
    drawScenePrism(c, sub, logo, tint: tints[i]);
  }
}

/// Mirror reflections of the Prism fading to each side.
void _mirrors(Canvas c, PrismGeo g, ui.Image? logo, Color tint) {
  for (final (dx, a) in [(-0.62, 0.35), (0.62, 0.35), (-0.36, 0.6), (0.36, 0.6)]) {
    c.saveLayer(null, Paint()..color = Color.fromRGBO(255, 255, 255, a));
    final sub = PrismGeo(
      g.s,
      scale: g.size / g.s * 0.72,
      cy: g.center.dy / g.s,
      cx: (g.center.dx + dx * g.size) / g.s,
    );
    drawScenePrism(c, sub, logo, tint: tint);
    c.restore();
  }
}

/// Threads connecting points around the Prism (a system web).
void _threads(Canvas c, PrismGeo g, List<Color> cols, int seed) {
  final u = g.u;
  final pts = <Offset>[];
  for (var i = 0; i < 7; i++) {
    final a = i * 2 * math.pi / 7 + 0.3;
    pts.add(g.center + Offset(math.cos(a) * g.size * 0.62, math.sin(a) * g.size * 0.5));
  }
  for (var i = 0; i < pts.length; i++) {
    final target = [g.apex, g.left, g.right, g.front][i % 4];
    c.drawLine(pts[i], target, _line(cols[i % cols.length].withValues(alpha: 0.7), u * 0.9));
    c.drawLine(pts[i], pts[(i + 1) % pts.length], _line(cols[(i + 2) % cols.length].withValues(alpha: 0.35), u * 0.6));
  }
  for (var i = 0; i < pts.length; i++) {
    c.drawCircle(pts[i], u * 3.4, _glow(cols[i % cols.length].withValues(alpha: 0.6), u * 2));
    c.drawCircle(pts[i], u * 2.6, _fill(cols[i % cols.length]));
  }
}

/// A doorway glowing on the front face (an inner world inside).
void _doorway(Canvas c, PrismGeo g, Color glow) {
  final u = g.u;
  final base = _lerp(g.left, g.front, 0.62);
  final r = Rect.fromLTWH(base.dx - u * 6, base.dy - u * 18, u * 12, u * 18);
  c.drawRect(r.inflate(u * 4), _glow(glow.withValues(alpha: 0.7), u * 4));
  c.drawRRect(RRect.fromRectAndCorners(r, topLeft: Radius.circular(u * 6), topRight: Radius.circular(u * 6)), _fill(glow));
  c.drawCircle(r.centerRight - Offset(u * 2.5, -u * 1), u * 0.9, _fill(const Color(0xFF8A5A2A)));
  c.drawPath(
    Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right + u * 8, r.bottom + u * 8)
      ..lineTo(r.left - u * 8, r.bottom + u * 8)
      ..close(),
    _fill(glow.withValues(alpha: 0.35)),
  );
}

/// A patchwork quilt on the faces.
void _patchwork(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  var k = 0;
  for (var y = g.apex.dy; y < g.front.dy; y += u * 10) {
    for (var x = g.left.dx; x < g.right.dx; x += u * 10) {
      c.drawRect(Rect.fromLTWH(x, y, u * 10, u * 10), _fill(cols[k++ % cols.length].withValues(alpha: 0.6)));
      c.drawRect(Rect.fromLTWH(x + u, y + u, u * 8, u * 8), _line(const Color(0xAAFFFFFF), u * 0.5)..strokeCap = StrokeCap.butt);
    }
  }
  c.restore();
}

/// A lighthouse-style beam from the peak.
void _beam(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final a = g.apex;
  for (final side in [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(a.dx + side * g.s * 0.6, a.dy - g.s * 0.12)
        ..lineTo(a.dx + side * g.s * 0.6, a.dy + g.s * 0.08)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.center,
          end: side < 0 ? Alignment.centerLeft : Alignment.centerRight,
          colors: [col.withValues(alpha: 0.7), col.withValues(alpha: 0)],
        ).createShader(Rect.fromCenter(center: a, width: g.s * 1.2, height: g.s * 0.3)),
    );
  }
  c.drawCircle(a, u * 6, _glow(col, u * 4));
}

/// Little birds swirling around the Prism (a murmuration).
void _birds(Canvas c, PrismGeo g, Color col, int seed) {
  final u = g.u;
  for (var i = 0; i < 16; i++) {
    final t = i / 16 * math.pi * 1.6;
    final o = g.center + Offset(math.cos(t + 1) * g.size * (0.45 + 0.1 * _rnd(seed, i)), math.sin(t + 1) * g.size * 0.42 - u * 10);
    final w = u * (2.4 + _rnd(seed, i + 4) * 1.8);
    c.drawPath(
      Path()
        ..moveTo(o.dx - w, o.dy - w * 0.4)
        ..quadraticBezierTo(o.dx - w * 0.4, o.dy - w * 0.6, o.dx, o.dy)
        ..quadraticBezierTo(o.dx + w * 0.4, o.dy - w * 0.6, o.dx + w, o.dy - w * 0.4),
      _line(col, u * 0.8),
    );
  }
}

/// Speech-bubble dots between companions (communication).
void _bubbles(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  final spots = [g.apex + Offset(-u * 26, -u * 6), g.apex + Offset(u * 24, -u * 10), g.right + Offset(u * 8, -u * 24)];
  for (var i = 0; i < spots.length; i++) {
    final o = spots[i];
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: u * 16, height: u * 10), Radius.circular(u * 5));
    c.drawRRect(r, _fill(cols[i % cols.length]));
    c.drawPath(
      Path()
        ..moveTo(o.dx - u * 2, o.dy + u * 4)
        ..lineTo(o.dx + (i.isEven ? u * 4 : -u * 4), o.dy + u * 9)
        ..lineTo(o.dx + u * 3, o.dy + u * 4)
        ..close(),
      _fill(cols[i % cols.length]),
    );
    for (var k = -1; k <= 1; k++) {
      c.drawCircle(o + Offset(k * u * 3.6, 0), u * 1.1, _fill(const Color(0xCC1A1030)));
    }
  }
}

/// A heart resting on the peak.
void _heartTop(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = g.apex - Offset(0, u * 6);
  c.drawCircle(o, u * 10, _glow(col.withValues(alpha: 0.5), u * 5));
  c.drawPath(_heart(o, u * 7), _fill(col));
  c.drawCircle(o + Offset(-u * 2.6, -u * 2.4), u * 1.3, _fill(const Color(0x88FFFFFF)));
}

void _heartsAround(Canvas c, PrismGeo g, List<Color> cols, int seed) {
  final u = g.u;
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi * 2 / 6 + 0.4;
    final o = g.center + Offset(math.cos(a) * g.size * 0.5, math.sin(a) * g.size * 0.4 - u * 6);
    c.drawPath(_heart(o, u * (2.2 + _rnd(seed, i) * 1.8)), _fill(cols[i % cols.length]));
  }
}

void _crystals(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  for (final (o, h, a) in [(g.left + Offset(-u * 2, u * 3), 12.0, -0.3), (g.right + Offset(u * 2, u * 4), 10.0, 0.35), (g.front + Offset(u * 6, u * 2), 8.0, 0.15)]) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    final p = Path()
      ..moveTo(0, -u * h)
      ..lineTo(u * 2.6, -u * h * 0.7)
      ..lineTo(u * 2.6, 0)
      ..lineTo(-u * 2.6, 0)
      ..lineTo(-u * 2.6, -u * h * 0.7)
      ..close();
    c.drawPath(p, _fill(col.withValues(alpha: 0.85)));
    c.drawPath(
      Path()
        ..moveTo(0, -u * h)
        ..lineTo(u * 2.6, -u * h * 0.7)
        ..lineTo(u * 2.6, 0)
        ..lineTo(0, 0)
        ..close(),
      _fill(const Color(0x33000000)),
    );
    c.restore();
  }
}

void _mushroomsAtBase(Canvas c, PrismGeo g, Color cap) {
  final u = g.u;
  for (final (o, sc) in [(g.left + Offset(u * 1, u * 2), 1.0), (g.right + Offset(-u * 2, u * 3), 0.8), (g.front + Offset(-u * 8, u * 2), 0.6)]) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - u * 2 * sc, o.dy - u * 8 * sc, u * 4 * sc, u * 8 * sc), Radius.circular(u * sc)), _fill(_c(0xFFF7EBD7)));
    c.drawArc(Rect.fromCenter(center: o - Offset(0, u * 8 * sc), width: u * 14 * sc, height: u * 11 * sc), math.pi, math.pi, true, _fill(cap));
    for (final d in [Offset(-u * 3.4 * sc, -u * 10 * sc), Offset(u * 2.6 * sc, -u * 11 * sc), Offset(0, -u * 12.4 * sc)]) {
      c.drawCircle(o + d, u * 1.2 * sc, _fill(const Color(0xFFFFFFFF)));
    }
  }
}

void _notes(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  for (final (o, sc) in [(g.apex + Offset(u * 18, -u * 2), 1.0), (g.apex + Offset(-u * 22, u * 6), 0.8), (g.right + Offset(u * 4, -u * 26), 0.7)]) {
    c.drawOval(Rect.fromCenter(center: o, width: u * 5 * sc, height: u * 3.6 * sc), _fill(col));
    c.drawLine(o + Offset(u * 2.3 * sc, 0), o + Offset(u * 2.3 * sc, -u * 11 * sc), _line(col, u * 0.9 * sc));
    c.drawLine(o + Offset(u * 2.3 * sc, -u * 11 * sc), o + Offset(u * 6 * sc, -u * 8 * sc), _line(col, u * 1.4 * sc));
  }
}

void _bolt(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = g.apex - Offset(u * 2, u * 22);
  final p = Path()
    ..moveTo(o.dx + u * 3, o.dy)
    ..lineTo(o.dx - u * 4, o.dy + u * 11)
    ..lineTo(o.dx + u * 1, o.dy + u * 11)
    ..lineTo(o.dx - u * 2, o.dy + u * 21)
    ..lineTo(o.dx + u * 6, o.dy + u * 8)
    ..lineTo(o.dx + u * 1, o.dy + u * 8)
    ..close();
  c.drawPath(p, _glow(col.withValues(alpha: 0.6), u * 2));
  c.drawPath(p, _fill(col));
}

void _sketchLines(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final pen = _line(col.withValues(alpha: 0.7), u * 0.7);
  for (final (a, b) in [(g.apex, g.left), (g.apex, g.front), (g.apex, g.right), (g.left, g.front), (g.front, g.right), (g.left, g.back), (g.back, g.right), (g.apex, g.back)]) {
    c.drawLine(a + Offset(-u * 0.8, u * 0.6), b + Offset(u * 1.2, -u * 0.4), pen);
    c.drawLine(a + Offset(u * 0.6, -u * 0.5), b + Offset(-u * 0.6, u * 0.8), pen);
  }
  c.save();
  c.clipPath(g.rightFace);
  for (var x = g.apex.dx - g.size; x < g.right.dx + g.size; x += u * 3) {
    c.drawLine(Offset(x, g.apex.dy), Offset(x + g.size * 0.6, g.front.dy), pen..color = col.withValues(alpha: 0.3));
  }
  c.restore();
}

void _pixelSparks(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  for (final o in [g.apex + Offset(u * 16, -u * 4), g.left + Offset(-u * 8, -u * 20), g.right + Offset(u * 6, -u * 30)]) {
    for (final d in [Offset.zero, Offset(u * 3, 0), Offset(-u * 3, 0), Offset(0, u * 3), Offset(0, -u * 3)]) {
      c.drawRect(Rect.fromCenter(center: o + d, width: u * 3, height: u * 3), _fill(col));
    }
  }
}

void _candyStripes(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var x = g.left.dx - g.size; x < g.right.dx + g.size; x += u * 9) {
    c.drawLine(Offset(x, g.apex.dy), Offset(x + g.size * 0.7, g.front.dy + u * 5), _line(col.withValues(alpha: 0.7), u * 3.4)..strokeCap = StrokeCap.butt);
  }
  c.restore();
}

void _constellationAround(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final pts = [g.apex + Offset(-u * 30, -u * 4), g.apex + Offset(-u * 18, -u * 18), g.apex + Offset(u * 2, -u * 22), g.apex + Offset(u * 22, -u * 14), g.right + Offset(u * 10, -u * 16)];
  for (var i = 0; i + 1 < pts.length; i++) {
    c.drawLine(pts[i], pts[i + 1], _line(col.withValues(alpha: 0.6), u * 0.6));
  }
  for (final p in pts) {
    _sparkle(c, p, u * 2.4, col);
  }
}

void _sunBehind(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = g.apex + Offset(u * 20, u * 2);
  _rays(c, o, u * 34, 14, col.withValues(alpha: 0.25));
  c.drawCircle(o, u * 22, _glow(col.withValues(alpha: 0.6), u * 8));
  c.drawCircle(o, u * 16, _fill(col));
}

void _moonBehind(Canvas c, PrismGeo g, Color col, Color sky) {
  final u = g.u;
  _moon(c, g.apex + Offset(-u * 24, u * 4), u * 13, col, sky, crescent: true);
}

void _archBehind(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final r = Rect.fromLTRB(g.left.dx - u * 6, g.apex.dy - u * 22, g.right.dx + u * 6, g.front.dy + u * 6);
  final arch = Path()
    ..moveTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + r.width * 0.5)
    ..quadraticBezierTo(r.left, r.top, r.center.dx, r.top)
    ..quadraticBezierTo(r.right, r.top, r.right, r.top + r.width * 0.5)
    ..lineTo(r.right, r.bottom);
  c.drawPath(arch, _line(col, u * 3));
  c.drawPath(arch.shift(Offset(0, u * 4)), _line(col.withValues(alpha: 0.4), u * 1.2));
}

void _fanBehind(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = _lerp(g.left, g.right, 0.5) + Offset(0, u * 6);
  for (var i = 0; i <= 8; i++) {
    final a = math.pi + i * math.pi / 8;
    c.drawLine(o, o + Offset(math.cos(a) * g.size * 0.75, math.sin(a) * g.size * 0.75), _line(col, u * 1));
  }
  for (final r in [0.5, 0.75]) {
    c.drawArc(Rect.fromCircle(center: o, radius: g.size * r), math.pi, math.pi, false, _line(col, u * 1.2));
  }
}

void _cloudsAtBase(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  _cloud(c, g.left + Offset(u * 4, u * 4), u * 30, col);
  _cloud(c, g.right + Offset(-u * 2, u * 6), u * 26, col);
  _cloud(c, g.front + Offset(u * 2, u * 2), u * 22, col);
}

void _waterline(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final y = _lerp(g.apex, g.front, 0.8).dy;
  final p = Path()..moveTo(g.left.dx - u * 20, y);
  for (var i = 0; i <= 10; i++) {
    p.lineTo(g.left.dx - u * 20 + i * (g.right.dx - g.left.dx + u * 40) / 10, y + math.sin(i * 1.3) * u * 2);
  }
  p
    ..lineTo(g.right.dx + u * 20, g.front.dy + u * 20)
    ..lineTo(g.left.dx - u * 20, g.front.dy + u * 20)
    ..close();
  c.save();
  c.clipPath(g.outline);
  c.drawPath(p, _fill(col.withValues(alpha: 0.55)));
  c.drawPath(p, _line(const Color(0xCCFFFFFF), u * 0.8)..style = PaintingStyle.stroke);
  c.restore();
}

void _patchesOfLight(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var i = 0; i < cols.length; i++) {
    final y = _lerp(g.apex, g.front, 0.2 + i * 0.16).dy;
    c.drawRect(Rect.fromLTRB(g.left.dx, y, g.right.dx, y + u * 8), _fill(cols[i].withValues(alpha: 0.45)));
  }
  c.restore();
}

void _halo(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = g.apex - Offset(0, u * 8);
  c.drawOval(Rect.fromCenter(center: o, width: u * 20, height: u * 6), _line(col, u * 2));
  c.drawOval(Rect.fromCenter(center: o, width: u * 24, height: u * 8), _glow(col.withValues(alpha: 0.4), u * 2));
}

void _anchor(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final o = g.front + Offset(0, u * 5);
  final line = _line(col, u * 1.8);
  c.drawLine(o, o + Offset(0, u * 14), line);
  c.drawLine(o + Offset(-u * 5, u * 4), o + Offset(u * 5, u * 4), line);
  c.drawArc(Rect.fromCircle(center: o + Offset(0, u * 8), radius: u * 7), 0.2, math.pi - 0.4, false, line);
  c.drawCircle(o - Offset(0, u * 1.5), u * 1.8, line);
}

void _bridge(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  final a = g.left + Offset(-u * 30, u * 2), b = g.right + Offset(u * 30, u * 2);
  final top = Path()..moveTo(a.dx, a.dy);
  top.quadraticBezierTo(g.center.dx, g.front.dy - u * 38, b.dx, b.dy);
  c.drawPath(top, _line(col, u * 2));
  for (var i = 1; i < 10; i++) {
    final t = i / 10;
    final pt = _quad(a, Offset(g.center.dx, g.front.dy - u * 38), b, t);
    c.drawLine(pt, Offset(pt.dx, a.dy), _line(col.withValues(alpha: 0.7), u * 0.7));
  }
  c.drawLine(a, b, _line(col, u * 2.4));
}

void _keys(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  for (var i = 0; i < cols.length; i++) {
    final top = _lerp(g.left, g.right, 0.2 + i * 0.3);
    final o = top + Offset(0, u * 8);
    c.drawLine(top, o, _line(const Color(0xFFE8C55A), u * 0.6));
    c.drawCircle(o + Offset(0, u * 2.4), u * 2.4, _line(cols[i], u * 1.2));
    c.drawLine(o + Offset(0, u * 4.8), o + Offset(0, u * 12), _line(cols[i], u * 1.3));
    c.drawLine(o + Offset(0, u * 10), o + Offset(u * 2.4, u * 10), _line(cols[i], u * 1.3));
    c.drawLine(o + Offset(0, u * 12), o + Offset(u * 2.4, u * 12), _line(cols[i], u * 1.3));
  }
}

void _nested(Canvas c, PrismGeo g, ui.Image? logo, List<Color> tints) {
  for (var i = 0; i < tints.length; i++) {
    final sc = 0.72 - i * 0.2;
    final sub = PrismGeo(g.s, scale: g.size / g.s * sc, cy: (g.center.dy + g.size * (1 - sc) * 0.14) / g.s);
    drawScenePrism(c, sub, logo, tint: tints[i]);
  }
}

void _splitDayNight(Canvas c, PrismGeo g) {
  final u = g.u;
  c.save();
  c.clipPath(g.leftFace);
  c.drawPath(g.leftFace, _fill(const Color(0x55FFB627)));
  c.restore();
  c.save();
  c.clipPath(g.rightFace);
  c.drawPath(g.rightFace, _fill(const Color(0x553A2C8C)));
  c.restore();
  c.drawCircle(g.apex + Offset(-u * 22, u * 2), u * 6, _fill(const Color(0xFFFFC94D)));
  _moon(c, g.apex + Offset(u * 22, u * 2), u * 5.5, const Color(0xFFF4F1DE), const Color(0xFF1A1450), crescent: true);
}

void _fog(Canvas c, PrismGeo g, Color col) {
  final u = g.u;
  for (var i = 0; i < 4; i++) {
    final y = _lerp(g.apex, g.front, 0.35 + i * 0.2).dy;
    c.drawOval(
      Rect.fromCenter(center: Offset(g.center.dx + (i.isEven ? -u * 8 : u * 10), y), width: g.size * 1.3, height: u * 9),
      _glow(col.withValues(alpha: 0.45), u * 4),
    );
  }
}

void _tapestry(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  c.save();
  c.clipPath(g.outline);
  for (var i = 0; i < 14; i++) {
    final x = g.left.dx + i * (g.right.dx - g.left.dx) / 13;
    c.drawLine(Offset(x, g.apex.dy), Offset(x, g.front.dy + u * 4), _line(cols[i % cols.length].withValues(alpha: 0.55), u * 1.4));
  }
  for (var j = 0; j < 8; j++) {
    final y = g.apex.dy + j * (g.front.dy - g.apex.dy) / 7;
    c.drawLine(Offset(g.left.dx, y), Offset(g.right.dx, y), _line(cols[(j + 2) % cols.length].withValues(alpha: 0.4), u * 1.2));
  }
  c.restore();
}

void _kaleido(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  final o = g.center + Offset(0, u * 4);
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a) * g.s * 0.6, o.dy + math.sin(a) * g.s * 0.6)
        ..lineTo(o.dx + math.cos(a + 0.26) * g.s * 0.6, o.dy + math.sin(a + 0.26) * g.s * 0.6)
        ..close(),
      _fill(cols[i % cols.length].withValues(alpha: 0.35)),
    );
  }
}

void _pages(Canvas c, PrismGeo g, Color paper, Color ink) {
  final u = g.u;
  for (var i = 0; i < 3; i++) {
    c.save();
    c.translate(g.center.dx, g.front.dy + u * 6);
    c.rotate(-0.22 + i * 0.22);
    final r = Rect.fromCenter(center: Offset(0, -u * 2), width: g.size * 0.6, height: u * 12);
    c.drawRect(r, _fill(paper));
    for (var k = 0; k < 3; k++) {
      c.drawLine(Offset(r.left + u * 3, r.top + u * (3 + k * 3)), Offset(r.right - u * (3 + k * 4), r.top + u * (3 + k * 3)), _line(ink.withValues(alpha: 0.5), u * 0.6));
    }
    c.restore();
  }
}

void _garden(Canvas c, PrismGeo g, List<Color> cols) {
  final u = g.u;
  for (var i = 0; i < 9; i++) {
    final x = g.left.dx - u * 18 + i * (g.right.dx - g.left.dx + u * 36) / 8;
    final base = Offset(x, g.front.dy + u * 10);
    final h = u * (10 + (i * 7 % 5) * 3);
    c.drawLine(base, base - Offset(0, h), _line(const Color(0xFF4E8B48), u * 1));
    c.drawPath(_leafPath(base - Offset(u * 2, h * 0.5), u * 2.4, -0.9), _fill(const Color(0xFF4E8B48)));
    _flower(c, base - Offset(0, h), u * 4.6, cols[i % cols.length], _c(0xFFFFE16B), petals: 5 + i % 3);
  }
}

// ── Scenes ─────────────────────────────────────────────────────────────

/// A themed backdrop. [v] picks one of its variants (palette and layout).
void paintIconScene(Canvas c, double s, String scene, int v, int seed) {
  if (scene.startsWith('flag.')) {
    paintFlagScene(c, s, scene.substring(5), v, seed);
    return;
  }
  final k = v % 5;
  switch (scene) {
    case 'christmas':
      final skies = [
        [_c(0xFF0B1A3A), _c(0xFF22407A)],
        [_c(0xFF7A0F1E), _c(0xFF2E0610)],
        [_c(0xFF0E3B2C), _c(0xFF06201A)],
        [_c(0xFF1C2B5A), _c(0xFF6A4BA0)],
        [_c(0xFF3A1210), _c(0xFFA4331F)],
      ][k];
      _sky(c, s, skies);
      if (k == 1 || k == 4) {
        for (var i = 0; i < 14; i++) {
          c.drawCircle(Offset(_rnd(seed, i) * s, _rnd(seed, i + 20) * s), s * (0.02 + _rnd(seed, i + 40) * 0.04),
              _glow([_c(0xFFFFD34D), _c(0xFFFF6B6B), _c(0xFF6BE3A0)][i % 3].withValues(alpha: 0.35), s * 0.012));
        }
      } else {
        _stars(c, s, 30, _c(0xFFFFFFFF), seed);
      }
      _hills(c, s, 0.82, _c(0xFFDCE8F7), seed: seed);
      for (var i = 0; i < 6; i++) {
        _pine(c, Offset(s * (0.05 + i * 0.18 + _rnd(seed, i) * 0.05), s * (0.86 + _rnd(seed, i + 3) * 0.04)), s * (0.16 + _rnd(seed, i + 6) * 0.1),
            k == 2 ? _c(0xFF0A2E20) : _c(0xFF1B5E3A), snow: _c(0xFFF4FAFF));
      }
      _hills(c, s, 0.92, _c(0xFFF4FAFF), seed: seed + 3, amp: 0.03);
      _snowfall(c, s, 60, seed);
    case 'halloween':
      final skies = [
        [_c(0xFF1B0B33), _c(0xFF5A1E6E)],
        [_c(0xFFFF8A1F), _c(0xFF5A1A0A)],
        [_c(0xFF0B1A1A), _c(0xFF2A4A3A)],
        [_c(0xFF2A0A2A), _c(0xFFB3401A)],
        [_c(0xFF101028), _c(0xFF3A2A6E)],
      ][k];
      _sky(c, s, skies);
      _stars(c, s, 18, _c(0xFFFFE9B0), seed, maxY: 0.4);
      _moon(c, Offset(s * (k.isEven ? 0.74 : 0.26), s * 0.22), s * 0.11, _c(0xFFFFE9A8), skies.first, crescent: k == 3);
      for (var i = 0; i < 4; i++) {
        _bat(c, Offset(s * (0.22 + i * 0.19), s * (0.22 + _rnd(seed, i) * 0.12)), s * (0.08 + _rnd(seed, i + 2) * 0.04), _c(0xFF120818));
      }
      _hills(c, s, 0.84, _c(0xFF120818), seed: seed);
      for (var i = 0; i < 3; i++) {
        final o = Offset(s * (0.15 + i * 0.35), s * 0.85);
        c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: o, width: s * 0.07, height: s * 0.09), topLeft: Radius.circular(s * 0.035), topRight: Radius.circular(s * 0.035)), _fill(_c(0xFF2A2236)));
      }
    case 'harvest':
      final skies = [
        [_c(0xFFF7B267), _c(0xFFB5532A)],
        [_c(0xFF7A3B1E), _c(0xFF3A1A0A)],
        [_c(0xFFFFE0B2), _c(0xFFE08A3C)],
        [_c(0xFF8C4A2F), _c(0xFFD9A05B)],
        [_c(0xFF4A2A14), _c(0xFFB5532A)],
      ][k];
      _sky(c, s, skies);
      c.drawCircle(Offset(s * 0.5, s * 0.78), s * 0.42, _glow(_c(0xFFFFD27A).withValues(alpha: 0.45), s * 0.08));
      _hills(c, s, 0.8, _c(0xFF8C5A2B), seed: seed);
      for (var i = 0; i < 16; i++) {
        final x = s * i / 15;
        c.drawLine(Offset(x, s), Offset(x + s * 0.01, s * 0.8), _line(_c(0xFFE8C068), s * 0.006));
        c.drawOval(Rect.fromCenter(center: Offset(x + s * 0.01, s * 0.79), width: s * 0.014, height: s * 0.04), _fill(_c(0xFFE8C068)));
      }
      for (var i = 0; i < 10; i++) {
        c.drawPath(_maple(Offset(_rnd(seed, i) * s, _rnd(seed, i + 9) * s * 0.7), s * (0.022 + _rnd(seed, i + 3) * 0.018), _rnd(seed, i + 6) * 6),
            _fill([_c(0xFFD7263D), _c(0xFFF26B38), _c(0xFFFFB627), _c(0xFF8C3B1E)][i % 4].withValues(alpha: 0.85)));
      }
    case 'fireworks':
      final skies = [
        [_c(0xFF050A1F), _c(0xFF1C1650)],
        [_c(0xFF0A0A0A), _c(0xFF2A2A2A)],
        [_c(0xFF14062E), _c(0xFF4A1A5E)],
        [_c(0xFF0A1A2E), _c(0xFF0E3B5C)],
        [_c(0xFF1A0E05), _c(0xFF4A2A0A)],
      ][k];
      _sky(c, s, skies);
      _stars(c, s, 20, _c(0xFFFFFFFF), seed);
      final cols = [_c(0xFFFFD34D), _c(0xFFFF5E8A), _c(0xFF5CE1E6), _c(0xFFB37BFF), _c(0xFF7CFF6B)];
      for (var i = 0; i < 4; i++) {
        _firework(c, Offset(s * (0.18 + i * 0.22), s * (0.18 + _rnd(seed, i) * 0.2)), s * (0.1 + _rnd(seed, i + 4) * 0.06), cols[(i + k) % cols.length], seed + i);
      }
      _skyline(c, s, 0.95, _c(0xFF05050F), seed: seed);
      _confetti(c, s, cols, seed, k == 1 ? 40 : 14);
    case 'hearts':
      final skies = [
        [_c(0xFFFFC2D9), _c(0xFFFF6F9B)],
        [_c(0xFF7A0F2E), _c(0xFFD7263D)],
        [_c(0xFFFFF0F4), _c(0xFFF7B7CE)],
        [_c(0xFF3A0A2A), _c(0xFF9C1F55)],
        [_c(0xFFFFE3D9), _c(0xFFFF8A80)],
      ][k];
      _sky(c, s, skies);
      for (var i = 0; i < 16; i++) {
        c.drawPath(_heart(Offset(_rnd(seed, i) * s, _rnd(seed, i + 9) * s), s * (0.02 + _rnd(seed, i + 3) * 0.035)),
            _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.15 + _rnd(seed, i + 2) * 0.2)));
      }
      c.drawCircle(Offset(s * 0.5, s * 0.55), s * 0.4, _glow(_c(0xFFFFFFFF).withValues(alpha: 0.25), s * 0.08));
    case 'meadow':
      final skies = [
        [_c(0xFFBDE0FE), _c(0xFFE8F6FF)],
        [_c(0xFFFFF1C1), _c(0xFFFFD6E8)],
        [_c(0xFFCDB4DB), _c(0xFFFFF0F7)],
        [_c(0xFF9ED8F0), _c(0xFFDFF5E1)],
        [_c(0xFFFFE5B4), _c(0xFFC1F0D0)],
      ][k];
      _sky(c, s, skies);
      _cloud(c, Offset(s * 0.22, s * 0.2), s * 0.26, const Color(0xEEFFFFFF));
      _cloud(c, Offset(s * 0.78, s * 0.14), s * 0.2, const Color(0xDDFFFFFF));
      _hills(c, s, 0.8, _c(0xFF8FD18A), seed: seed);
      _hills(c, s, 0.88, _c(0xFF6BBF6A), seed: seed + 2, amp: 0.03);
      final cols = [_c(0xFFFF8FB1), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFFFFFFFF)];
      for (var i = 0; i < 18; i++) {
        _flower(c, Offset(_rnd(seed, i) * s, s * (0.84 + _rnd(seed, i + 4) * 0.14)), s * (0.012 + _rnd(seed, i + 2) * 0.01), cols[i % cols.length], _c(0xFFFFD34D));
      }
      if (k.isOdd) {
        _egg(c, Offset(s * 0.16, s * 0.86), s * 0.04, _c(0xFFB39DFF), _c(0xFFFFFFFF));
        _egg(c, Offset(s * 0.86, s * 0.88), s * 0.035, _c(0xFFFFC2D9), _c(0xFF6BBF6A));
      }
    case 'lanterns':
      final skies = [
        [_c(0xFFC8102E), _c(0xFF6E0A14)],
        [_c(0xFF14062E), _c(0xFF6E0A2E)],
        [_c(0xFF8C0A14), _c(0xFF3A0508)],
        [_c(0xFFE8B04A), _c(0xFFC8102E)],
        [_c(0xFFFF4A2E), _c(0xFF8C0A14)],
      ][k];
      _sky(c, s, skies);
      // Gold plum blossoms scattered across the sky.
      for (var i = 0; i < 12; i++) {
        _flower(c, Offset(_rnd(seed, i) * s, _rnd(seed, i + 9) * s), s * (0.012 + _rnd(seed, i + 2) * 0.01), _c(0xFFE8C55A).withValues(alpha: 0.35), _c(0xFFE8C55A).withValues(alpha: 0.5));
      }
      for (final (x, len, r) in [(0.27, 0.14, 0.05), (0.73, 0.2, 0.045)]) {
        _lantern(c, Offset(s * x, 0), s * r, _c(0xFFE0241E), _c(0xFFE8C55A), string: s * len);
      }
      _firecrackers(c, Offset(s * 0.2, s * 0.32), s * 0.36, s * 0.028);
      _firecrackers(c, Offset(s * 0.8, s * 0.38), s * 0.3, s * 0.028);
      // A row of gold ingots and coins along the bottom.
      c.drawRect(Rect.fromLTWH(0, s * 0.9, s, s * 0.1), _fill(_c(0xFF5A0508)));
      for (var x = s * 0.04; x < s; x += s * 0.08) {
        c.drawPath(_star(Offset(x, s * 0.92), s * 0.016, points: 4, inner: 0.45), _fill(_c(0xFFE8C55A).withValues(alpha: 0.7)));
      }
    case 'midautumn':
      // Mid-Autumn: a huge full moon with the jade rabbit, drifting clouds,
      // osmanthus blossoms and mooncakes.
      final skies = [
        [_c(0xFF0A1238), _c(0xFF243C7A)],
        [_c(0xFF0A2A3A), _c(0xFF1F6E7A)],
        [_c(0xFF1A0E3A), _c(0xFF4A2A7A)],
        [_c(0xFF05101F), _c(0xFF0F3A5C)],
        [_c(0xFF2A1A4A), _c(0xFFB0476A)],
      ][k];
      _sky(c, s, skies);
      _stars(c, s, 18, _c(0xFFFFF1C1), seed, maxY: 0.6);
      final mo = Offset(s * 0.36, s * 0.36);
      final mr = s * 0.17;
      c.drawCircle(mo, mr * 1.35, _glow(_c(0xFFFFE9A8).withValues(alpha: 0.45), s * 0.08));
      c.drawCircle(mo, mr, _fill(_c(0xFFFFF0C2)));
      for (final (dx, dy, r) in [(-0.4, -0.3, 0.12), (0.35, 0.25, 0.09), (-0.15, 0.45, 0.07), (0.5, -0.35, 0.06)]) {
        c.drawCircle(mo + Offset(dx * mr, dy * mr), r * mr, _fill(_c(0xFFF2DC9A)));
      }
      _rabbit(c, mo + Offset(-mr * 0.35, -mr * 0.05), mr * 0.28, _c(0xFFE6C77A));
      final cloud = _mix(skies.last, const Color(0xFFFFFFFF), 0.25);
      _auspiciousCloud(c, Offset(s * 0.3, s * 0.5), s * 0.14, cloud, skies.first.withValues(alpha: 0.5));
      _auspiciousCloud(c, Offset(s * 0.74, s * 0.28), s * 0.12, cloud, skies.first.withValues(alpha: 0.5));
      // Osmanthus branch in the corner.
      final br = Path()
        ..moveTo(s * 1.02, s * 0.58)
        ..quadraticBezierTo(s * 0.86, s * 0.6, s * 0.74, s * 0.7);
      c.drawPath(br, _line(_c(0xFF3A2414), s * 0.012));
      for (var i = 0; i < 14; i++) {
        final o = Offset(s * (0.74 + _rnd(seed, i) * 0.26), s * (0.56 + _rnd(seed, i + 4) * 0.16));
        c.drawCircle(o, s * 0.009, _fill(_c(0xFFFFB627)));
      }
      _lantern(c, Offset(s * 0.66, 0), s * 0.036, _c(0xFFFF8A1F), _c(0xFFE8C55A), string: s * (k.isEven ? 0.38 : 0.32));
    case 'seollal':
      // Seollal: a snowy morning over a hanok roof, a shield kite in the
      // sky and saekdong rainbow stripes.
      final skies = [
        [_c(0xFFBFE0FF), _c(0xFFF4F8FF)],
        [_c(0xFFFFD9E4), _c(0xFFFFF6EC)],
        [_c(0xFF8EC9F0), _c(0xFFEAF6FF)],
        [_c(0xFF1F2E5C), _c(0xFF6A7FB8)],
        [_c(0xFFFFE6B8), _c(0xFFF4FBFF)],
      ][k];
      _sky(c, s, skies);
      if (k == 3) _stars(c, s, 16, _c(0xFFFFFFFF), seed, maxY: 0.5);
      {
        final o = Offset(s * 0.74, s * 0.3);
        c.drawCircle(o, s * 0.12, _glow((k == 3 ? _c(0xFFFFF4D6) : _c(0xFFFF6B5A)).withValues(alpha: 0.35), s * 0.05));
        c.drawCircle(o, s * 0.07, _fill(k == 3 ? _c(0xFFFFF4D6) : _c(0xFFFF6B5A)));
      }
      _mountains(c, s, 0.68, _mix(skies.last, _c(0xFF5A6E9A), 0.45), _c(0xFFFFFFFF), seed);
      _yeon(c, Offset(s * 0.3, s * 0.32), s * 0.09, -0.2);
      c.drawLine(Offset(s * 0.3, s * 0.38), Offset(s * 0.22, s * 0.8), _line(_c(0x66333333), s * 0.003));
      _hanokRoof(c, s, 0.78, 0.0, 1.0, k == 3 ? _c(0xFF2A2E3E) : _c(0xFF3E4656), _c(0xFFF2EBDD));
      // Snow on the roof ridge.
      c.drawRect(Rect.fromLTWH(s * 0.12, s * 0.685, s * 0.76, s * 0.012), _fill(_c(0xFFFFFFFF)));
      // A saekdong band under the eaves.
      for (var i = 0; i < _saekdong.length; i++) {
        c.drawRect(Rect.fromLTWH(0, s * (0.8 + i * 0.009), s, s * 0.009), _fill(_saekdong[i].withValues(alpha: 0.9)));
      }
      _snowfall(c, s, 18, seed);
    case 'diyas':
      final skies = [
        [_c(0xFF1A0B3A), _c(0xFF4A1A6E)],
        [_c(0xFF2E0A1A), _c(0xFF8C1F3A)],
        [_c(0xFF0A1A3A), _c(0xFF3A1A6E)],
        [_c(0xFF3A1A0A), _c(0xFF8C3B0A)],
        [_c(0xFF14062E), _c(0xFFC62828)],
      ][k];
      _sky(c, s, skies);
      // Rangoli rosette behind.
      final o = Offset(s * 0.5, s * 0.56);
      for (var r = 0; r < 3; r++) {
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6 + r * 0.26;
          final pt = o + Offset(math.cos(a), math.sin(a)) * s * (0.2 + r * 0.1);
          c.drawCircle(pt, s * 0.022, _fill([_c(0xFFFF9F1C), _c(0xFFFF5E8A), _c(0xFF5CE1E6)][r].withValues(alpha: 0.4)));
        }
      }
      _stars(c, s, 14, _c(0xFFFFE9B0), seed, maxY: 0.35);
      for (var i = 0; i < 5; i++) {
        _diya(c, Offset(s * (0.1 + i * 0.2), s * 0.92), s * 0.04, _c(0xFFB5532A), _c(0xFFFFB627));
      }
    case 'powder':
      final skies = [
        [_c(0xFFFFF7FB), _c(0xFFFFE8F0)],
        [_c(0xFFFFF4D6), _c(0xFFFFE0F0)],
        [_c(0xFFEAF6FF), _c(0xFFFFEFF7)],
        [_c(0xFFFDF0FF), _c(0xFFE0FFF4)],
        [_c(0xFFFFFFFF), _c(0xFFFFF0E0)],
      ][k];
      _sky(c, s, skies);
      final cols = [_c(0xFFFF3D7F), _c(0xFFFFC300), _c(0xFF1FB5FF), _c(0xFF7CDB3A), _c(0xFFB04BFF), _c(0xFFFF7A00)];
      for (var i = 0; i < 9; i++) {
        c.drawCircle(Offset(_rnd(seed, i) * s, _rnd(seed, i + 9) * s), s * (0.12 + _rnd(seed, i + 3) * 0.1), _glow(cols[(i + k) % cols.length].withValues(alpha: 0.55), s * 0.05));
      }
    case 'crescent':
      final skies = [
        [_c(0xFF0A2A2E), _c(0xFF0F5C4D)],
        [_c(0xFF0A0E2E), _c(0xFF2A1A5E)],
        [_c(0xFF14283A), _c(0xFF3A6E8C)],
        [_c(0xFF0F3D3A), _c(0xFFC9A227)],
        [_c(0xFF1A0E2E), _c(0xFF0F5C4D)],
      ][k];
      _sky(c, s, skies);
      _stars(c, s, 26, _c(0xFFFFF1C1), seed, maxY: 0.5);
      // Geometric lattice.
      for (var x = 0.0; x <= s; x += s * 0.16) {
        for (var y = 0.0; y <= s; y += s * 0.16) {
          c.drawPath(_star(Offset(x, y), s * 0.04, points: 8, inner: 0.6), _line(_c(0xFFE8C55A).withValues(alpha: 0.12), s * 0.004));
        }
      }
      _skyline(c, s, 0.92, _c(0xFF051A18), domes: true, seed: seed);
      for (final (x, len) in [(0.22, 0.16), (0.8, 0.24)]) {
        _lantern(c, Offset(s * x, 0), s * 0.034, _c(0xFFFFB627), _c(0xFFE8C55A), string: s * len);
      }
    case 'eidfitr':
      // Eid al-Fitr: a festive room seen through a carved arch, with paper
      // stars, a string of lights and the new moon outside.
      final skies = [
        [_c(0xFFFF9EB5), _c(0xFFFFD27A)],
        [_c(0xFF0F6E6A), _c(0xFF8FE3C8)],
        [_c(0xFF8A6BD1), _c(0xFFFFB38A)],
        [_c(0xFF2A1450), _c(0xFF8A2F7A)],
        [_c(0xFFFF7A6B), _c(0xFFFFE0A3)],
      ][k];
      final wall = [_c(0xFF7A1F4A), _c(0xFF06403E), _c(0xFF3E2470), _c(0xFF150A2A), _c(0xFF7A2A1A)][k];
      final gold = _c(0xFFFFD36B);
      c.drawRect(Rect.fromLTWH(0, 0, s, s), _fill(wall));
      // Wall pattern: a soft eight-point star lattice.
      for (var x = 0.0; x <= s; x += s * 0.12) {
        for (var y = 0.0; y <= s; y += s * 0.12) {
          c.drawPath(_star(Offset(x, y), s * 0.03, points: 8, inner: 0.7), _fill(gold.withValues(alpha: 0.08)));
        }
      }
      final arch = _pointedArch(s, 0.5, 0.48, 1.05, 0.46, 0.2);
      c.save();
      c.clipPath(Path.from(arch)..close());
      _sky(c, s, skies);
      if (k == 3) _stars(c, s, 20, _c(0xFFFFF1C1), seed, maxY: 0.5);
      _moon(c, Offset(s * 0.6, s * 0.33), s * 0.045, _c(0xFFFFF4C9), skies.first, crescent: true);
      _hills(c, s, 0.86, _mix(skies.last, wall, 0.5), amp: 0.04, seed: seed);
      c.restore();
      c.drawPath(arch, _line(gold, s * 0.016));
      c.drawPath(_pointedArch(s, 0.5, 0.54, 1.05, 0.46, 0.17), _line(gold.withValues(alpha: 0.45), s * 0.006));
      // A string of lights swagged across the arch.
      final la = Offset(s * 0.18, s * 0.22), lb = Offset(s * 0.82, s * 0.22);
      final swag = Path()
        ..moveTo(la.dx, la.dy)
        ..quadraticBezierTo(s * 0.5, s * 0.44, lb.dx, lb.dy);
      c.drawPath(swag, _line(_c(0xFF3A2A10), s * 0.004));
      final cols = [_c(0xFFFFD36B), _c(0xFFFF7AA8), _c(0xFF6BE3D4), _c(0xFFFFFFFF)];
      for (var i = 1; i < 10; i++) {
        final t = i / 10;
        final pt = Offset(la.dx + (lb.dx - la.dx) * t, la.dy + s * 0.14 * 2 * t * (1 - t));
        c.drawCircle(pt, s * 0.014, _glow(cols[i % 4].withValues(alpha: 0.6), s * 0.012));
        c.drawCircle(pt, s * 0.008, _fill(cols[i % 4]));
      }
      // Hanging paper stars on strings.
      for (final (x, len, r) in [(0.22, 0.26, 0.042), (0.79, 0.22, 0.046), (0.25, 0.42, 0.03), (0.76, 0.4, 0.032)]) {
        final o = Offset(s * x, s * (0.12 + len));
        c.drawLine(Offset(s * x, s * 0.1), o - Offset(0, s * r), _line(gold.withValues(alpha: 0.7), s * 0.003));
        c.drawPath(_star(o, s * r, points: 8, inner: 0.55), _fill(gold));
        c.drawPath(_star(o, s * r * 0.55, points: 8, inner: 0.55), _fill(cols[(seed + (x * 10).round()) % 3 + 1]));
      }
      // Patterned floor.
      c.drawRect(Rect.fromLTWH(0, s * 0.86, s, s * 0.14), _fill(_mix(wall, const Color(0xFF000000), 0.35)));
      for (var x = 0.0; x < s; x += s * 0.08) {
        c.drawPath(_star(Offset(x + s * 0.04, s * 0.9), s * 0.018, points: 4, inner: 0.4), _fill(gold.withValues(alpha: 0.35)));
      }
      if (k == 1 || k == 4) _confetti(c, s, cols, seed, 16);
    case 'eidadha':
      // Eid al-Adha: golden desert dunes, palms, a flock grazing and the
      // sun (or moon) low on the horizon.
      final skies = [
        [_c(0xFF7FB8E8), _c(0xFFFFD9A0)],
        [_c(0xFFFFB45A), _c(0xFFFFE7A8)],
        [_c(0xFFB0476A), _c(0xFFFFA25A)],
        [_c(0xFF1E1A4A), _c(0xFF8A4A7A)],
        [_c(0xFF2E7A8A), _c(0xFFF3C77A)],
      ][k];
      final sand = [
        (_c(0xFFE9B872), _c(0xFFD49A52), _c(0xFFB97A3A)),
        (_c(0xFFF2C27A), _c(0xFFE0A050), _c(0xFFC4803A)),
        (_c(0xFFD98A5A), _c(0xFFC06A44), _c(0xFF8E4A34)),
        (_c(0xFF7A5A7A), _c(0xFF5A3E62), _c(0xFF3A2848)),
        (_c(0xFFE4B06E), _c(0xFFC98E50), _c(0xFF9E6A3A)),
      ][k];
      _sky(c, s, skies);
      if (k == 3) {
        _stars(c, s, 26, _c(0xFFFFF1C1), seed, maxY: 0.55);
        _moon(c, Offset(s * 0.72, s * 0.26), s * 0.07, _c(0xFFFFF1C1), skies.first, crescent: true);
      } else {
        final sun = Offset(s * (k == 2 ? 0.3 : 0.7), s * 0.62);
        c.drawCircle(sun, s * 0.2, _glow(_c(0xFFFFF1C1).withValues(alpha: 0.5), s * 0.08));
        c.drawCircle(sun, s * 0.11, _fill(_c(0xFFFFF4D6)));
      }
      _hills(c, s, 0.66, sand.$1, amp: 0.06, seed: seed);
      final dark = _mix(sand.$3, const Color(0xFF000000), 0.45);
      _palm(c, Offset(s * 0.22, s * 0.74), s * 0.36, dark, lean: -0.1);
      _palm(c, Offset(s * 0.3, s * 0.76), s * 0.24, dark, lean: 0.12);
      _palm(c, Offset(s * 0.8, s * 0.74), s * 0.3, dark, lean: 0.1);
      _hills(c, s, 0.78, sand.$2, amp: 0.05, seed: seed + 3);
      _hills(c, s, 0.92, sand.$3, amp: 0.03, seed: seed + 6);
      if (k != 3) {
        for (var i = 0; i < 3; i++) {
          final o = Offset(s * (0.36 + i * 0.07), s * (0.2 + _rnd(seed, i) * 0.06));
          final w = s * 0.022;
          c.drawPath(
            Path()
              ..moveTo(o.dx - w, o.dy)
              ..quadraticBezierTo(o.dx - w / 2, o.dy - w * 0.6, o.dx, o.dy)
              ..quadraticBezierTo(o.dx + w / 2, o.dy - w * 0.6, o.dx + w, o.dy),
            _line(dark.withValues(alpha: 0.7), s * 0.004),
          );
        }
      }
    case 'candles':
      final skies = [
        [_c(0xFF0A1A4A), _c(0xFF1F4E9A)],
        [_c(0xFF0E1430), _c(0xFF3A5A9A)],
        [_c(0xFFDCE8F7), _c(0xFF8FB3E8)],
        [_c(0xFF14062E), _c(0xFF1F4E9A)],
        [_c(0xFF1F2E4A), _c(0xFFC0C8D8)],
      ][k];
      _sky(c, s, skies);
      for (var i = 0; i < 6; i++) {
        c.drawPath(_star(Offset(_rnd(seed, i) * s, _rnd(seed, i + 7) * s * 0.5), s * 0.03, points: 6, inner: 0.58), _line(const Color(0x55FFFFFF), s * 0.004));
      }
      _stars(c, s, 16, _c(0xFFFFFFFF), seed, maxY: 0.4);
    case 'kinara':
      final skies = [
        [_c(0xFF2A0A0A), _c(0xFF6E1414)],
        [_c(0xFF0A2A14), _c(0xFF1A5A2E)],
        [_c(0xFF1A1A1A), _c(0xFF3A2A14)],
        [_c(0xFF6E1414), _c(0xFF0A2A14)],
        [_c(0xFF3A2A14), _c(0xFF8C5A2B)],
      ][k];
      _sky(c, s, skies);
      // Kente-like stripes along the bottom.
      final cols = [_c(0xFFC8102E), _c(0xFF111111), _c(0xFF0B8A3E), _c(0xFFFFC300)];
      for (var i = 0; i < 8; i++) {
        c.drawRect(Rect.fromLTWH(0, s * (0.82 + i * 0.025), s, s * 0.025), _fill(cols[i % 4]));
      }
      for (var x = 0.0; x < s; x += s * 0.06) {
        c.drawRect(Rect.fromLTWH(x, s * 0.82, s * 0.03, s * 0.025), _fill(_c(0xFFFFC300)));
      }
      _stars(c, s, 14, _c(0xFFFFE9B0), seed, maxY: 0.4);
    case 'muertos':
      final skies = [
        [_c(0xFF2A1B3D), _c(0xFF6E2A5E)],
        [_c(0xFFFF9F1C), _c(0xFFC8741A)],
        [_c(0xFF14062E), _c(0xFF3A1A5E)],
        [_c(0xFF6E1A3A), _c(0xFFC8102E)],
        [_c(0xFF0A2A3A), _c(0xFF2A1B3D)],
      ][k];
      _sky(c, s, skies);
      _bunting(c, Offset(-s * 0.02, s * 0.1), Offset(s * 1.02, s * 0.1), s * 0.03, [_c(0xFFFF5E8A), _c(0xFFFFC300), _c(0xFF3AA6FF), _c(0xFF7CDB3A), _c(0xFFB04BFF)], cut: true);
      for (var i = 0; i < 10; i++) {
        final o = Offset(_rnd(seed, i) * s, s * (0.82 + _rnd(seed, i + 3) * 0.16));
        c.drawCircle(o, s * 0.03, _fill([_c(0xFFFF9F1C), _c(0xFFFFC300)][i % 2]));
        c.drawCircle(o, s * 0.017, _fill(_c(0xFFB34700)));
      }
      for (var i = 0; i < 2; i++) {
        _candle(c, Offset(s * (0.12 + i * 0.76), s * 0.86), s * 0.12, s * 0.035, _c(0xFFF7EBD7), _c(0xFFFFB627));
      }
    case 'carnival':
      final skies = [
        [_c(0xFF3A0A5E), _c(0xFF5B2A86)],
        [_c(0xFF0E5C3A), _c(0xFF14283A)],
        [_c(0xFFFF5E8A), _c(0xFFFFB627)],
        [_c(0xFF14062E), _c(0xFF0E5C3A)],
        [_c(0xFF5B2A86), _c(0xFFE8B04A)],
      ][k];
      _sky(c, s, skies);
      _confetti(c, s, [_c(0xFFFFD34D), _c(0xFF7CDB3A), _c(0xFFB04BFF), _c(0xFFFF5E8A), _c(0xFF5CE1E6)], seed, 44);
      _streamersScene(c, s, [_c(0xFFFFD34D), _c(0xFF7CDB3A), _c(0xFFB04BFF)]);
    case 'clover':
      final skies = [
        [_c(0xFF0E6B3A), _c(0xFF06331C)],
        [_c(0xFFB9F2C9), _c(0xFF5FC98A)],
        [_c(0xFF14402A), _c(0xFF2E8B57)],
        [_c(0xFF6BBF6A), _c(0xFF1F5E3A)],
        [_c(0xFF0A2A1A), _c(0xFF169B62)],
      ][k];
      _sky(c, s, skies);
      for (var i = 0; i < 14; i++) {
        _clover(c, Offset(_rnd(seed, i) * s, _rnd(seed, i + 7) * s), s * (0.025 + _rnd(seed, i + 3) * 0.02), const Color(0x33FFFFFF));
      }
      if (k.isEven) {
        final cols = [_c(0xFFFF3B3B), _c(0xFFFF9F1C), _c(0xFFFFE14D), _c(0xFF3DDC84), _c(0xFF3A86FF), _c(0xFF8338EC)];
        for (var i = 0; i < cols.length; i++) {
          c.drawArc(Rect.fromCircle(center: Offset(s * 0.5, s * 1.05), radius: s * (0.62 - i * 0.04)), math.pi, math.pi, false, _line(cols[i].withValues(alpha: 0.5), s * 0.04)..strokeCap = StrokeCap.butt);
        }
      }
    case 'pride':
      final cols = [
        [_c(0xFFE40303), _c(0xFFFF8C00), _c(0xFFFFED00), _c(0xFF008026), _c(0xFF004DFF), _c(0xFF750787)],
        [_c(0xFF5BCEFA), _c(0xFFF5A9B8), _c(0xFFFFFFFF), _c(0xFFF5A9B8), _c(0xFF5BCEFA)],
        [_c(0xFFD60270), _c(0xFF9B4F96), _c(0xFF0038A8)],
        [_c(0xFFFF218C), _c(0xFFFFD800), _c(0xFF21B1FF)],
        [_c(0xFFFCF434), _c(0xFFFFFFFF), _c(0xFF9C59D1), _c(0xFF2C2C2C)],
      ][k];
      if (k == 0) {
        for (var i = 0; i < 18; i++) {
          final a0 = i * 2 * math.pi / 18;
          c.drawPath(
            Path()
              ..moveTo(s / 2, s / 2)
              ..lineTo(s / 2 + math.cos(a0) * s, s / 2 + math.sin(a0) * s)
              ..lineTo(s / 2 + math.cos(a0 + math.pi / 9) * s, s / 2 + math.sin(a0 + math.pi / 9) * s)
              ..close(),
            _fill(cols[i % cols.length]),
          );
        }
      } else {
        for (var i = 0; i < cols.length; i++) {
          c.drawRect(Rect.fromLTWH(0, s * i / cols.length, s, s / cols.length + 1), _fill(cols[i]));
        }
      }
      c.drawCircle(Offset(s / 2, s * 0.55), s * 0.36, _glow(const Color(0x66FFFFFF), s * 0.08));
    case 'koinobori':
      final skies = [
        [_c(0xFF7EC8F0), _c(0xFFE8F6FF)],
        [_c(0xFFFFD6A5), _c(0xFFBDE0FE)],
        [_c(0xFF5FA8D3), _c(0xFFCAF0F8)],
        [_c(0xFFB5EAD7), _c(0xFFE2F0CB)],
        [_c(0xFFFFC8DD), _c(0xFFBDE0FE)],
      ][k];
      _sky(c, s, skies);
      _cloud(c, Offset(s * 0.25, s * 0.22), s * 0.24, const Color(0xEEFFFFFF));
      _cloud(c, Offset(s * 0.8, s * 0.12), s * 0.18, const Color(0xDDFFFFFF));
      c.drawLine(Offset(s * 0.2, s), Offset(s * 0.2, s * 0.2), _line(_c(0xFF8C5A2B), s * 0.012));
      final cols = [(_c(0xFF1F4E9A), _c(0xFFFFFFFF)), (_c(0xFFE63946), _c(0xFFFFFFFF)), (_c(0xFFFF9F1C), _c(0xFF1F4E9A))];
      for (var i = 0; i < 3; i++) {
        _carp(c, Offset(s * 0.21, s * (0.24 + i * 0.07)), s * (0.2 - i * 0.03), cols[i].$1, cols[i].$2);
      }
      _hills(c, s, 0.9, _c(0xFF7CC36B), seed: seed);
    case 'earth':
      final skies = [
        [_c(0xFF0A1A3A), _c(0xFF14385C)],
        [_c(0xFFBDE0FE), _c(0xFFC1F0D0)],
        [_c(0xFF0E3B2C), _c(0xFF2E7D32)],
        [_c(0xFF14062E), _c(0xFF0B3A5C)],
        [_c(0xFFE8F6E8), _c(0xFF8FD18A)],
      ][k];
      _sky(c, s, skies);
      if (k == 0 || k == 3) _stars(c, s, 30, _c(0xFFFFFFFF), seed, maxY: 1);
      // A planet Earth rising behind.
      final o = Offset(s * 0.5, s * 1.18);
      c.drawCircle(o, s * 0.62, _glow(_c(0xFF7EC8F0).withValues(alpha: 0.5), s * 0.05));
      c.drawCircle(o, s * 0.58, _fill(_c(0xFF1F6FB2)));
      c.save();
      c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: s * 0.58)));
      for (var i = 0; i < 5; i++) {
        c.drawOval(Rect.fromCenter(center: o + Offset((_rnd(seed, i) - 0.5) * s, -s * (0.35 + _rnd(seed, i + 3) * 0.2)), width: s * 0.22, height: s * 0.1), _fill(_c(0xFF3E9B4E)));
      }
      c.restore();
      for (var i = 0; i < 8; i++) {
        c.drawPath(_leafPath(Offset(_rnd(seed, i + 20) * s, _rnd(seed, i + 30) * s * 0.6), s * 0.025, _rnd(seed, i) * 6), _fill(_c(0xFF6BBF6A).withValues(alpha: 0.7)));
      }
    case 'blossom':
      final skies = [
        [_c(0xFFFFE3EE), _c(0xFFFFC2D9)],
        [_c(0xFFBDE0FE), _c(0xFFFFE3EE)],
        [_c(0xFF2A1B3D), _c(0xFF6E3A6E)],
        [_c(0xFFFFF4E0), _c(0xFFF7B7CE)],
        [_c(0xFFE0E7FF), _c(0xFFFDE2F3)],
      ][k];
      _sky(c, s, skies);
      if (k == 2) _moon(c, Offset(s * 0.75, s * 0.2), s * 0.09, _c(0xFFFFF4E0), skies.first);
      final branch = Path()
        ..moveTo(-s * 0.02, s * 0.2)
        ..quadraticBezierTo(s * 0.22, s * 0.18, s * 0.38, s * 0.3)
        ..moveTo(s * 0.16, s * 0.2)
        ..quadraticBezierTo(s * 0.24, s * 0.1, s * 0.36, s * 0.12)
        ..moveTo(s * 1.02, s * 0.62)
        ..quadraticBezierTo(s * 0.86, s * 0.58, s * 0.76, s * 0.66);
      c.drawPath(branch, _line(_c(0xFF4A2A2A), s * 0.016));
      for (var i = 0; i < 16; i++) {
        final t = _rnd(seed, i);
        final o = i < 11
            ? Offset(s * (0.08 + t * 0.3), s * (0.17 + _rnd(seed, i + 5) * 0.12))
            : Offset(s * (0.76 + t * 0.24), s * (0.56 + _rnd(seed, i + 5) * 0.1));
        _flower(c, o, s * (0.02 + _rnd(seed, i + 3) * 0.012), _c(0xFFFFB7CE), _c(0xFFD6336C));
      }
      for (var i = 0; i < 16; i++) {
        c.drawOval(Rect.fromCenter(center: Offset(_rnd(seed, i + 40) * s, _rnd(seed, i + 50) * s), width: s * 0.016, height: s * 0.01), _fill(_c(0xFFFFB7CE).withValues(alpha: 0.8)));
      }
    case 'beach':
      final skies = [
        [_c(0xFF7EC8F0), _c(0xFFFFE0B2)],
        [_c(0xFFFF7E5F), _c(0xFFFEB47B)],
        [_c(0xFF2A1B5E), _c(0xFFFF6F91)],
        [_c(0xFF5FC8E8), _c(0xFFE8F6FF)],
        [_c(0xFFFFB627), _c(0xFFFF5E8A)],
      ][k];
      _sky(c, s, skies);
      final sunO = Offset(s * 0.5, s * 0.66);
      c.drawCircle(sunO, s * 0.3, _glow(_c(0xFFFFE066).withValues(alpha: 0.55), s * 0.06));
      c.drawCircle(sunO, s * 0.18, _fill(_c(0xFFFFD34D)));
      _wave(c, s, 0.7, 0.012, _c(0xFF0B6E99));
      _wave(c, s, 0.78, 0.014, _c(0xFF1FA2C8), phase: 1);
      c.drawRect(Rect.fromLTWH(0, s * 0.88, s, s * 0.12), _fill(_c(0xFFF4D9A8)));
      // Palm leaves at the corners.
      for (final (o, a) in [(Offset(0, s * 0.05), 0.7), (Offset(s, s * 0.08), 2.4)]) {
        for (var i = 0; i < 5; i++) {
          c.drawPath(_leafPath(o + Offset(math.cos(a + i * 0.35 - 0.7) * s * 0.12, math.sin(a + i * 0.35 - 0.7) * s * 0.12), s * 0.1, a + i * 0.35 - 0.7 + math.pi / 2), _fill(_c(0xFF2E8B57)));
        }
      }
    case 'snowpeaks':
      final skies = [
        [_c(0xFFA9D6F5), _c(0xFFE8F6FF)],
        [_c(0xFF0B1A3A), _c(0xFF3A5A9A)],
        [_c(0xFFE0E7FF), _c(0xFFB9D3F7)],
        [_c(0xFF14283A), _c(0xFF6E8CA8)],
        [_c(0xFFFFD6E0), _c(0xFFBDE0FE)],
      ][k];
      _sky(c, s, skies);
      if (k == 1 || k == 3) _stars(c, s, 26, _c(0xFFFFFFFF), seed, maxY: 0.4);
      if (k == 1) {
        // A ribbon of aurora.
        c.drawPath(
          Path()
            ..moveTo(0, s * 0.3)
            ..quadraticBezierTo(s * 0.4, s * 0.08, s, s * 0.26),
          _glow(_c(0xFF3DFFB2).withValues(alpha: 0.55), s * 0.03)
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.06,
        );
      }
      _mountains(c, s, 0.78, k == 1 ? _c(0xFF2A3A5E) : _c(0xFF7F9CC0), _c(0xFFF4FAFF), seed);
      _hills(c, s, 0.86, _c(0xFFF4FAFF), seed: seed + 1, amp: 0.03);
      for (var i = 0; i < 18; i++) {
        final o = Offset(_rnd(seed, i) * s, _rnd(seed, i + 9) * s * 0.8);
        final r = s * (0.008 + _rnd(seed, i + 3) * 0.01);
        for (var a = 0; a < 3; a++) {
          final ang = a * math.pi / 3;
          c.drawLine(o + Offset(math.cos(ang), math.sin(ang)) * r, o - Offset(math.cos(ang), math.sin(ang)) * r, _line(const Color(0xDDFFFFFF), s * 0.003));
        }
      }
    case 'rain':
      final skies = [
        [_c(0xFF3F5E78), _c(0xFF1F3347)],
        [_c(0xFF5A6E7F), _c(0xFF9FB3C8)],
        [_c(0xFF1F2E3A), _c(0xFF3F6E8C)],
        [_c(0xFF2E4A3A), _c(0xFF6E9A7A)],
        [_c(0xFF4A3F6E), _c(0xFF8C9AC8)],
      ][k];
      _sky(c, s, skies);
      _cloud(c, Offset(s * 0.25, s * 0.14), s * 0.36, const Color(0xAADCE6F0));
      _cloud(c, Offset(s * 0.75, s * 0.1), s * 0.3, const Color(0x99DCE6F0));
      _rain(c, s, 60, const Color(0x88DCEBFF), seed);
      for (var i = 0; i < 3; i++) {
        c.drawOval(Rect.fromCenter(center: Offset(s * (0.2 + i * 0.3), s * 0.92), width: s * (0.16 - i * 0.02), height: s * 0.03), _line(const Color(0x88DCEBFF), s * 0.004));
      }
      if (k == 3) {
        for (var i = 0; i < 6; i++) {
          c.drawPath(_leafPath(Offset(_rnd(seed, i) * s, s * (0.86 + _rnd(seed, i + 3) * 0.1)), s * 0.04, _rnd(seed, i) * 3), _fill(_c(0xFF3E7B48)));
        }
      }
    default:
      _sky(c, s, [_c(0xFF3B2A6E), _c(0xFF120B26)]);
  }
}

void _streamersScene(Canvas c, double s, List<Color> cols) {
  for (var i = 0; i < cols.length; i++) {
    final y = s * (0.1 + i * 0.08);
    final p = Path()..moveTo(0, y);
    p.cubicTo(s * 0.3, y + s * 0.12, s * 0.6, y - s * 0.1, s, y + s * 0.06);
    c.drawPath(p, _line(cols[i], s * 0.012));
  }
}

// ── Trims ──────────────────────────────────────────────────────────────

/// Decorations drawn behind the Prism.
void paintTrimsBehind(Canvas c, PrismGeo g, List<String> trims, ui.Image? logo, int seed) {
  for (final t in trims) {
    switch (t) {
      case 'refraction':
        _refraction(c, g, g.s);
      case 'ring':
        _ringAround(c, g, _c(0xFFF2C57C));
      case 'orbit':
        _orbitMoons(c, g, [_c(0xFFFFD6F5), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFF7CFFCB)]);
      case 'companions':
        _companions(c, g, logo, [_c(0xFFFFC2D9), _c(0xFFB9F2E8), _c(0xFFFFE9A8), _c(0xFFD0C2FF)]);
      case 'mirrors':
        _mirrors(c, g, logo, _c(0xFFE0D8FF));
      case 'threads':
        _threads(c, g, [_c(0xFFFF8FB1), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFF7CFFCB)], seed);
      case 'beam':
        _beam(c, g, _c(0xFFFFF1C1));
      case 'kaleido':
        _kaleido(c, g, [_c(0xFFFF8FB1), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF)]);
      case 'bridge':
        _bridge(c, g, _c(0xFFFFE9C2));
      case 'sun':
        _sunBehind(c, g, _c(0xFFFFC94D));
      case 'moon':
        _moonBehind(c, g, _c(0xFFF4F1DE), _c(0xFF141B3A));
      case 'arch':
        _archBehind(c, g, _c(0xFFE8C55A));
      case 'fan':
        _fanBehind(c, g, _c(0xFFD4AF37));
      case 'spider':
        final o = _lerp(g.apex, g.right, 0.55) + Offset(g.u * 14, g.u * 2);
        _scaled(c, o, 1.6, () => _spider(c, g, _c(0xFF120818)));
      case 'kite':
        _kite(c, g, _c(0xFFE63946), _c(0xFFFFD34D));
      case 'umbrella':
        _scaled(c, g.apex, 1.25, () => _umbrella(c, g, _c(0xFFFFB627)));
      case 'umbrellaBlue':
        _scaled(c, g.apex, 1.25, () => _umbrella(c, g, _c(0xFF3A86FF)));
      case 'birds':
        _birds(c, g, const Color(0xCC1A1030), seed);
      case 'birdsLight':
        _birds(c, g, const Color(0xDDFFFFFF), seed);
      case 'bubbles':
        _bubbles(c, g, [_c(0xFFFFE3EE), _c(0xFFE0F4FF), _c(0xFFFFF4D6)]);
      case 'constellation':
        _constellationAround(c, g, _c(0xFFFFFFFF));
      case 'nested':
        break;
    }
  }
}

/// Decorations drawn on top of the Prism.
void paintTrimsFront(Canvas c, PrismGeo g, List<String> trims, ui.Image? logo, int seed) {
  for (final t in trims) {
    switch (t) {
      case 'lights':
        _stringLights(c, g, [_c(0xFFFF4D4D), _c(0xFFFFD34D), _c(0xFF4DE38A), _c(0xFF4DB8FF)]);
      case 'lightsWarm':
        _stringLights(c, g, [_c(0xFFFFE9A8), _c(0xFFFFC94D)], base: false);
      case 'snowcap':
        _snowCap(c, g);
      case 'icicles':
        _icicles(c, g);
      case 'star':
        _scaled(c, g.apex, 1.35, () => _topStar(c, g, _c(0xFFFFD34D)));
      case 'starSilver':
        _scaled(c, g.apex, 1.35, () => _topStar(c, g, _c(0xFFE8F1FF)));
      case 'baubles':
        _baubles(c, g, [_c(0xFFD7263D), _c(0xFFE8C55A), _c(0xFF1B8A5A), _c(0xFF3A6EC8)]);
      case 'gift':
        _giftRibbon(c, g, _c(0xFFD7263D));
      case 'giftGold':
        _giftRibbon(c, g, _c(0xFFE8C55A));
      case 'garland':
        _garland(c, g, _c(0xFF1B6B3A), [_c(0xFFD7263D), _c(0xFFE8C55A)]);
      case 'witchHat':
        _scaled(c, g.apex, 1.45, () => _witchHat(c, g, _c(0xFF1A0E2A), _c(0xFFFF8A1F)));
      case 'drips':
        _drips(c, g, _c(0xFF7CFF4D));
      case 'dripsPurple':
        _drips(c, g, _c(0xFFB04BFF));
      case 'cobweb':
        _cobweb(c, g);
      case 'pumpkin':
        _pumpkinGlow(c, g);
      case 'leaves':
        _leavesOnBase(c, g, [_c(0xFFD7263D), _c(0xFFF26B38), _c(0xFFFFB627), _c(0xFF8C3B1E)]);
      case 'leavesGreen':
        _leavesOnBase(c, g, [_c(0xFF4E8B48), _c(0xFF7CC36B), _c(0xFF2E6B3E)], maple: false);
      case 'scarf':
        _scarf(c, g, _c(0xFFB5532A), _c(0xFFFFE0B2));
      case 'scarfBlue':
        _scarf(c, g, _c(0xFF3A6EC8), _c(0xFFFFFFFF));
      case 'partyHat':
        _scaled(c, g.apex, 1.35, () => _partyHat(c, g, _c(0xFF5B2A86), _c(0xFFFFD34D)));
      case 'partyHatPink':
        _scaled(c, g.apex, 1.35, () => _partyHat(c, g, _c(0xFFFF5E8A), _c(0xFFFFFFFF)));
      case 'confetti':
        _confettiOn(c, g, [_c(0xFFFFD34D), _c(0xFFFF5E8A), _c(0xFF5CE1E6), _c(0xFFB37BFF)], seed);
      case 'streamers':
        _streamers(c, g, [_c(0xFFFFD34D), _c(0xFFFF5E8A), _c(0xFF5CE1E6)]);
      case 'goldEdges':
        _goldTrim(c, g, _c(0xFFE8C55A), tassel: false);
      case 'heart':
        _scaled(c, g.apex, 1.35, () => _heartTop(c, g, _c(0xFFE8355E)));
      case 'heartGold':
        _scaled(c, g.apex, 1.35, () => _heartTop(c, g, _c(0xFFE8C55A)));
      case 'hearts':
        _heartsAround(c, g, [_c(0xFFFF6F9B), _c(0xFFFFFFFF), _c(0xFFD7263D)], seed);
      case 'bow':
        _scaled(c, g.apex, 1.4, () => _bow(c, g.apex, g.u * 8, _c(0xFFE8355E)));
      case 'bunny':
        _scaled(c, g.apex, 1.15, () => _bunnyEars(c, g, _c(0xFFFFFFFF), _c(0xFFFFB7CE)));
      case 'flowers':
        _flowerCrown(c, g, [_c(0xFFFF8FB1), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFFFFFFFF)], _c(0xFFFFC300));
      case 'flowerCrown':
        _flowerCrown(c, g, [_c(0xFFFF8FB1), _c(0xFFFFE16B), _c(0xFFB39DFF)], _c(0xFFFFC300), base: false);
      case 'eggStripes':
        _eggStripes(c, g, [_c(0xFFFF8FB1), _c(0xFF7CC36B), _c(0xFFB39DFF), _c(0xFFFFC300)]);
      case 'tassel':
        _goldTrim(c, g, _c(0xFFE8C55A));
      case 'lantern':
        _lantern(c, _lerp(g.front, g.right, 0.6), g.u * 7, _c(0xFFE0241E), _c(0xFFE8C55A), string: g.u * 3);
        _lantern(c, _lerp(g.left, g.front, 0.35), g.u * 5.5, _c(0xFFE0241E), _c(0xFFE8C55A), string: g.u * 6);
      case 'flame':
        _scaled(c, g.apex, 1.3, () => _topFlame(c, g, _c(0xFFFFB627)));
      case 'flameBlue':
        _scaled(c, g.apex, 1.3, () => _topFlame(c, g, _c(0xFF9AD0FF)));
      case 'marigolds':
        _marigolds(c, g);
      case 'marigoldCrown':
        _marigolds(c, g, top: true);
      case 'splash':
        _paintSplash(c, g, [_c(0xFFFF3D7F), _c(0xFFFFC300), _c(0xFF1FB5FF), _c(0xFF7CDB3A), _c(0xFFB04BFF)], seed);
      case 'crescent':
        _scaled(c, g.apex, 1.25, () => _crescentTop(c, g, _c(0xFFE8C55A), _c(0xFF0F3D3A)));
      case 'mooncakes':
        final u = g.u;
        _mooncake(c, g.left + Offset(-u * 2, u * 5), u * 6);
        _mooncake(c, g.right + Offset(u * 3, u * 6), u * 5.5);
        _mooncake(c, g.front + Offset(u * 13, u * 3), u * 4.5);
      case 'saekdong':
        // Rainbow sleeve stripes wrapped around the Prism's middle.
        const t0 = 0.5, step = 0.035;
        for (var i = 0; i < _saekdong.length; i++) {
          final a = t0 + i * step, b = a + step;
          for (final (p, q) in [(g.left, g.front), (g.front, g.right)]) {
            final band = Path()
              ..moveTo(_lerp(g.apex, p, a).dx, _lerp(g.apex, p, a).dy)
              ..lineTo(_lerp(g.apex, q, a).dx, _lerp(g.apex, q, a).dy)
              ..lineTo(_lerp(g.apex, q, b).dx, _lerp(g.apex, q, b).dy)
              ..lineTo(_lerp(g.apex, p, b).dx, _lerp(g.apex, p, b).dy)
              ..close();
            c.drawPath(band, _fill(p == g.left ? _mix(_saekdong[i], const Color(0xFF000000), 0.18) : _saekdong[i]));
          }
        }
      case 'pouch':
        // Bokjumeoni, a lucky silk pouch, hanging from the right edge.
        final u = g.u;
        final top = _lerp(g.front, g.right, 0.5);
        c.drawLine(top, top + Offset(0, u * 4), _line(const Color(0xFFE8C55A), u * 0.8));
        final o = top + Offset(0, u * 10);
        c.save();
        c.translate(top.dx, top.dy);
        c.scale(1.5);
        c.translate(-top.dx, -top.dy);
        final bag = Path()
          ..moveTo(o.dx - u * 3, o.dy - u * 5)
          ..quadraticBezierTo(o.dx - u * 8, o.dy + u * 4, o.dx, o.dy + u * 5)
          ..quadraticBezierTo(o.dx + u * 8, o.dy + u * 4, o.dx + u * 3, o.dy - u * 5)
          ..close();
        c.drawPath(bag, _fill(const Color(0xFFE63946)));
        c.drawRect(Rect.fromCenter(center: o - Offset(0, u * 4.5), width: u * 7, height: u * 1.6), _fill(const Color(0xFF3A7BD5)));
        c.drawCircle(o + Offset(0, u * 0.5), u * 1.8, _fill(const Color(0xFFFFD34D)));
        c.drawPath(bag, _line(const Color(0xFFE8C55A), u * 0.5));
        c.restore();
      case 'flock':
        final u = g.u;
        _sheep(c, g.left + Offset(-u * 1, u * 6), u * 6, const Color(0xFFFFF8EC), const Color(0xFF2A2020), left: true);
        _sheep(c, g.right + Offset(u * 2, u * 7), u * 5.5, const Color(0xFFFFF8EC), const Color(0xFF2A2020));
        _sheep(c, g.front + Offset(u * 12, u * 4), u * 4.5, const Color(0xFFF2E8D8), const Color(0xFF2A2020));
      case 'fanous':
        _fanous(c, g, _c(0xFFE8C55A), _c(0xFFFFB627));
      case 'starPattern':
        _starPattern(c, g, _c(0xFFE8C55A));
      case 'menorah':
        _menorahGlow(c, g, _c(0xFFFFB627));
      case 'kinara':
        _kinaraCandles(c, g);
      case 'woven':
        _wovenBand(c, g, [_c(0xFFC8102E), _c(0xFFFFC300), _c(0xFF0B8A3E)]);
      case 'papel':
        _papelOn(c, g, [_c(0xFFFF5E8A), _c(0xFFFFC300), _c(0xFF3AA6FF), _c(0xFF7CDB3A)]);
      case 'skull':
        _sugarSkull(c, g);
      case 'beads':
        _beads(c, g, [_c(0xFFB04BFF), _c(0xFF2EC45A), _c(0xFFFFD34D)]);
      case 'mask':
        _mask(c, g, _c(0xFF5B2A86), _c(0xFF2EC45A));
      case 'maskGold':
        _mask(c, g, _c(0xFFE8B04A), _c(0xFFFF5E8A));
      case 'clovers':
        _clovers(c, g, _c(0xFF7CFF8A));
      case 'coins':
        _coins(c, g);
      case 'topHat':
        _scaled(c, g.apex, 1.4, () => _topHat(c, g, _c(0xFF0E6B3A), _c(0xFFE8C55A)));
      case 'rainbowEdges':
        _rainbowEdges(c, g);
      case 'vines':
        _vines(c, g, _c(0xFF4E9B4E));
      case 'blossoms':
        _blossomsOn(c, g, _c(0xFFFFB7CE), seed);
      case 'sunglasses':
        _sunglassesSun(c, g);
      case 'lei':
        _lei(c, g);
      case 'shells':
        _shells(c, g);
      case 'drops':
        _dropsOn(c, g, seed);
      case 'waterline':
        _waterline(c, g, _c(0xFF5FC8E8));
      case 'crystals':
        _crystals(c, g, _c(0xFF9AE6FF));
      case 'mushrooms':
        _mushroomsAtBase(c, g, _c(0xFFD7263D));
      case 'notes':
        _notes(c, g, _c(0xFFF1C453));
      case 'bolt':
        _bolt(c, g, _c(0xFFB6FF3B));
      case 'sketch':
        _sketchLines(c, g, _c(0xFF4A4A4A));
      case 'pixels':
        _pixelSparks(c, g, _c(0xFFFF4F79));
      case 'candy':
        _candyStripes(c, g, _c(0xFFFF4F9A));
      case 'clouds':
        _cloudsAtBase(c, g, const Color(0xF2FFFFFF));
      case 'ringFront':
        _ringAround(c, g, _c(0xFFF2C57C), front: true);
      case 'orbitFront':
        _orbitMoons(c, g, [_c(0xFFFFD6F5), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFF7CFFCB)], front: true);
      case 'doorway':
        _doorway(c, g, _c(0xFFFFE9A8));
      case 'patchwork':
        _patchwork(c, g, [_c(0xFFFF8FB1), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF), _c(0xFF7CFFCB)]);
      case 'halo':
        _halo(c, g, _c(0xFFFFE9A8));
      case 'anchor':
        _scaled(c, g.front, 1.2, () => _anchor(c, g, _c(0xFFE8F1FF)));
      case 'keys':
        _scaled(c, _lerp(g.left, g.right, 0.5), 1.6, () => _keys(c, g, [_c(0xFFFFD34D), _c(0xFFFF8FB1), _c(0xFF9AE6FF)]));
      case 'nested':
        _nested(c, g, logo, [_c(0xFFFFC2D9), _c(0xFFB9F2E8)]);
      case 'dayNight':
        _splitDayNight(c, g);
      case 'fog':
        _fog(c, g, const Color(0xFFF0EAFF));
      case 'tapestry':
        _tapestry(c, g, [_c(0xFFFF8FB1), _c(0xFF9AE6FF), _c(0xFFFFE16B), _c(0xFFB39DFF)]);
      case 'pages':
        _pages(c, g, _c(0xFFFFF8E8), _c(0xFF4A3A6E));
      case 'garden':
        _garden(c, g, [_c(0xFFFF8FB1), _c(0xFFB39DFF), _c(0xFFFFFFFF), _c(0xFF9AE6FF)]);
      case 'lightBands':
        _patchesOfLight(c, g, [_c(0xFFFF8FB1), _c(0xFFFFE16B), _c(0xFF7CFFCB), _c(0xFF9AE6FF), _c(0xFFB39DFF)]);
    }
  }
}

/// Every trim id (for tests and the catalogue).
const iconTrims = {
  'refraction', 'ring', 'orbit', 'companions', 'mirrors', 'threads', 'beam', 'kaleido', 'bridge', 'sun', 'moon',
  'arch', 'fan', 'spider', 'kite', 'umbrella', 'umbrellaBlue', 'birds', 'birdsLight', 'bubbles', 'constellation',
  'lights', 'lightsWarm', 'snowcap', 'icicles', 'star', 'starSilver', 'baubles', 'gift', 'giftGold', 'garland',
  'witchHat', 'drips', 'dripsPurple', 'cobweb', 'pumpkin', 'leaves', 'leavesGreen', 'scarf', 'scarfBlue', 'partyHat',
  'partyHatPink', 'confetti', 'streamers', 'goldEdges', 'heart', 'heartGold', 'hearts', 'bow', 'bunny', 'flowers',
  'flowerCrown', 'eggStripes', 'tassel', 'lantern', 'flame', 'flameBlue', 'marigolds', 'marigoldCrown', 'splash',
  'crescent', 'fanous', 'starPattern', 'menorah', 'kinara', 'woven', 'papel', 'skull', 'beads', 'mask', 'maskGold',
  'clovers', 'coins', 'topHat', 'rainbowEdges', 'vines', 'blossoms', 'sunglasses', 'lei', 'shells', 'drops',
  'waterline', 'crystals', 'mushrooms', 'notes', 'bolt', 'sketch', 'pixels', 'candy', 'clouds', 'ringFront',
  'orbitFront', 'doorway', 'patchwork', 'halo', 'anchor', 'keys', 'nested', 'dayNight', 'fog', 'tapestry', 'pages',
  'garden', 'lightBands', 'flock', 'mooncakes', 'saekdong', 'pouch', 'flagBeam',
};

/// Every themed scene id.
const iconScenes = {
  'christmas', 'halloween', 'harvest', 'fireworks', 'hearts', 'meadow', 'lanterns', 'diyas', 'powder', 'crescent',
  'candles', 'kinara', 'muertos', 'carnival', 'clover', 'pride', 'koinobori', 'earth', 'blossom', 'beach',
  'snowpeaks', 'rain', 'eidfitr', 'eidadha', 'midautumn', 'seollal',
};

/// Rotation about a point, for small shapes.
abstract final class Matrix4Lite {
  static Float64List rotate(double a, Offset o) {
    final cs = math.cos(a), sn = math.sin(a);
    return Float64List.fromList([
      cs, sn, 0, 0, //
      -sn, cs, 0, 0, //
      0, 0, 1, 0, //
      o.dx, o.dy, 0, 1,
    ]);
  }
}

// ── Pride flags ────────────────────────────────────────────────────────

/// One flag: horizontal stripes (top to bottom, with optional relative
/// [weights]) plus an optional [overlay] drawn on top.
class PrideFlag {
  const PrideFlag(this.id, this.en, this.es, this.stripes, {this.weights, this.overlay, this.plural = false});
  final String id;
  final String en;
  final String es;
  final List<int> stripes;
  final List<double>? weights;

  /// 'progress', 'intersexProgress', 'intersexRing', 'triangle:<argb>',
  /// 'disability', 'infinity', 'infinityGold' or null.
  final String? overlay;

  /// A plurality / system flag.
  final bool plural;

  List<Color> get colors => [for (final c in stripes) Color(c)];
}

const _rainbow6 = [0xFFE40303, 0xFFFF8C00, 0xFFFFED00, 0xFF008026, 0xFF24408E, 0xFF732982];

/// Every flag Prism can draw.
const prideFlags = [
  PrideFlag('rainbow', 'Rainbow', 'Arcoíris', _rainbow6),
  PrideFlag('progress', 'Progress Pride', 'Orgullo Progreso', _rainbow6, overlay: 'progress'),
  PrideFlag('intersexProgress', 'Intersex-Inclusive Progress', 'Progreso inclusivo intersex', _rainbow6, overlay: 'intersexProgress'),
  PrideFlag('philly', 'Philadelphia Pride', 'Orgullo de Filadelfia', [0xFF000000, 0xFF784F17, ..._rainbow6]),
  PrideFlag('trans', 'Transgender', 'Transgénero', [0xFF5BCEFA, 0xFFF5A9B8, 0xFFFFFFFF, 0xFFF5A9B8, 0xFF5BCEFA]),
  PrideFlag('lesbian', 'Lesbian', 'Lésbica', [0xFFD52D00, 0xFFFF9A56, 0xFFFFFFFF, 0xFFD362A4, 0xFFA30262]),
  PrideFlag('gay', 'Gay Men', 'Hombres gay', [0xFF078D70, 0xFF26CEAA, 0xFF98E8C1, 0xFFFFFFFF, 0xFF7BADE2, 0xFF5049CC, 0xFF3D1A78]),
  PrideFlag('bisexual', 'Bisexual', 'Bisexual', [0xFFD60270, 0xFF9B4F96, 0xFF0038A8], weights: [2, 1, 2]),
  PrideFlag('pansexual', 'Pansexual', 'Pansexual', [0xFFFF218C, 0xFFFFD800, 0xFF21B1FF]),
  PrideFlag('polysexual', 'Polysexual', 'Polisexual', [0xFFF714BA, 0xFF01D66A, 0xFF1594F6]),
  PrideFlag('omnisexual', 'Omnisexual', 'Omnisexual', [0xFFFE9ACE, 0xFFFF53BF, 0xFF200044, 0xFF6760FE, 0xFF8EA6FF]),
  PrideFlag('asexual', 'Asexual', 'Asexual', [0xFF000000, 0xFFA3A3A3, 0xFFFFFFFF, 0xFF800080]),
  PrideFlag('graysexual', 'Graysexual', 'Grisexual', [0xFF740194, 0xFFAEB1AA, 0xFFFFFFFF, 0xFFAEB1AA, 0xFF740194]),
  PrideFlag('demisexual', 'Demisexual', 'Demisexual', [0xFFFFFFFF, 0xFF6E0070, 0xFFD2D2D2], weights: [4, 1, 4], overlay: 'triangle:0xFF000000'),
  PrideFlag('aromantic', 'Aromantic', 'Arromántico', [0xFF3DA542, 0xFFA7D379, 0xFFFFFFFF, 0xFFA9A9A9, 0xFF000000]),
  PrideFlag('demiromantic', 'Demiromantic', 'Demirromántico', [0xFFFFFFFF, 0xFF3DA542, 0xFFD2D2D2], weights: [4, 1, 4], overlay: 'triangle:0xFF000000'),
  PrideFlag('aroace', 'Aroace', 'Aroace', [0xFFE28C00, 0xFFECCD00, 0xFFFFFFFF, 0xFF62AEDC, 0xFF203856]),
  PrideFlag('abrosexual', 'Abrosexual', 'Abrosexual', [0xFF46D294, 0xFFA3E9CA, 0xFFFFFFFF, 0xFFF78BB3, 0xFFEE1766]),
  PrideFlag('nonbinary', 'Non-binary', 'No binario', [0xFFFCF434, 0xFFFFFFFF, 0xFF9C59D1, 0xFF2C2C2C]),
  PrideFlag('genderqueer', 'Genderqueer', 'Genderqueer', [0xFFB57EDC, 0xFFFFFFFF, 0xFF4A8123]),
  PrideFlag('genderfluid', 'Genderfluid', 'Género fluido', [0xFFFF76A4, 0xFFFFFFFF, 0xFFC011D7, 0xFF000000, 0xFF2F3CBE]),
  PrideFlag('agender', 'Agender', 'Agénero', [0xFF000000, 0xFFBCC4C7, 0xFFFFFFFF, 0xFFB7F684, 0xFFFFFFFF, 0xFFBCC4C7, 0xFF000000]),
  PrideFlag('bigender', 'Bigender', 'Bigénero', [0xFFC479A2, 0xFFEDA5CD, 0xFFD6C7E8, 0xFFFFFFFF, 0xFFD6C7E8, 0xFF9AC7E8, 0xFF6D82D1]),
  PrideFlag('demigirl', 'Demigirl', 'Demichica', [0xFF7F7F7F, 0xFFC4C4C4, 0xFFFFAEC9, 0xFFFFFFFF, 0xFFFFAEC9, 0xFFC4C4C4, 0xFF7F7F7F]),
  PrideFlag('demiboy', 'Demiboy', 'Demichico', [0xFF7F7F7F, 0xFFC4C4C4, 0xFF9AD9EB, 0xFFFFFFFF, 0xFF9AD9EB, 0xFFC4C4C4, 0xFF7F7F7F]),
  PrideFlag('intersex', 'Intersex', 'Intersexual', [0xFFFFD800], overlay: 'intersexRing'),
  PrideFlag('disability', 'Disability Pride', 'Orgullo de discapacidad', [0xFF595959], overlay: 'disability'),
  PrideFlag('neurodiversity', 'Neurodiversity', 'Neurodiversidad', [0xFFF4F1FA], overlay: 'infinity'),
  PrideFlag('autistic', 'Autistic Pride', 'Orgullo autista', [0xFFB9D7F2], overlay: 'infinityGold'),
  // Plurality flags. There is no single official one; these follow the
  // colours of widely shared community designs.
  PrideFlag('pluralPride', 'Plural Pride', 'Orgullo plural', [0xFFB3A9C9, 0xFF4F8FE0, 0xFFF5D547, 0xFF3FB97A, 0xFF7A4FC4], plural: true),
  PrideFlag('pluralSpectrum', 'Plural Spectrum', 'Espectro plural', [0xFF7A4A2A, 0xFFF59AC0, 0xFFF59A3A, 0xFFF5D547, 0xFF8FD3F5, 0xFF3A6FD8, 0xFF7A4FC4], plural: true),
  PrideFlag('systemPride', 'System Pride', 'Orgullo de sistema', [0xFF2E8B57, 0xFF8FD18A, 0xFFF2D04A, 0xFF9A9AA6, 0xFF4A8FE0], plural: true),
  PrideFlag('pluralUnity', 'Plural Unity', 'Unidad plural', [0xFF3E1F6E, 0xFFA48BDB, 0xFF6C6FE0, 0xFF3CC8C0, 0xFFF7EE9A], plural: true),
  PrideFlag('polyplex', 'Polyplex', 'Polyplex', [0xFF3A6FD8, 0xFF8FC8F5, 0xFFC0A8F0, 0xFFF5A3C7], plural: true),
];

PrideFlag? prideFlagById(String id) {
  if (id.startsWith(customFlagPrefix)) return _customFlag(id);
  for (final f in prideFlags) {
    if (f.id == id) return f;
  }
  return null;
}

/// A flag someone made in the Icon Creator. Its colours live in the id
/// itself (`custom:RRGGBB-RRGGBB…`, with an optional `~RRGGBB` triangle),
/// so a design code shared with someone else still carries the flag.
const customFlagPrefix = 'custom:';

/// Most stripes a custom flag can have.
const customFlagMaxStripes = 12;

String customFlagId(List<int> stripes, {int? triangle}) {
  String hex(int c) => (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
  final body = stripes.take(customFlagMaxStripes).map(hex).join('-');
  return '$customFlagPrefix$body${triangle == null ? '' : '~${hex(triangle)}'}';
}

final _customFlags = <String, PrideFlag?>{};

PrideFlag? _customFlag(String id) => _customFlags.putIfAbsent(id, () {
  final raw = id.substring(customFlagPrefix.length);
  final parts = raw.split('~');
  if (parts.length > 2) return null;
  int? color(String h) {
    if (h.length != 6) return null;
    final v = int.tryParse(h, radix: 16);
    return v == null ? null : 0xFF000000 | v;
  }

  final stripes = <int>[];
  for (final h in parts[0].split('-')) {
    final c = color(h);
    if (c == null) return null;
    stripes.add(c);
  }
  if (stripes.isEmpty || stripes.length > customFlagMaxStripes) return null;
  int? triangle;
  if (parts.length == 2) {
    triangle = color(parts[1]);
    if (triangle == null) return null;
  }
  return PrideFlag(
    id,
    'Custom flag',
    'Bandera propia',
    stripes,
    overlay: triangle == null ? null : 'triangle:$triangle',
  );
});

/// The triangle colour of a custom flag, if it has one.
int? customFlagTriangle(PrideFlag f) {
  final o = f.overlay;
  return o != null && o.startsWith('triangle:') ? int.parse(o.substring(9)) : null;
}

/// Draws [f] filling [r].
void paintPrideFlag(Canvas c, Rect r, PrideFlag f) {
  final cols = f.colors;
  final w = f.weights ?? [for (final _ in cols) 1.0];
  final total = w.fold<double>(0, (a, b) => a + b);
  var y = r.top;
  for (var i = 0; i < cols.length; i++) {
    final h = r.height * w[i] / total;
    c.drawRect(Rect.fromLTWH(r.left, y, r.width, h + 0.6), _fill(cols[i]));
    y += h;
  }
  final o = f.overlay;
  if (o == null) return;
  final hgt = r.height;
  Path chevron(double depth, double inset) => Path()
    ..moveTo(r.left, r.top + inset)
    ..lineTo(r.left + depth, r.top + hgt / 2)
    ..lineTo(r.left, r.bottom - inset)
    ..close();
  if (o == 'progress' || o == 'intersexProgress') {
    final step = r.width * 0.07;
    final arrows = [
      const Color(0xFF000000),
      const Color(0xFF784F17),
      const Color(0xFF5BCEFA),
      const Color(0xFFF5A9B8),
      const Color(0xFFFFFFFF),
      if (o == 'intersexProgress') const Color(0xFFFFD800),
    ];
    final n = arrows.length;
    // Nested chevrons pointing right, widest (black) first.
    final slope = hgt * 0.5 * 0.75;
    for (var i = 0; i < n; i++) {
      final tip = r.left + step * (n - i) + r.width * 0.06;
      c.drawPath(
        Path()
          ..moveTo(r.left, r.top)
          ..lineTo(tip - slope, r.top)
          ..lineTo(tip, r.top + hgt / 2)
          ..lineTo(tip - slope, r.bottom)
          ..lineTo(r.left, r.bottom)
          ..close(),
        _fill(arrows[i]),
      );
    }
    if (o == 'intersexProgress') {
      final cc = Offset(r.left + r.width * 0.1, r.top + hgt / 2);
      c.drawCircle(cc, hgt * 0.1, _line(const Color(0xFF7902AA), hgt * 0.035));
    }
  } else if (o == 'intersexRing') {
    c.drawCircle(r.center, hgt * 0.24, _line(const Color(0xFF7902AA), hgt * 0.08));
  } else if (o.startsWith('triangle:')) {
    c.drawPath(chevron(r.width * 0.36, 0), _fill(Color(int.parse(o.substring(9)))));
  } else if (o == 'disability') {
    const bands = [Color(0xFFCF7280), Color(0xFFEEDE77), Color(0xFFE8E8E8), Color(0xFF7BC2E0), Color(0xFF3AAD7D)];
    c.save();
    c.clipRect(r);
    final bw = hgt * 0.11;
    final d = Offset(r.width, r.height);
    final len = d.distance;
    final n = Offset(-d.dy, d.dx) / len;
    for (var i = 0; i < 5; i++) {
      final off = n * ((i - 2) * bw);
      c.drawLine(r.topLeft + off - d * 0.1, r.bottomRight + off + d * 0.1, Paint()
        ..color = bands[i]
        ..strokeWidth = bw * 1.02);
    }
    c.restore();
  } else if (o == 'infinity' || o == 'infinityGold') {
    final cc = r.center;
    final a = r.width * 0.3;
    final p = Path();
    for (var i = 0; i <= 80; i++) {
      final t = i / 80 * 2 * math.pi;
      final den = 1 + math.sin(t) * math.sin(t);
      final pt = cc + Offset(a * math.cos(t) / den, a * math.sin(t) * math.cos(t) / den);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    final paint = _line(const Color(0xFFE8B21F), hgt * 0.1);
    if (o == 'infinity') {
      paint.shader = const SweepGradient(colors: [
        Color(0xFFE40303), Color(0xFFFF8C00), Color(0xFFFFED00), Color(0xFF008026), Color(0xFF24408E), Color(0xFF732982), Color(0xFFE40303),
      ]).createShader(Rect.fromCircle(center: cc, radius: a));
    }
    c.drawPath(p, paint);
  }
}

/// The flag laid over the Prism's faces (the glass stays visible), with
/// the edges redrawn on top.
void paintFlagOnPrism(Canvas c, PrismGeo g, String id) {
  final f = prideFlagById(id);
  if (f == null) return;
  final b = g.outline.getBounds();
  c.save();
  c.clipPath(g.outline);
  c.saveLayer(b, Paint()..color = const Color(0xD9FFFFFF));
  paintPrideFlag(c, Rect.fromLTRB(b.left, b.top + b.height * 0.06, b.right, b.bottom), f);
  // Darken the left face slightly so the Prism still reads as 3D.
  c.drawPath(g.leftFace, _fill(const Color(0x33000000)));
  c.restore();
  // A glassy sheen down the right face.
  c.drawPath(
    g.rightFace,
    Paint()
      ..shader = LinearGradient(
        colors: const [Color(0x55FFFFFF), Color(0x00FFFFFF)],
      ).createShader(b),
  );
  c.restore();
  final edge = _line(const Color(0xEEFFFFFF), g.u * 0.9)..strokeJoin = StrokeJoin.round;
  c.drawPath(g.outline, edge);
  c.drawLine(g.apex, g.front, edge);
}

/// A light beam going into the Prism and leaving as the flag's colours.
void paintFlagBeam(Canvas c, PrismGeo g, String id) {
  final f = prideFlagById(id);
  if (f == null) return;
  final cols = f.colors;
  final s = g.size;
  final from = _lerp(g.apex, g.right, 0.55);
  final spread = 0.42 / cols.length;
  for (var i = 0; i < cols.length; i++) {
    final a = -0.18 + i * spread;
    final end = from + Offset(math.cos(a) * s * 0.42, math.sin(a) * s * 0.42);
    final end2 = from + Offset(math.cos(a + spread) * s * 0.42, math.sin(a + spread) * s * 0.42);
    c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(end.dx, end.dy)
        ..lineTo(end2.dx, end2.dy)
        ..close(),
      _fill(cols[i].withValues(alpha: 0.9)),
    );
  }
  final into = _lerp(g.apex, g.left, 0.5);
  c.drawLine(Offset(s * 0.12, into.dy + s * 0.05), into, _line(const Color(0xF2FFFFFF), s * 0.014));
}

/// Backdrops for flag icons: [v] picks the setting, decorated in the
/// flag's colours. Everything sits inside the launcher's visible circle.
void paintFlagScene(Canvas c, double s, String id, int v, int seed) {
  final f = prideFlagById(id);
  final cols = f?.colors ?? const [Color(0xFFFFFFFF)];
  // Bright accents only (white and black stripes make poor confetti).
  final acc = [
    for (final x in cols)
      if (x.computeLuminance() > 0.08 && x.computeLuminance() < 0.9) x,
  ];
  final pal = acc.isEmpty ? cols : acc;
  final k = v % 5;
  switch (k) {
    case 0:
      // Parade street by day.
      _sky(c, s, [_c(0xFF7EC8F0), _c(0xFFE8F6FF)]);
      _cloud(c, Offset(s * 0.3, s * 0.3), s * 0.16, const Color(0xEEFFFFFF));
      _skyline(c, s, 0.8, _c(0xFF6A7FA8), seed: seed);
      _bunting(c, Offset(s * 0.12, s * 0.2), Offset(s * 0.88, s * 0.2), s * 0.08, cols);
      _confetti(c, s, pal, seed, 22);
    case 1:
      // Fireworks over the city at night.
      _sky(c, s, [_c(0xFF0A0E2A), _c(0xFF2A1A5E)]);
      _stars(c, s, 24, _c(0xFFFFFFFF), seed);
      for (var i = 0; i < 3; i++) {
        _firework(c, Offset(s * (0.26 + i * 0.24), s * (0.24 + (i == 1 ? -0.02 : 0.06))), s * 0.1, pal[i % pal.length], seed + i);
      }
      _skyline(c, s, 0.82, _c(0xFF05050F), seed: seed);
    case 2:
      // Sunrise over hills with little flags planted on them.
      _sky(c, s, [_c(0xFFFFB38A), _c(0xFFFFF0D6)]);
      c.drawCircle(Offset(s * 0.5, s * 0.62), s * 0.3, _glow(const Color(0x66FFFFFF), s * 0.08));
      _hills(c, s, 0.72, _c(0xFF9AD17A), seed: seed);
      _hills(c, s, 0.8, _c(0xFF6FB35A), seed: seed + 2);
      if (f != null) {
        for (final (x, y, w) in [(0.24, 0.66, 0.11), (0.74, 0.68, 0.1)]) {
          c.drawLine(Offset(s * x, s * (y + 0.12)), Offset(s * x, s * y), _line(_c(0xFF6B4A2A), s * 0.008));
          final r = Rect.fromLTWH(s * x, s * y, s * w, s * w * 0.62);
          c.save();
          c.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(s * 0.006)));
          paintPrideFlag(c, r, f);
          c.restore();
        }
      }
    case 3:
      // Pastel sky with floating hearts.
      _sky(c, s, [_mix(pal.first, const Color(0xFFFFFFFF), 0.7), _mix(pal.last, const Color(0xFFFFFFFF), 0.75)]);
      for (var i = 0; i < 9; i++) {
        final o = Offset(s * (0.2 + _rnd(seed, i) * 0.6), s * (0.2 + _rnd(seed, i + 3) * 0.6));
        c.drawPath(_heart(o, s * (0.025 + _rnd(seed, i + 6) * 0.02)), _fill(pal[i % pal.length].withValues(alpha: 0.8)));
      }
      _cloud(c, Offset(s * 0.3, s * 0.8), s * 0.24, const Color(0xCCFFFFFF));
      _cloud(c, Offset(s * 0.74, s * 0.82), s * 0.2, const Color(0xCCFFFFFF));
    default:
      // Night sky with sparkles and a ring of the flag's colours.
      _sky(c, s, [_c(0xFF14062E), _c(0xFF3A1A6E)]);
      _stars(c, s, 30, _c(0xFFFFF1C1), seed);
      final o = Offset(s * 0.5, s * 0.55);
      for (var i = 0; i < cols.length; i++) {
        c.drawArc(Rect.fromCircle(center: o, radius: s * (0.29 - i * 0.012)), math.pi * 1.05, math.pi * 0.9, false, _line(cols[i].withValues(alpha: 0.9), s * 0.012));
      }
      for (var i = 0; i < 4; i++) {
        _sparkle(c, Offset(s * (0.22 + i * 0.19), s * (0.22 + _rnd(seed, i) * 0.1)), s * 0.022, pal[i % pal.length]);
      }
  }
}
