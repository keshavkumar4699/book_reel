// Renders Cloro's app icon, splash logo, notification icon and in-app logo
// from Dewey's painter, straight into the Android resources and assets.
// Not part of the normal run: it writes only when CLORO_ICONS=1. From app/:
//
//   CLORO_ICONS=1 flutter test test/marketing/icon_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:book_reel/ui/dewey/dewey_painter.dart';
import 'package:book_reel/ui/dewey/dewey_pose.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

final _on = Platform.environment['CLORO_ICONS'] == '1';

const _res = 'android/app/src/main/res';

/// Android's densities, as multiples of a dp.
const _densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

/// Deep sea behind his face, and a turquoise glow.
const _sea = Color(0xFF12333B);
const _glow = Color(0xFF7FE6E1);

Future<void> _png(String path, int side, void Function(Canvas c, double s) draw, {int? height}) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec), side.toDouble());
  final image = await rec.endRecording().toImage(side, height ?? side);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// A soft glow behind his head.
void _lampGlow(Canvas c, double s, {double radius = 0.44}) {
  final centre = Offset(s / 2, s * 0.47);
  c.drawCircle(
    centre,
    s * radius,
    Paint()
      ..shader = ui.Gradient.radial(centre, s * radius, [_glow.withValues(alpha: 0.95), _glow.withValues(alpha: 0.35), _glow.withValues(alpha: 0)], [0, 0.6, 1]),
  );
}

/// His icon face: eyes open, friendly.
const _iconPose = DeweyPose(eyeOpen: 1, eyeSmile: 0.3, browLift: 0.55, tuft: 0.2);

/// Dewey's face, [box] of the side wide, centred a little low.
void _mark(Canvas c, double s, double box, {bool onDark = false}) {
  c.save();
  c.translate(s * (1 - box) / 2, s * (1 - box) / 2 + s * 0.015);
  DeweyPainter(_iconPose, mark: true, onDark: onDark).paint(c, Size.square(s * box));
  c.restore();
}

void _glyph(Canvas c, double s, double box, {bool detail = true}) {
  c.save();
  c.translate(s * (1 - box) / 2, s * (1 - box) / 2);
  DeweyGlyphPainter(detail: detail).paint(c, Size.square(s * box));
  c.restore();
}

void main() {
  testWidgets('app icon, splash, notification icon and logo', (tester) async {
    await tester.runAsync(() async {
      for (final MapEntry(key: name, value: d) in _densities.entries) {
        // Adaptive icon (108 dp; the launcher shows the middle 72 or less).
        await _png('$_res/mipmap-$name/ic_launcher_foreground.png', (108 * d).round(), (c, s) {
          _lampGlow(c, s, radius: 0.34);
          _mark(c, s, 0.5, onDark: true);
        });
        await _png('$_res/mipmap-$name/ic_launcher_monochrome.png', (108 * d).round(), (c, s) => _glyph(c, s, 0.5));
        // Before Android 8: a rounded square of deep sea.
        await _png('$_res/mipmap-$name/ic_launcher.png', (48 * d).round(), (c, s) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.04, s * 0.04, s * 0.92, s * 0.92), Radius.circular(s * 0.22)), Paint()..color = _sea);
          _lampGlow(c, s, radius: 0.4);
          _mark(c, s, 0.68, onDark: true);
        });
        // Splash before Android 12 (on mist or deep sea).
        await _png('$_res/drawable-$name/splash_logo.png', (112 * d).round(), (c, s) => _mark(c, s, 0.9, onDark: true));
        // Notification icon: one colour, with a little room around it.
        await _png('$_res/drawable-$name/ic_stat_dewey.png', (24 * d).round(), (c, s) => _glyph(c, s, 0.92, detail: false));
      }
      await _png('assets/images/logo_512.png', 512, (c, s) => _mark(c, s, 0.94, onDark: true));
      // The one-colour mark on share cards, tinted to the card's ink.
      const glyphHeight = 512 * 75 ~/ 82;
      await _png('assets/images/logo_mark.png', 512, height: glyphHeight, (c, s) => const DeweyGlyphPainter().paint(c, const Size(512, glyphHeight * 1.0)));
    });
  }, skip: !_on);
}
