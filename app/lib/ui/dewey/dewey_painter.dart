import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/rendering.dart' show CustomPainter;

import 'dewey_pose.dart';

/// Dewey, painted (docs/DESIGN_LANGUAGE.md §2): a turquoise librarian owl
/// with a pale face, gold eyes, round brass glasses and a coral scarf.
/// Built from simple shapes, silhouette first, with a soft Ghibli-inspired
/// finish: two-tone cel shading, deep sea-blue outlines heavier on the
/// shadow side, a pale rim light and a faint paper grain.
///
/// The full figure is drawn in a [width] × [height] space; [mark] draws only
/// his face and scarf (the [markRect] part of it), for the app icon, the tab
/// bar, the streak badge and notifications, legible down to 24 px.
class DeweyPainter extends CustomPainter {
  const DeweyPainter(this.pose, {this.mark = false, this.onDark = false, this.glint = 0, this.hop = 0, this.ruffle = 0});

  final DeweyPose pose;
  final bool mark;

  /// On a dark page: a soft edge of light keeps his outline from melting
  /// into the background.
  final bool onDark;

  /// A bright sweep across his lenses: 0..1 as it crosses (0 none).
  final double glint;

  /// A hop off the ground: 0 standing, 1 at the top.
  final double hop;

  /// His feathers shaking out: 0 still, 1 puffed.
  final double ruffle;

  static const width = 100.0, height = 120.0;
  static const aspect = width / height;

  /// The face and scarf, for the [mark].
  static const markRect = Rect.fromLTRB(9, 3, 91, 78);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final region = mark ? markRect : const Rect.fromLTWH(0, 0, width, height);
    final scale = math.min(size.width / region.width, size.height / region.height);
    canvas.save();
    canvas.translate((size.width - region.width * scale) / 2, (size.height - region.height * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-region.left, -region.top);
    _Dewey(canvas, pose, scale: scale, mark: mark, onDark: onDark, glint: glint, hop: hop, ruffle: ruffle).paint();
    canvas.restore();
  }

  @override
  bool shouldRepaint(DeweyPainter old) =>
      old.pose != pose || old.mark != mark || old.onDark != onDark || old.glint != glint || old.hop != hop || old.ruffle != ruffle;
}

class _Dewey {
  _Dewey(this.c, this.p, {required this.scale, required this.mark, required this.onDark, required this.glint, required this.hop, required this.ruffle});

  final Canvas c;
  final DeweyPose p;
  final double scale;
  final bool mark;
  final bool onDark;
  final double glint;
  final double hop;
  final double ruffle;

  // His colours: turquoise feathers, gold eyes and brass glasses, a coral
  // scarf, deep sea-blue lines (docs/DESIGN_LANGUAGE.md §2).
  static const _outline = Color(0xFF163E46);
  static const _plumage = Color(0xFF2CB9BC);
  static const _plumageShade = Color(0xFF1A8E92);
  static const _plumageLight = Color(0xFF74DAD7);
  static const _wing = Color(0xFF1E9FA4);
  static const _wingShade = Color(0xFF13777C);
  static const _belly = Color(0xFFDDF6F2);
  static const _bellyShade = Color(0xFFB8E8E2);
  static const _chevron = Color(0xFF3AA4A8);
  static const _disc = Color(0xFFF6FDFB);
  static const _discShade = Color(0xFFDAF0EC);
  static const _ruff = Color(0xFF86D6D2);
  static const _brow = Color(0xFF10595F);
  static const _irisLight = Color(0xFFFFDE96);
  static const _iris = Color(0xFFF4B740);
  static const _irisShade = Color(0xFFCF8A24);
  static const _pupil = Color(0xFF15262B);
  static const _brass = Color(0xFFD9AE4E);
  static const _brassShade = Color(0xFFA07A2A);
  static const _brassLight = Color(0xFFF5DD98);
  static const _beak = Color(0xFFF7AE45);
  static const _beakShade = Color(0xFFD2862A);
  static const _mouth = Color(0xFF6A2A1F);
  static const _scarf = Color(0xFFF26A4F);
  static const _scarfShade = Color(0xFFC94A33);
  static const _scarfStripe = Color(0xFFFFF3E3);
  static const _feet = Color(0xFFF2A94A);
  static const _feetShade = Color(0xFFCC8429);
  static const _rim = Color(0xFFDDFFFB);
  static const _white = Color(0xFFFFFFFF);
  static const _cap = Color(0xFF34498F);
  static const _capShade = Color(0xFF24346B);
  static const _tear = Color(0xFFDDF2FF);
  static const _tearLine = Color(0xFF3F7BB0);
  static const _flush = Color(0xFFFF7F6E);
  static const _dust = Color(0xFF8FA3A6);

  static const _eyeL = Offset(37.5, 43.5), _eyeR = Offset(62.5, 43.5);
  static const _irisR = 10.2;
  static const _feetAt = Offset(50, 108);

  /// Drawn large enough for the fine details (grain, rim light, feather marks).
  bool get _detailed => scale * (mark ? 82 : 100) >= 88;

  /// Outline width: kept to a hairline at least, however small he's drawn.
  double get _line => math.max(1.2, 0.75 / scale);

  double get _puff => math.max(p.puff, ruffle * 0.7);

  void paint() {
    if (!mark) _groundShadow();
    c.save();
    c.translate(0, -hop * 9);
    final pivot = mark ? const Offset(50, 46) : _feetAt;
    c.translate(pivot.dx, pivot.dy);
    c.rotate(mark ? p.tilt * 0.5 : p.tilt);
    if (!mark) c.scale(1 + (p.squash - 1) * 0.55 + _puff * 0.035, p.squash);
    c.translate(-pivot.dx, -pivot.dy);

    if (mark) {
      c.save();
      c.clipPath(_markClip);
    }
    _cobweb();
    if (onDark) _halo();
    _tufts();
    if (_puff > 0.05) _puffs();
    _body();
    if (!mark) {
      _bellyPatch();
      _footPair();
      _wingAt(left: true, front: false);
      _wingAt(left: false, front: false);
    }
    _scarfBand();
    if (mark) c.restore();
    _faceDisc();
    _eye(_eyeL, left: true);
    _eye(_eyeR, left: false);
    _flushCheeks();
    _beakAndMouth();
    _glasses();
    _brows();
    _tearDrop();
    if (!mark) {
      _scarfTail();
      _book();
      _wingAt(left: true, front: true);
      _wingAt(left: false, front: true);
      _watch();
    }
    _nightcap();
    _dustVeil();
    if (!mark) {
      _steam();
      _leaves();
      _zees();
    }
    _sparkles();
    c.restore();
  }

  // ------------------------------------------------------------- helpers

  Paint _fill(Color colour, [double alpha = 1]) => Paint()
    ..color = alpha >= 1 ? colour : colour.withValues(alpha: colour.a * alpha)
    ..isAntiAlias = true;

  Paint _stroke(Color colour, double width, [double alpha = 1]) => Paint()
    ..color = alpha >= 1 ? colour : colour.withValues(alpha: colour.a * alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  /// A part drawn the house way: a heavier line peeking out on its shadow
  /// side, the base colour, a hard-edged shadow (lower right), a rim of lamp
  /// light (upper left) and a thin outline on top.
  void _part(Path path, Color base, Color shade, {double depth = 3.2, double alpha = 1, bool rim = true, bool outline = true}) {
    if (outline && _detailed) c.drawPath(path.shift(const Offset(0.45, 0.6)), _stroke(_outline, _line * 2.1, alpha));
    c.drawPath(path, _fill(base, alpha));
    final shadow = Path.combine(PathOperation.difference, path, path.shift(Offset(-depth, -depth * 1.05)));
    c.drawPath(shadow, _fill(shade, alpha));
    if (rim && _detailed) {
      final light = Path.combine(PathOperation.difference, path, path.shift(const Offset(0.85, 0.95)));
      c.drawPath(light, _fill(_rim, 0.45 * alpha));
    }
    if (outline) c.drawPath(path, _stroke(_outline, _line, alpha));
  }

  /// Fine grain over [clip], like the paper the books are printed on.
  void _grain(Path clip, Rect area, int seed, {int count = 160}) {
    if (!_detailed) return;
    final r = math.Random(seed);
    final dark = <Offset>[], light = <Offset>[];
    for (var i = 0; i < count; i++) {
      final o = Offset(area.left + r.nextDouble() * area.width, area.top + r.nextDouble() * area.height);
      (i.isEven ? dark : light).add(o);
    }
    c.save();
    c.clipPath(clip);
    c.drawPoints(PointMode.points, dark, _stroke(_outline, 0.55, 0.09));
    c.drawPoints(PointMode.points, light, _stroke(_white, 0.55, 0.08));
    c.restore();
  }

  static Offset _rot(Offset o, double a) => Offset(o.dx * math.cos(a) - o.dy * math.sin(a), o.dx * math.sin(a) + o.dy * math.cos(a));

  // ------------------------------------------------------------- body

  /// Head and body as one shape (owls have no neck to speak of): a wide,
  /// slightly flat-topped head, then a round belly.
  /// The mark ends along the scarf's lower edge.
  static final Path _markClip = Path()
    ..moveTo(-30, -30)
    ..lineTo(130, -30)
    ..lineTo(130, 68.4)
    ..lineTo(87, 68.4)
    ..quadraticBezierTo(50, 77.4, 13, 68.4)
    ..lineTo(-30, 68.4)
    ..close();

  static final Path _silhouette = Path()
    ..moveTo(50, 17)
    ..cubicTo(63, 16.4, 74, 18, 80.5, 22.8)
    ..cubicTo(86, 27.2, 88.6, 35, 88.2, 44)
    ..cubicTo(87.8, 51, 85.4, 56.6, 84.2, 61)
    ..cubicTo(86.8, 67, 90.2, 76, 89.8, 86)
    ..cubicTo(89.3, 97, 82.2, 105.6, 71, 107.6)
    ..cubicTo(64, 108.7, 36, 108.7, 29, 107.6)
    ..cubicTo(17.8, 105.6, 10.7, 97, 10.2, 86)
    ..cubicTo(9.8, 76, 13.2, 67, 15.8, 61)
    ..cubicTo(14.6, 56.6, 12.2, 51, 11.8, 44)
    ..cubicTo(11.4, 35, 14, 27.2, 19.5, 22.8)
    ..cubicTo(26, 18, 37, 16.4, 50, 17)
    ..close();

  /// A soft edge of light round him, for dark pages.
  void _halo() {
    c.drawPath(_silhouette, _stroke(_rim, _line * 2.6, 0.38));
  }

  void _groundShadow() {
    final w = 58 * (1 - hop * 0.35);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 111.2), width: w, height: 6.4), _fill(const Color(0xFF12333B), 0.14 * (1 - hop * 0.5)));
  }

  /// Puffed-up feathers: little points all round his outline.
  void _puffs() {
    final metric = _silhouette.computeMetrics().first;
    final spikes = Path();
    const n = 34;
    for (var i = 0; i < n; i++) {
      final at = metric.length * (i + 0.5) / n;
      final t = metric.getTangentForOffset(at);
      if (t == null) continue;
      if (t.position.dy > 104) continue; // not under his feet
      final dir = t.vector;
      final normal = Offset(dir.dy, -dir.dx);
      final base = t.position;
      final tip = base + normal * (2.7 * _puff) + dir * 0.6;
      spikes
        ..moveTo((base - dir * 2.3).dx, (base - dir * 2.3).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((base + dir * 2.3).dx, (base + dir * 2.3).dy)
        ..close();
    }
    c.drawPath(spikes, _fill(_plumageShade));
    c.drawPath(spikes, _stroke(_outline, _line * 0.9));
  }

  void _body() {
    _part(_silhouette, _plumage, _plumageShade, depth: 4.2);
    _grain(_silhouette, const Rect.fromLTRB(10, 16, 90, 109), 11, count: 240);
    if (_detailed) {
      // A few feather strokes on his crown, between the tufts.
      final crown = _stroke(_plumageShade, 1.05, 0.7);
      for (final (x, y) in [(42.0, 21.8), (50.0, 20.6), (58.0, 21.8)]) {
        c.drawPath(Path()
          ..moveTo(x - 2.2, y)
          ..quadraticBezierTo(x, y + 1.6, x + 2.2, y), crown);
      }
    }
  }

  void _bellyPatch() {
    final patch = Path.combine(PathOperation.intersect, _silhouette, Path()..addOval(Rect.fromCenter(center: const Offset(50, 89), width: 50, height: 40)));
    _part(patch, _belly, _bellyShade, depth: 3, outline: false);
    if (!_detailed) return;
    final v = _stroke(_chevron, 1.05, 0.75);
    const rows = [
      (79.0, [41.0, 50.0, 59.0]),
      (86.0, [36.5, 45.5, 54.5, 63.5]),
      (93.0, [41.0, 50.0, 59.0]),
      (100.0, [45.5, 54.5]),
    ];
    for (final (y, xs) in rows) {
      for (final x in xs) {
        c.drawPath(Path()
          ..moveTo(x - 1.8, y - 1)
          ..lineTo(x, y + 0.7)
          ..lineTo(x + 1.8, y - 1), v);
      }
    }
  }

  void _footPair() {
    for (final x in [39.0, 61.0]) {
      final foot = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 108.4), width: 11.5, height: 6), const Radius.circular(3)));
      _part(foot, _feet, _feetShade, depth: 1.6, rim: false);
      final toe = _stroke(_outline, _line * 0.8, 0.8);
      c.drawLine(Offset(x - 1.9, 106.4), Offset(x - 1.9, 109), toe);
      c.drawLine(Offset(x + 1.9, 106.4), Offset(x + 1.9, 109), toe);
    }
  }

  // ------------------------------------------------------------- tufts

  /// His ear tufts carry most of the feeling: up when keen, flat back when
  /// angry, drooping when sad.
  void _tufts() {
    if (p.prop(DeweyProp.nightcap) > 0.6) return; // under the cap
    for (final left in [true, false]) {
      final pivot = left ? const Offset(24, 23) : const Offset(76, 23);
      final spread = -p.tuft * 0.55 + p.tuftDroop * 1.15;
      final shape = Path()
        ..moveTo(-7.5, 2.6)
        ..quadraticBezierTo(-3, -9.5, 9.5, -15.5)
        ..quadraticBezierTo(8.5, -4, 7.5, 4.5)
        ..close();
      final inner = Path()
        ..moveTo(-1.5, 0.5)
        ..quadraticBezierTo(2.5, -6.5, 7.6, -11)
        ..quadraticBezierTo(5.5, -3.5, 4.5, 2.5)
        ..close();
      c.save();
      c.translate(pivot.dx, pivot.dy);
      if (left) c.scale(-1, 1);
      c.rotate(spread);
      c.scale(1, 1 - p.tuftDroop * 0.18);
      _part(shape, _plumage, _plumageShade, depth: 2.2);
      if (_detailed) c.drawPath(inner, _fill(_plumageLight, 0.75));
      c.restore();
    }
  }

  // ------------------------------------------------------------- scarf

  static double _quad(double a, double b, double c, double t) => (1 - t) * (1 - t) * a + 2 * (1 - t) * t * b + t * t * c;

  static Path _band() => Path()
    ..moveTo(14.6, 59.4)
    ..quadraticBezierTo(50, 66.8, 85.4, 59.4)
    ..lineTo(86.8, 66.8)
    ..quadraticBezierTo(50, 75.8, 13.2, 66.8)
    ..close();

  void _scarfBand() {
    final band = _band();
    _part(band, _scarf, _scarfShade, depth: 2.2);
    if (_detailed) {
      // Knitted ribs, and a cream stripe along it.
      final rib = _stroke(_scarfShade, 0.8, 0.55);
      for (var i = 1; i < 23; i++) {
        final t = i / 23;
        final x = _quad(14.6, 50, 85.4, t);
        final top = _quad(59.4, 66.8, 59.4, t) + 1.1;
        final bottom = _quad(66.8, 75.8, 66.8, t) - 1.1;
        c.drawLine(Offset(x, top), Offset(x + 0.4, bottom), rib);
      }
    }
    final stripe = Path()
      ..moveTo(15, 63.6)
      ..quadraticBezierTo(50, 71.6, 85, 63.6);
    c.drawPath(stripe, _stroke(_scarfStripe, mark ? 2.2 : 1.5, 0.9));
    c.drawPath(band, _stroke(_outline, _line));
  }

  void _scarfTail() {
    final tail = Path()
      ..moveTo(63.6, 69.5)
      ..cubicTo(63, 77, 61, 84, 61.6, 91)
      ..lineTo(71.6, 92)
      ..cubicTo(71, 85, 72.6, 78, 72.4, 70)
      ..close();
    _part(tail, _scarf, _scarfShade, depth: 2);
    final stripe = _stroke(_scarfStripe, 1.4, 0.9);
    c.drawLine(const Offset(62.2, 84.6), const Offset(72.2, 85.6), stripe);
    final fringe = _stroke(_scarfShade, 1.0, 0.9);
    for (var i = 0; i < 5; i++) {
      final x = 62.4 + i * 2.2;
      c.drawLine(Offset(x, 91.6), Offset(x - 0.3, 94.6), fringe);
    }
    // The knot.
    final knot = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(67.6, 70.2), width: 9.4, height: 7.2), const Radius.circular(3.2)));
    _part(knot, _scarf, _scarfShade, depth: 1.6);
  }

  // ------------------------------------------------------------- face

  /// The facial disc: two rounds meeting in a soft point under the beak.
  static final Path _discPath = Path.combine(
    PathOperation.union,
    Path.combine(PathOperation.union, Path()..addOval(Rect.fromCircle(center: _eyeL, radius: 17.2)), Path()..addOval(Rect.fromCircle(center: _eyeR, radius: 17.2))),
    Path()
      ..moveTo(33, 54)
      ..quadraticBezierTo(42, 62.5, 50, 65.6)
      ..quadraticBezierTo(58, 62.5, 67, 54)
      ..close(),
  );

  void _faceDisc() {
    if (_detailed) c.drawPath(_discPath.shift(const Offset(0.4, 0.5)), _stroke(_outline, _line * 2));
    c.drawPath(_discPath, _fill(_disc));
    final shadow = Path.combine(PathOperation.difference, _discPath, _discPath.shift(const Offset(-2.4, -2.6)));
    c.drawPath(shadow, _fill(_discShade));
    // The ruff: a ring of feathers round the disc.
    c.drawPath(_discPath, _stroke(_ruff, mark ? 2.4 : 2.2, 0.9));
    c.drawPath(_discPath, _stroke(_outline, _line));
  }

  void _brows() {
    for (final left in [true, false]) {
      final centre = (left ? const Offset(35.5, 27.2) : const Offset(64.5, 27.2)) - Offset(0, p.browLift * 2.6);
      final angle = (left ? -1 : 1) * p.browTilt * 0.55;
      final half = _rot(const Offset(7.2, 0), angle);
      final inner = left ? centre + half : centre - half;
      final outer = left ? centre - half : centre + half;
      // Thicker at the inner end, like a brush stroke.
      final path = Path()
        ..moveTo(outer.dx, outer.dy)
        ..quadraticBezierTo(centre.dx, centre.dy - 1.4, inner.dx, inner.dy);
      c.drawPath(path, _stroke(_outline, mark ? 5.4 : 4.4));
      c.drawPath(path, _stroke(_brow, mark ? 3.6 : 2.8));
      c.drawCircle(inner, mark ? 2.4 : 1.9, _fill(_brow));
    }
  }

  void _eye(Offset centre, {required bool left}) {
    final open = p.eyeOpen.clamp(0.0, 1.0);
    if (open < 0.07) {
      final w = _irisR * 0.78;
      final happy = p.eyeSmile > 0.5;
      final arc = Path()..moveTo(centre.dx - w, centre.dy + (happy ? 2.6 : 0));
      arc.quadraticBezierTo(centre.dx, centre.dy + (happy ? -7.6 : 4.2), centre.dx + w, centre.dy + (happy ? 2.6 : 0));
      c.drawPath(arc, _stroke(_outline, mark ? 3.2 : 2.4));
      return;
    }
    final ring = Rect.fromCircle(center: centre, radius: _irisR);
    final iris = Path()..addOval(ring);
    c.drawCircle(centre, _irisR + 0.6, _fill(_outline));
    c.drawCircle(
      centre,
      _irisR,
      Paint()
        ..shader = Gradient.radial(centre + const Offset(-2.6, -3), _irisR * 1.25, const [_irisLight, _iris, _irisShade], const [0, 0.55, 1]),
    );
    final pupilAt = centre + Offset(p.look.dx, p.look.dy) * 2.7;
    c.drawCircle(pupilAt, 5.3 * p.pupil, _fill(_pupil));
    c.drawCircle(pupilAt + const Offset(-2.4, -2.6), 1.9, _fill(_white, 0.95));
    if (_detailed) c.drawCircle(pupilAt + const Offset(2.1, 2.2), 0.9, _fill(_white, 0.7));

    c.save();
    c.clipPath(iris);
    // Upper lid, tilted with the brows (angry: inner end down).
    final tilt = (left ? -1 : 1) * p.browTilt * 0.42;
    final lidY = centre.dy - _irisR + (1 - open) * _irisR * 2 * 0.98;
    if (open < 0.995 || p.browTilt.abs() > 0.05) {
      c.save();
      c.translate(centre.dx, lidY);
      c.rotate(-tilt);
      final edge = math.max(0.0, 1 - open) * 0.5;
      final lid = Path()
        ..moveTo(-_irisR * 1.6, -_irisR * 3)
        ..lineTo(_irisR * 1.6, -_irisR * 3)
        ..lineTo(_irisR * 1.6, 0)
        ..quadraticBezierTo(0, 1.6 + edge, -_irisR * 1.6, 0)
        ..close();
      c.drawPath(lid, _fill(_discShade));
      c.drawPath(
          Path()
            ..moveTo(-_irisR * 1.6, 0)
            ..quadraticBezierTo(0, 1.6 + edge, _irisR * 1.6, 0),
          _stroke(_outline, _line * 1.15));
      c.restore();
    }
    // Lower lid, pushed up by a smile.
    if (p.eyeSmile > 0.02) {
      final top = centre.dy + _irisR - p.eyeSmile * _irisR * 0.8;
      final lower = Path()..addOval(Rect.fromCenter(center: Offset(centre.dx, top + _irisR * 1.15), width: _irisR * 3, height: _irisR * 2.3));
      c.drawPath(lower, _fill(_disc));
      c.drawPath(lower, _stroke(_outline, _line));
    }
    c.restore();
    c.drawCircle(centre, _irisR, _stroke(_outline, _line));
  }

  void _flushCheeks() {
    final a = p.prop(DeweyProp.flush);
    if (a <= 0.01) return;
    for (final x in [27.4, 72.6]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 55), width: 9.6, height: 5.2), _fill(_flush, 0.38 * a));
    }
  }

  void _beakAndMouth() {
    final open = p.beakOpen.clamp(0.0, 1.0);
    if (open > 0.04) {
      final mouth = Rect.fromCenter(center: Offset(50, 57.4 + open * 2.2), width: 4.4 + open * 5.2, height: 2.6 + open * 5.4);
      c.drawOval(mouth.inflate(0.6), _fill(_outline));
      c.drawOval(mouth, _fill(_mouth));
      final jaw = Path()
        ..moveTo(46.4, 57.2 + open * 4.4)
        ..quadraticBezierTo(50, 59.4 + open * 5.6, 53.6, 57.2 + open * 4.4)
        ..quadraticBezierTo(51.6, 62.4 + open * 5.4, 50, 63 + open * 5.4)
        ..quadraticBezierTo(48.4, 62.4 + open * 5.4, 46.4, 57.2 + open * 4.4)
        ..close();
      _part(jaw, _beakShade, _beakShade, depth: 0.8, rim: false);
    }
    final beak = Path()
      ..moveTo(45.4, 49.2)
      ..quadraticBezierTo(50, 47.4, 54.6, 49.2)
      ..quadraticBezierTo(53.6, 55.6, 50, 58.6)
      ..quadraticBezierTo(46.4, 55.6, 45.4, 49.2)
      ..close();
    _part(beak, _beak, _beakShade, depth: 1.8);
  }

  void _glasses() {
    final dy = p.glassesDrop * 8.6;
    final l = _eyeL + Offset(0, dy), r = _eyeR + Offset(0, dy);
    const rimR = 12.6;
    // Arms, back to his ears.
    final arm = _stroke(_brassShade, _line * 1.3);
    c.drawLine(l + const Offset(-rimR + 0.4, -2.2), const Offset(14.2, 38), arm);
    c.drawLine(r + const Offset(rimR - 0.4, -2.2), const Offset(85.8, 38), arm);
    final fog = p.prop(DeweyProp.fog);
    for (final centre in [l, r]) {
      final lens = Rect.fromCircle(center: centre, radius: rimR);
      c.drawOval(lens, _fill(_white, 0.12 + 0.5 * fog));
      if (_detailed || mark) {
        // A soft glare across the top left.
        c.drawArc(lens.deflate(2.6), math.pi * 1.08, math.pi * 0.3, false, _stroke(_white, 1.2, 0.55));
      }
      if (glint > 0 && glint < 1) {
        c.save();
        c.clipPath(Path()..addOval(lens));
        final x = centre.dx - rimR * 1.4 + glint * rimR * 2.8;
        c.drawLine(Offset(x - 5, centre.dy + rimR), Offset(x + 5, centre.dy - rimR), _stroke(_white, 3.4, 0.7 * math.sin(glint * math.pi)));
        c.restore();
      }
      c.drawCircle(centre, rimR, _stroke(_outline, _line + 2.3));
      c.drawCircle(centre, rimR, _stroke(_brass, 2.1));
      c.drawArc(lens, math.pi * 1.05, math.pi * 0.45, false, _stroke(_brassLight, 0.75, 0.9));
    }
    // The bridge over his beak.
    final bridge = Path()
      ..moveTo(l.dx + rimR - 1.6, l.dy - 4.2)
      ..quadraticBezierTo(50, l.dy - 7.4, r.dx - rimR + 1.6, r.dy - 4.2);
    c.drawPath(bridge, _stroke(_outline, _line + 2.1));
    c.drawPath(bridge, _stroke(_brass, 1.8));
    final glintProp = p.prop(DeweyProp.glint);
    if (glintProp > 0.01) _star(l + const Offset(8.6, -9), 4.6 * glintProp, _white, glintProp);
  }

  void _tearDrop() {
    final a = p.prop(DeweyProp.tear);
    if (a <= 0.01) return;
    final top = _eyeR + Offset(5.6, _irisR + 1.4 + p.glassesDrop * 3);
    final drop = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(top.dx + 4.6, top.dy + 6.8, top.dx, top.dy + 9.8)
      ..quadraticBezierTo(top.dx - 4.6, top.dy + 6.8, top.dx, top.dy)
      ..close();
    c.drawLine(top + const Offset(-1.2, -4.6), top, _stroke(_tear, 1.6, 0.8 * a));
    c.drawPath(drop, _fill(_tear, a));
    c.drawPath(drop, _stroke(_tearLine, _line, a));
    c.drawCircle(top + const Offset(-1.2, 6), 1.1, _fill(_white, a));
  }

  // ------------------------------------------------------------- wings

  /// A folded wing hangs down his side; positive angles swing a left wing
  /// out and up, negative ones across his front (mirrored on the right).
  void _wingAt({required bool left, required bool front}) {
    final angle = left ? p.leftWing : p.rightWing;
    final reach = left ? p.leftReach : p.rightReach;
    final crosses = left ? angle < -0.35 : angle > 0.35;
    if (crosses != front) return;
    final pivot = left ? const Offset(19.5, 64.5) : const Offset(80.5, 64.5);
    final shape = Path()
      ..moveTo(0, 0)
      ..cubicTo(-6.8, 4, -9.8, 15, -8.2, 26)
      ..cubicTo(-7.2, 32, -3.6, 37, 0.6, 38.6)
      ..cubicTo(3.6, 33, 6.6, 22, 5.6, 9)
      ..cubicTo(5.1, 4, 3, 0.8, 0, 0)
      ..close();
    c.save();
    c.translate(pivot.dx, pivot.dy);
    c.rotate(angle);
    if (!left) c.scale(-1, 1);
    c.scale(0.9 + 0.1 * reach, reach);
    _part(shape, _wing, _wingShade, depth: 2.6);
    if (_detailed) {
      // Feather ends.
      final f = _stroke(_wingShade, 1.0, 0.85);
      for (final (x, y) in [(-6.2, 21.0), (-4.8, 27.0), (-2.6, 32.4)]) {
        c.drawPath(Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 3.6, y + 1.6, x + 6.2, y - 0.8), f);
      }
    }
    c.restore();
  }

  /// Where a wing's tip is, in his space.
  Offset _wingTip(bool left) {
    final angle = left ? p.leftWing : p.rightWing;
    final pivot = left ? const Offset(19.5, 64.5) : const Offset(80.5, 64.5);
    final reach = left ? p.leftReach : p.rightReach;
    final local = left ? Offset(0.6, 38.6 * reach) : Offset(-0.6, 38.6 * reach);
    return pivot + _rot(local, angle);
  }

  // ------------------------------------------------------------- props

  void _watch() {
    final a = p.prop(DeweyProp.watch);
    if (a <= 0.01) return;
    final at = _wingTip(true) + const Offset(1.5, -1.2);
    // The chain, back to his scarf.
    final chain = Path()
      ..moveTo(at.dx - 2, at.dy - 5.5)
      ..quadraticBezierTo(at.dx - 12, at.dy - 18, 28, 70.5);
    for (final m in chain.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 2.4) {
        final t = m.getTangentForOffset(d);
        if (t != null) c.drawCircle(t.position, 0.75, _fill(_brassShade, a));
      }
    }
    c.drawRect(Rect.fromCenter(center: at + const Offset(0, -7.2), width: 2.6, height: 2.2), _fill(_brassShade, a));
    final body = Path()..addOval(Rect.fromCircle(center: at, radius: 6.4));
    _part(body, _brass, _brassShade, depth: 1.6, alpha: a);
    c.drawCircle(at, 4.7, _fill(_disc, a));
    c.drawCircle(at, 4.7, _stroke(_outline, _line * 0.7, a));
    final hand = _stroke(_outline, 0.9, a);
    c.drawLine(at, at + const Offset(0, -3.6), hand);
    c.drawLine(at, at + const Offset(2.6, 0.8), hand);
  }

  void _book() {
    final a = p.prop(DeweyProp.book);
    if (a <= 0.01) return;
    c.save();
    c.translate(50, 88);
    c.rotate(-0.07);
    final cover = Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-15.5, -11.5, 31, 23), const Radius.circular(1.8)));
    c.drawRect(const Rect.fromLTWH(12.6, -10.4, 3.4, 20.8), _fill(_disc, a));
    _part(cover, _cap, _capShade, depth: 2, alpha: a);
    c.drawRect(const Rect.fromLTWH(-15.5, -11.5, 4, 23), _fill(_capShade, a));
    c.drawRect(const Rect.fromLTWH(-6, -4.5, 16, 3), _fill(_iris, a));
    c.drawRect(const Rect.fromLTWH(-3, 1.5, 10, 1.6), _fill(_iris, 0.8 * a));
    c.restore();
  }

  void _nightcap() {
    final a = p.prop(DeweyProp.nightcap);
    if (a <= 0.01) return;
    final cap = Path()
      ..moveTo(15.5, 30)
      ..cubicTo(18, 12, 44, 4, 66, 9)
      ..cubicTo(80, 12, 92, 22, 96, 38)
      ..cubicTo(90, 32, 84, 28, 84.6, 30)
      ..close();
    _part(cap, _cap, _capShade, depth: 2.6, alpha: a);
    if (_detailed) {
      final stripe = _stroke(_scarfStripe, 1.6, 0.85 * a);
      c.drawPath(Path()
        ..moveTo(36, 9.8)
        ..quadraticBezierTo(46, 18, 44, 27), stripe);
      c.drawPath(Path()
        ..moveTo(62, 8.6)
        ..quadraticBezierTo(68, 17, 66, 26), stripe);
    }
    final brim = Path()
      ..moveTo(14.2, 31.6)
      ..quadraticBezierTo(50, 20.6, 85.8, 31.6)
      ..lineTo(85, 26.6)
      ..quadraticBezierTo(50, 15.6, 15, 26.6)
      ..close();
    _part(brim, _scarfStripe, _discShade, depth: 1.4, alpha: a);
    final pom = Path()..addOval(Rect.fromCircle(center: const Offset(96.4, 40.6), radius: 4.4));
    _part(pom, _scarfStripe, _discShade, depth: 1.6, alpha: a);
  }

  void _cobweb() {
    final a = p.prop(DeweyProp.cobweb);
    if (a <= 0.01 || mark) return;
    final thread = _stroke(_white, 0.6, 0.65 * a);
    const corner = Offset(4, 2);
    final ends = [const Offset(20, 24), const Offset(30, 18), const Offset(12, 34), const Offset(40, 16)];
    for (final e in ends) {
      c.drawLine(corner, e, thread);
    }
    for (final f in [0.35, 0.6, 0.85]) {
      final path = Path();
      for (var i = 0; i < ends.length; i++) {
        final pt = Offset.lerp(corner, ends[i], f)!;
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path, thread);
    }
  }

  void _dustVeil() {
    final a = p.prop(DeweyProp.dust);
    if (a <= 0.01) return;
    var veil = Path.combine(PathOperation.union, _silhouette, _discPath);
    if (mark) veil = Path.combine(PathOperation.intersect, veil, _markClip);
    c.drawPath(veil, _fill(_dust, 0.2 * a));
    if (!_detailed) return;
    final r = math.Random(5);
    final specks = <Offset>[for (var i = 0; i < 46; i++) Offset(16 + r.nextDouble() * 68, 18 + r.nextDouble() * 88)];
    c.save();
    c.clipPath(veil);
    c.drawPoints(PointMode.points, specks, _stroke(const Color(0xFFD5E3E3), 1.1, 0.7 * a));
    c.restore();
  }

  void _steam() {
    final a = p.prop(DeweyProp.steam);
    if (a <= 0.01) return;
    for (final (at, s) in [(const Offset(16, 9), 1.0), (const Offset(84, 9), 1.0), (const Offset(50, 4.5), 0.8)]) {
      final puff = Path()
        ..addOval(Rect.fromCircle(center: at, radius: 3.4 * s))
        ..addOval(Rect.fromCircle(center: at + Offset(-3.6 * s, 1.4 * s), radius: 2.6 * s))
        ..addOval(Rect.fromCircle(center: at + Offset(3.6 * s, 1.2 * s), radius: 2.8 * s));
      final merged = Path.combine(PathOperation.union, puff, Path());
      c.drawPath(merged, _fill(_white, 0.92 * a));
      c.drawPath(merged, _stroke(const Color(0xFFA9C3C4), _line * 0.8, a));
    }
  }

  void _leaves() {
    final a = p.prop(DeweyProp.leaves);
    if (a <= 0.01) return;
    const colours = [_iris, _scarf, _scarfStripe, Color(0xFF2B7D45), Color(0xFF2364A8)];
    const spots = [
      (Offset(7, 30), 0.6), (Offset(93, 24), -0.5), (Offset(12, 62), 1.1), (Offset(90, 60), -1.2),
      (Offset(5, 92), 0.3), (Offset(95, 90), 0.9), (Offset(27, 7), -0.8), (Offset(74, 5), 0.4), (Offset(52, 1), 1.4),
    ];
    for (final (i, (at, turn)) in spots.indexed) {
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(turn);
      final slip = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 5.2, height: 3.2), const Radius.circular(0.8)));
      c.drawPath(slip, _fill(colours[i % colours.length], a));
      c.drawPath(slip, _stroke(_outline, _line * 0.7, a));
      c.restore();
    }
  }

  void _zees() {
    final a = p.prop(DeweyProp.zzz);
    if (a <= 0.01) return;
    final ink = _stroke(onDark ? _rim : _outline, 1.4, 0.75 * a);
    final onLeft = p.prop(DeweyProp.nightcap) > 0.3;
    final spots = onLeft
        ? const [(Offset(6, 30), 6.0), (Offset(1, 19), 4.6), (Offset(-3, 10), 3.6)]
        : const [(Offset(88, 32), 6.0), (Offset(94, 21), 4.6), (Offset(99, 12), 3.6)];
    for (final (at, s) in spots) {
      c.drawPath(Path()
        ..moveTo(at.dx, at.dy)
        ..lineTo(at.dx + s, at.dy)
        ..lineTo(at.dx, at.dy + s)
        ..lineTo(at.dx + s, at.dy + s), ink);
    }
  }

  void _sparkles() {
    final a = p.prop(DeweyProp.sparkles);
    if (a <= 0.01) return;
    final spots = mark
        ? const [(Offset(14, 14), 3.6), (Offset(87, 12), 4.4)]
        : const [(Offset(12, 20), 4.0), (Offset(89, 16), 5.0), (Offset(94, 48), 3.0), (Offset(6, 50), 3.0)];
    for (final (at, s) in spots) {
      _star(at, s * a, const Color(0xFFFFCE73), a);
    }
  }

  void _star(Offset at, double s, Color colour, double alpha) {
    final star = Path()
      ..moveTo(at.dx, at.dy - s)
      ..quadraticBezierTo(at.dx + s * 0.18, at.dy - s * 0.18, at.dx + s, at.dy)
      ..quadraticBezierTo(at.dx + s * 0.18, at.dy + s * 0.18, at.dx, at.dy + s)
      ..quadraticBezierTo(at.dx - s * 0.18, at.dy + s * 0.18, at.dx - s, at.dy)
      ..quadraticBezierTo(at.dx - s * 0.18, at.dy - s * 0.18, at.dx, at.dy - s)
      ..close();
    c.drawPath(star, _fill(colour, alpha));
    c.drawPath(star, _stroke(_outline, _line * 0.6, 0.6 * alpha));
  }
}

/// Dewey's face as a one-colour glyph: his head and tufts in [colour], with
/// his glasses as see-through rings and his pupils punched out. For the
/// notification icon and Android's themed (monochrome) app icon, where only
/// the shape counts.
class DeweyGlyphPainter extends CustomPainter {
  const DeweyGlyphPainter({this.colour = const Color(0xFFFFFFFF), this.detail = true});

  final Color colour;

  /// The facial disc as a line too; leave it out where he's tiny (the
  /// status bar).
  final bool detail;

  static const _rect = DeweyPainter.markRect;

  /// The glyph, in Dewey's own space. With [detail], his facial disc is
  /// drawn as a line too (for larger uses such as the themed app icon).
  static Path glyph({bool detail = true}) {
    final head = Path.combine(PathOperation.intersect, _Dewey._silhouette, _Dewey._markClip);
    var shape = head;
    for (final left in [true, false]) {
      final pivot = left ? const Offset(24, 23) : const Offset(76, 23);
      final tuft = Path()
        ..moveTo(-7.5, 2.6)
        ..quadraticBezierTo(-3, -9.5, 9.5, -15.5)
        ..quadraticBezierTo(8.5, -4, 7.5, 4.5)
        ..close();
      // Tufts angled out, as an owl's are (upright ones read as a cat's ears).
      final m = Matrix4Lite.rotation(0.16, mirror: left, at: pivot);
      shape = Path.combine(PathOperation.union, shape, tuft.transform(m));
    }
    // A thin gap between his head and his scarf.
    final gap = Path()
      ..moveTo(12, 59.2)
      ..quadraticBezierTo(50, 66.8, 88, 59.2)
      ..lineTo(88, 61.4)
      ..quadraticBezierTo(50, 69, 12, 61.4)
      ..close();
    shape = Path.combine(PathOperation.difference, shape, gap);
    if (detail) {
      // The facial disc, as a line.
      final inner = _Dewey._discPath.transform(Matrix4Lite.scaling(0.9, at: const Offset(50, 46)));
      shape = Path.combine(PathOperation.difference, shape, Path.combine(PathOperation.difference, _Dewey._discPath, inner));
    }
    for (final eye in [_Dewey._eyeL, _Dewey._eyeR]) {
      final ring = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: eye, radius: 13.4)),
        Path()..addOval(Rect.fromCircle(center: eye, radius: 10.4)),
      );
      shape = Path.combine(PathOperation.difference, shape, ring);
      shape = Path.combine(PathOperation.difference, shape, Path()..addOval(Rect.fromCircle(center: eye + const Offset(0, 0.4), radius: 4.6)));
    }
    // His beak, punched out.
    final beak = Path()
      ..moveTo(44.6, 50)
      ..quadraticBezierTo(50, 48, 55.4, 50)
      ..quadraticBezierTo(54, 56.6, 50, 60)
      ..quadraticBezierTo(46, 56.6, 44.6, 50)
      ..close();
    return Path.combine(PathOperation.difference, shape, beak);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.width / _rect.width, size.height / _rect.height);
    canvas.save();
    canvas.translate((size.width - _rect.width * scale) / 2, (size.height - _rect.height * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-_rect.left, -_rect.top);
    canvas.drawPath(glyph(detail: detail), Paint()..color = colour);
    canvas.restore();
  }

  @override
  bool shouldRepaint(DeweyGlyphPainter old) => old.colour != colour || old.detail != detail;
}

/// The few 2D transforms the glyph needs, as a [Path.transform] matrix.
abstract final class Matrix4Lite {
  /// A point rotated by [angle], then mirrored left to right if [mirror],
  /// then moved to [at]: what the painter does to a tuft.
  static Float64List rotation(double angle, {bool mirror = false, Offset at = Offset.zero}) {
    final c = math.cos(angle), s = math.sin(angle);
    final sx = mirror ? -1.0 : 1.0;
    // Column major: x' = m0·x + m4·y + m12, y' = m1·x + m5·y + m13.
    final m = Float64List(16);
    m[0] = c * sx;
    m[1] = s;
    m[4] = -s * sx;
    m[5] = c;
    m[10] = 1;
    m[15] = 1;
    m[12] = at.dx;
    m[13] = at.dy;
    return m;
  }

  /// A scaling by [factor] about [at].
  static Float64List scaling(double factor, {Offset at = Offset.zero}) {
    final m = Float64List(16);
    m[0] = factor;
    m[5] = factor;
    m[10] = 1;
    m[15] = 1;
    m[12] = at.dx * (1 - factor);
    m[13] = at.dy * (1 - factor);
    return m;
  }
}
