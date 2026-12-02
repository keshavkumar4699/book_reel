// Renders Cloro's foundations for review (docs/DESIGN_LANGUAGE.md §3–4):
// the chunky parts, the drawn icons and Dewey, on the light and dark pages.
// Not part of the normal run: it renders only when CLORO_DEWEY names an
// output folder. From app/:
//
//   CLORO_DEWEY=/tmp/dewey flutter test test/marketing/foundations_render_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:book_reel/ui/chunky.dart';
import 'package:book_reel/ui/dewey.dart';
import 'package:book_reel/ui/library_icons.dart';
import 'package:book_reel/ui/library_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _out = Platform.environment['CLORO_DEWEY'];

Widget _gallery(bool dark) {
  return Builder(builder: (context) {
    final pal = LibraryPalette.of(context);
    Widget heading(String s) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 10),
          child: Text(s, style: displayStyle(20, color: pal.text)),
        );
    return Container(
      color: pal.page,
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Text('Dewey’s library', style: displayStyle(30, color: pal.text)),
          const Spacer(),
          const DeweyBadge(mood: DeweyMood.proud, streak: 12, goal: 1, size: 44),
          const SizedBox(width: 10),
          CounterPill(leading: const LibraryIcon(LibraryGlyph.bookmark, size: 22, fill: LibraryPalette.lagoon), value: '2'),
          const SizedBox(width: 8),
          CounterPill(leading: const LibraryIcon(LibraryGlyph.ink, size: 22, fill: LibraryPalette.lagoon), value: '340'),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          const DeweyView(mood: DeweyMood.motivated, size: 150, animate: false),
          const SizedBox(width: 6),
          const Expanded(child: SpeechBubble(text: 'Up. Books won’t read themselves. 6 cards today.')),
        ]),
        heading('Buttons'),
        ChunkyButton(label: 'Continue', onPressed: () {}),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ChunkyButton(label: 'Not now', kind: ChunkyKind.secondary, onPressed: () {})),
          const SizedBox(width: 10),
          Expanded(child: ChunkyButton(label: 'Claim', kind: ChunkyKind.reward, onPressed: () {})),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ChunkyButton(label: 'Delete', kind: ChunkyKind.danger, onPressed: () {})),
          const SizedBox(width: 10),
          const Expanded(child: ChunkyButton(label: 'Locked', onPressed: null)),
        ]),
        heading('Progress'),
        const ChunkyProgressBar(value: 0.35),
        const SizedBox(height: 10),
        const ChunkyProgressBar(value: 0.82),
        heading('Session complete'),
        const Row(children: [
          Expanded(child: StatTile(label: 'Cards', value: '24')),
          SizedBox(width: 10),
          Expanded(child: StatTile(label: 'Minutes', value: '11', colour: LibraryPalette.lagoon)),
          SizedBox(width: 10),
          Expanded(child: StatTile(label: 'Focus', value: '96%', colour: LibraryPalette.fern)),
        ]),
        heading('Streak badges'),
        const Row(children: [
          DeweyBadge(mood: DeweyMood.proud, streak: 7, goal: 1),
          SizedBox(width: 18),
          DeweyBadge(mood: DeweyMood.worried, streak: 12, goal: 0.4),
          SizedBox(width: 18),
          DeweyBadge(mood: DeweyMood.angry, streak: 30, goal: 0.1),
          SizedBox(width: 18),
          DeweyBadge(mood: DeweyMood.heartbroken, streak: 0, goal: 0),
          SizedBox(width: 18),
          DeweyBadge(mood: DeweyMood.sleepy, streak: 101, goal: 1),
        ]),
        heading('Chips and a card'),
        Row(children: [
          ChunkyChip(label: 'Daily', selected: false, onTap: () {}),
          const SizedBox(width: 8),
          ChunkyChip(label: 'Weekly', selected: true, onTap: () {}),
          const SizedBox(width: 8),
          ChunkyChip(label: 'Monthly', selected: false, onTap: () {}),
        ]),
        const SizedBox(height: 12),
        ChunkyCard(
          onTap: () {},
          child: Row(children: [
            const LibraryIcon(LibraryGlyph.assignments, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Read 10 minutes without skimming', style: uiStyle(16, color: pal.text, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                const ChunkyProgressBar(value: 0.6, height: 12),
              ]),
            ),
          ]),
        ),
        heading('Icons'),
        Wrap(spacing: 14, runSpacing: 12, children: [
          for (final g in LibraryGlyph.values) LibraryIcon(g, size: 36),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 12, children: [
          for (final g in LibraryGlyph.values) LibraryIcon(g, size: 36, fill: LibraryPalette.turquoise, outline: pal.text),
        ]),
      ]),
    );
  });
}

void main() {
  testWidgets('foundations gallery', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader('Nunito')..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load();
      await (FontLoader('Fraunces')..addFont(rootBundle.load('assets/fonts/Fraunces.ttf'))).load();
    });
    Directory(_out!).createSync(recursive: true);
    tester.view.physicalSize = const Size(1000, 2800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final dark in [false, true]) {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: Material(
          child: SingleChildScrollView(child: RepaintBoundary(key: key, child: _gallery(dark))),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/foundations_${dark ? 'dark' : 'light'}.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }, skip: _out == null);
}
