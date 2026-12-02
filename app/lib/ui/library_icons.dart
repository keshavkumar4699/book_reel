import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'library_palette.dart';

/// Cloro's own icons, drawn in Dewey's style (docs/DESIGN_LANGUAGE.md §3.4):
/// thick rounded outlines, two tones (a fill and its darker lip shade on
/// the shadow side), library things in place of generic symbols.
enum LibraryGlyph {
  /// Home: an arched library door.
  home,

  /// Read: an open book.
  read,

  /// Shelf: three spines on a shelf.
  shelf,

  /// Leagues: a trophy.
  leagues,

  /// Library card: a card with a punched corner.
  card,

  /// Assignments: a letter with a wax seal.
  assignments,

  /// A bookmark (a streak freeze).
  bookmark,

  /// Ink (the currency): a drop.
  ink,

  /// A keepsake box: a small chest with a clasp.
  keepsake,
}

/// One of Cloro's drawn icons. [fill] is its body (by default the page's
/// card colour); its shadow side takes [fill]'s lip shade; [outline] draws
/// the lines (by default the page's text colour).
class LibraryIcon extends StatelessWidget {
  const LibraryIcon(this.glyph, {super.key, this.size = 24, this.fill, this.outline, this.semanticLabel});

  final LibraryGlyph glyph;
  final double size;
  final Color? fill;
  final Color? outline;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final body = fill ?? pal.surface;
    final shade = fill == null ? pal.border : LibraryPalette.lipFor(body);
    final icon = CustomPaint(
      size: Size.square(size),
      painter: LibraryIconPainter(glyph, fill: body, shade: shade, outline: outline ?? pal.text),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: icon);
    return Semantics(label: semanticLabel, image: true, excludeSemantics: true, child: icon);
  }
}

/// Paints a [LibraryGlyph] in a 24-unit square scaled to the canvas.
class LibraryIconPainter extends CustomPainter {
  const LibraryIconPainter(this.glyph, {required this.fill, required this.shade, required this.outline});

  final LibraryGlyph glyph;
  final Color fill;
  final Color shade;
  final Color outline;

  static const _seal = LibraryPalette.scarf;
  static const _gold = LibraryPalette.lamp;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = math.min(size.width, size.height) / 24;
    canvas.save();
    canvas.translate((size.width - 24 * s) / 2, (size.height - 24 * s) / 2);
    canvas.scale(s);
    // Lines stay at least about a device pixel.
    final w = math.max(1.9, 1.1 / s);
    final line = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final thin = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void body(Path p, {Color? colour, Color? lip}) {
      canvas.drawPath(p, Paint()..color = colour ?? fill);
      final shadow = Path.combine(PathOperation.difference, p, p.shift(const Offset(-1.6, -1.7)));
      canvas.drawPath(shadow, Paint()..color = lip ?? shade);
      canvas.drawPath(p, line);
    }

    void stroke(Path p, [Paint? paint]) => canvas.drawPath(p, paint ?? thin);

    switch (glyph) {
      case LibraryGlyph.home:
        final door = Path()
          ..moveTo(5.5, 21)
          ..lineTo(5.5, 10.5)
          ..arcToPoint(const Offset(18.5, 10.5), radius: const Radius.circular(6.5))
          ..lineTo(18.5, 21)
          ..close();
        body(door);
        // A fanlight over the doors, then two doors with handles: a door,
        // not a gravestone.
        stroke(Path()
          ..moveTo(5.8, 11.6)
          ..lineTo(18.2, 11.6));
        stroke(Path()
          ..moveTo(8.2, 11.6)
          ..arcToPoint(const Offset(15.8, 11.6), radius: const Radius.circular(3.8)));
        for (final a in [-0.9, 0.0, 0.9]) {
          stroke(Path()
            ..moveTo(12, 11.6)
            ..lineTo(12 + 3.2 * math.sin(a), 11.6 - 3.2 * math.cos(a)));
        }
        stroke(Path()
          ..moveTo(12, 11.6)
          ..lineTo(12, 21));
        canvas.drawCircle(const Offset(10.4, 16.4), 0.85, Paint()..color = outline);
        canvas.drawCircle(const Offset(13.6, 16.4), 0.85, Paint()..color = outline);
        stroke(Path()
          ..moveTo(3.4, 21.2)
          ..lineTo(20.6, 21.2), line);
      case LibraryGlyph.read:
        final left = Path()
          ..moveTo(12, 7.6)
          ..cubicTo(9.5, 5.9, 6, 5.6, 3, 6.4)
          ..lineTo(3, 18.6)
          ..cubicTo(6, 17.8, 9.5, 18.2, 12, 19.8)
          ..close();
        final right = Path()
          ..moveTo(12, 7.6)
          ..cubicTo(14.5, 5.9, 18, 5.6, 21, 6.4)
          ..lineTo(21, 18.6)
          ..cubicTo(18, 17.8, 14.5, 18.2, 12, 19.8)
          ..close();
        body(left);
        body(right);
        for (final y in [9.8, 12.8]) {
          stroke(Path()
            ..moveTo(5.4, y)
            ..lineTo(9.6, y + 0.7));
          stroke(Path()
            ..moveTo(18.6, y)
            ..lineTo(14.4, y + 0.7));
        }
      case LibraryGlyph.shelf:
        body(Path()..addRRect(RRect.fromLTRBR(4, 8, 8.4, 20.2, const Radius.circular(1.2))));
        body(Path()..addRRect(RRect.fromLTRBR(9.4, 4.8, 14, 20.2, const Radius.circular(1.2))), colour: _gold, lip: LibraryPalette.lampLip);
        final lean = Path()..addRRect(RRect.fromLTRBR(0, 0, 4.4, 13.4, const Radius.circular(1.2)));
        canvas.save();
        canvas.translate(15.6, 20.2);
        canvas.rotate(0.22);
        canvas.translate(0, -13.4);
        body(lean);
        stroke(Path()
          ..moveTo(0.8, 3.4)
          ..lineTo(3.6, 3.4));
        canvas.restore();
        stroke(Path()
          ..moveTo(4.8, 11.4)
          ..lineTo(7.6, 11.4));
        stroke(Path()
          ..moveTo(10.2, 8.4)
          ..lineTo(13.2, 8.4));
        stroke(Path()
          ..moveTo(2.6, 21)
          ..lineTo(21.4, 21), line);
      case LibraryGlyph.leagues:
        stroke(Path()
          ..moveTo(7.2, 6.4)
          ..cubicTo(3.6, 6.4, 3.6, 11.4, 8, 11.6));
        stroke(Path()
          ..moveTo(16.8, 6.4)
          ..cubicTo(20.4, 6.4, 20.4, 11.4, 16, 11.6));
        final cup = Path()
          ..moveTo(7, 4.4)
          ..lineTo(17, 4.4)
          ..lineTo(17, 8)
          ..cubicTo(17, 12.2, 14.8, 14.6, 12, 14.6)
          ..cubicTo(9.2, 14.6, 7, 12.2, 7, 8)
          ..close();
        body(cup);
        body(Path()..addRect(const Rect.fromLTRB(10.8, 14.4, 13.2, 18.2)));
        body(Path()..addRRect(RRect.fromLTRBR(7.4, 18, 16.6, 21, const Radius.circular(1.1))));
        _star(canvas, const Offset(12, 8.8), 2.4, _gold, outline, w * 0.55);
      case LibraryGlyph.card:
        final card = Path.combine(
          PathOperation.difference,
          Path()..addRRect(RRect.fromLTRBR(3, 6, 21, 19, const Radius.circular(2.2))),
          Path()..addOval(Rect.fromCircle(center: const Offset(17.6, 9.4), radius: 1.3)),
        );
        body(card);
        canvas.drawCircle(const Offset(17.6, 9.4), 1.3, thin);
        stroke(Path()
          ..moveTo(5.6, 10.4)
          ..lineTo(13.4, 10.4), line);
        stroke(Path()
          ..moveTo(5.6, 13.6)
          ..lineTo(15.6, 13.6));
        stroke(Path()
          ..moveTo(5.6, 16.4)
          ..lineTo(11.8, 16.4));
      case LibraryGlyph.assignments:
        body(Path()..addRRect(RRect.fromLTRBR(3, 6, 21, 18.6, const Radius.circular(1.6))));
        stroke(Path()
          ..moveTo(3.6, 6.8)
          ..lineTo(12, 13.2)
          ..lineTo(20.4, 6.8));
        final seal = Path()..addOval(Rect.fromCircle(center: const Offset(12, 14.3), radius: 3));
        body(seal, colour: _seal, lip: LibraryPalette.scarfLip);
      case LibraryGlyph.bookmark:
        final ribbon = Path()
          ..moveTo(7, 3.4)
          ..lineTo(17, 3.4)
          ..lineTo(17, 21)
          ..lineTo(12, 17)
          ..lineTo(7, 21)
          ..close();
        body(ribbon);
        stroke(Path()
          ..moveTo(9.2, 6.6)
          ..lineTo(14.8, 6.6));
      case LibraryGlyph.ink:
        final drop = Path()
          ..moveTo(12, 3.2)
          ..cubicTo(15.5, 8, 18.6, 11.2, 18.6, 14.6)
          ..cubicTo(18.6, 18.4, 15.6, 21, 12, 21)
          ..cubicTo(8.4, 21, 5.4, 18.4, 5.4, 14.6)
          ..cubicTo(5.4, 11.2, 8.5, 8, 12, 3.2)
          ..close();
        body(drop);
        canvas.drawPath(
            Path()
              ..moveTo(8.4, 14.2)
              ..quadraticBezierTo(8.4, 17.4, 10.8, 18.4),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.7)
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.7
              ..strokeCap = StrokeCap.round);
      case LibraryGlyph.keepsake:
        final lid = Path()
          ..moveTo(4, 11)
          ..lineTo(4, 9)
          ..cubicTo(4, 6, 6.5, 5, 12, 5)
          ..cubicTo(17.5, 5, 20, 6, 20, 9)
          ..lineTo(20, 11)
          ..close();
        body(Path()..addRRect(RRect.fromLTRBR(4, 11, 20, 20.6, const Radius.circular(1.4))));
        body(lid);
        body(Path()..addRRect(RRect.fromLTRBR(10.4, 9.4, 13.6, 14, const Radius.circular(0.9))), colour: _gold, lip: LibraryPalette.lampLip);
    }
    canvas.restore();
  }

  static void _star(Canvas canvas, Offset at, double r, Color colour, Color outline, double width) {
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? r : r * 0.45;
      final p = at + Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = colour);
    canvas.drawPath(star, Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(LibraryIconPainter old) => old.glyph != glyph || old.fill != fill || old.shade != shade || old.outline != outline;
}
