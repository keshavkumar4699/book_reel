// Renders Dewey for review: every mood, full figure and face mark, on the
// light and dark pages, and the mark at icon sizes. Not part of the normal
// run: it renders only when CLORO_DEWEY names an output folder. From app/:
//
//   CLORO_DEWEY=/tmp/dewey flutter test test/marketing/dewey_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:book_reel/ui/dewey/dewey_painter.dart';
import 'package:book_reel/ui/dewey/dewey_pose.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _out = Platform.environment['CLORO_DEWEY'];

const _parchment = Color(0xFFEFF8F7); // mist
const _midnight = Color(0xFF0D2127); // deep sea
const _ink = Color(0xFF12333B); // abyss
const _cream = Color(0xFFE3F6F4); // seafoam

Future<void> _save(String name, int w, int h, void Function(Canvas c) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final image = await rec.endRecording().toImage(w, h);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}

void _label(Canvas c, String text, Offset at, double width, Color colour) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: TextStyle(fontFamily: 'Nunito', fontSize: 22, fontWeight: FontWeight.w800, color: colour)),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout(minWidth: width, maxWidth: width);
  tp.paint(c, at);
}

void main() {
  testWidgets('Dewey, every mood', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader('Nunito')..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load();
      Directory(_out!).createSync(recursive: true);
      const cellW = 300.0, cellH = 400.0, cols = 4;
      final moods = DeweyMood.values;
      final rows = (moods.length / cols).ceil();
      for (final (bg, fg, suffix) in [(_parchment, _ink, 'light'), (_midnight, _cream, 'dark')]) {
        await _save('moods_$suffix', (cellW * cols).toInt(), (cellH * rows).toInt(), (c) {
          c.drawRect(Rect.fromLTWH(0, 0, cellW * cols, cellH * rows), Paint()..color = bg);
          for (final (i, m) in moods.indexed) {
            final x = (i % cols) * cellW, y = (i ~/ cols) * cellH;
            c.save();
            c.translate(x + 20, y + 16);
            DeweyPainter(DeweyPose.of(m), onDark: bg == _midnight).paint(c, const Size(cellW - 40, cellH - 70));
            c.restore();
            _label(c, m.name, Offset(x, y + cellH - 46), cellW, fg);
          }
        });
        await _save('marks_$suffix', (cellW * cols).toInt(), (cellW * rows).toInt(), (c) {
          c.drawRect(Rect.fromLTWH(0, 0, cellW * cols, cellW * rows), Paint()..color = bg);
          for (final (i, m) in moods.indexed) {
            final x = (i % cols) * cellW, y = (i ~/ cols) * cellW;
            c.save();
            c.translate(x + 30, y + 20);
            DeweyPainter(DeweyPose.of(m), mark: true, onDark: bg == _midnight).paint(c, const Size(cellW - 60, cellW - 60));
            c.restore();
          }
        });
      }
      // The mark at the sizes it lives at: tab bar, badge, notification, icon.
      const sizes = [24.0, 32.0, 48.0, 72.0, 96.0, 144.0, 192.0];
      await _save('mark_sizes', 900, 260, (c) {
        c.drawRect(const Rect.fromLTWH(0, 0, 900, 130), Paint()..color = _parchment);
        c.drawRect(const Rect.fromLTWH(0, 130, 900, 130), Paint()..color = _midnight);
        var x = 12.0;
        for (final s in sizes.take(5)) {
          for (final y in [12.0, 142.0]) {
            c.save();
            c.translate(x, y);
            DeweyPainter(DeweyPose.of(DeweyMood.pleased), mark: true).paint(c, Size(s, s));
            c.restore();
          }
          x += s + 24;
        }
        for (final (i, m) in [DeweyMood.proud, DeweyMood.worried, DeweyMood.angry, DeweyMood.heartbroken, DeweyMood.sleepy].indexed) {
          for (final y in [12.0, 142.0]) {
            c.save();
            c.translate(x + i * 40, y);
            DeweyPainter(DeweyPose.of(m), mark: true).paint(c, const Size(32, 32));
            c.restore();
          }
        }
      });
    });
  }, skip: _out == null);
}
