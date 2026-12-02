import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:book_reel/ui/chunky.dart';
import 'package:book_reel/ui/dewey.dart';
import 'package:book_reel/ui/library_icons.dart';
import 'package:book_reel/ui/library_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cloro's foundations (docs/DESIGN_LANGUAGE.md §3–4): the palette, the
/// chunky parts and the drawn icons.
void main() {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  test('every text colour reads at 4.5:1 or more on its page and cards', () {
    for (final pal in [LibraryPalette.light, LibraryPalette.darkPage]) {
      for (final bg in [pal.page, pal.surface]) {
        for (final (name, fg) in [('text', pal.text), ('soft', pal.textSoft), ('success', pal.successText), ('info', pal.infoText), ('error', pal.errorText)]) {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$name on ${pal.dark ? 'dark' : 'light'}');
        }
      }
    }
    for (final fill in [LibraryPalette.coral, LibraryPalette.turquoise, LibraryPalette.turquoiseDeep, LibraryPalette.fern, LibraryPalette.lagoon, LibraryPalette.berry, LibraryPalette.lamp]) {
      expect(contrast(LibraryPalette.onFill(fill), fill), greaterThanOrEqualTo(4.5), reason: 'text on $fill');
      expect(LibraryPalette.lipFor(fill).computeLuminance(), lessThan(fill.computeLuminance()), reason: 'its lip is darker');
    }
  });

  // Inside the app: MaterialApp makes its own MediaQuery from the view.
  Widget app(Widget child, {Brightness brightness = Brightness.light, double textScale = 1}) => MaterialApp(
        theme: ThemeData(brightness: brightness),
        builder: (context, page) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: page!),
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  testWidgets('a chunky button sinks onto its lip while pressed, then acts', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(app(ChunkyButton(label: 'Continue', onPressed: () => taps++)));
    expect(find.text('CONTINUE'), findsOneWidget, reason: 'upper case');
    expect(tester.getSemantics(find.byType(ChunkyButton)), matchesSemantics(label: 'Continue', isButton: true, isEnabled: true, hasEnabledState: true, hasTapAction: true));
    final before = tester.getTopLeft(find.text('CONTINUE'));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(ChunkyButton)));
    await tester.pump(const Duration(milliseconds: 120)); // the press registers
    await tester.pump(const Duration(milliseconds: 120)); // and it sinks
    expect(tester.getTopLeft(find.text('CONTINUE')).dy, closeTo(before.dy + 4, 0.01), reason: 'pressed down by the lip');
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(taps, 1);
    expect(tester.getTopLeft(find.text('CONTINUE')).dy, closeTo(before.dy, 0.01), reason: 'and back up');

    await tester.pumpWidget(app(const ChunkyButton(label: 'Locked', onPressed: null)));
    await tester.tap(find.byType(ChunkyButton));
    expect(tester.getSemantics(find.byType(ChunkyButton)), matchesSemantics(label: 'Locked', isButton: true, hasEnabledState: true));
    handle.dispose();
  });

  testWidgets('the parts fit at twice the text size, on light and dark pages', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    for (final b in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(app(
        brightness: b,
        textScale: 2,
        SingleChildScrollView(
          child: Column(children: [
            ChunkyButton(label: 'Read 1 card', onPressed: () {}),
            const SizedBox(height: 8),
            ChunkyButton(label: 'Not now', kind: ChunkyKind.secondary, compact: true, expand: false, onPressed: () {}),
            const SizedBox(height: 8),
            const Row(children: [
              Expanded(child: StatTile(label: 'Cards', value: '24')),
              SizedBox(width: 8),
              Expanded(child: StatTile(label: 'Focus', value: '96%', colour: LibraryPalette.fern)),
            ]),
            const SizedBox(height: 8),
            const SpeechBubble(text: 'Your 12-day streak needs 6 cards. Tonight.'),
            const SizedBox(height: 8),
            ChunkyCard(onTap: () {}, child: const Text('A card that can be tapped')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChunkyChip(label: 'Daily', selected: false, onTap: () {}),
              ChunkyChip(label: 'Weekly', selected: true, onTap: () {}),
            ]),
            const SizedBox(height: 8),
            CounterPill(leading: const LibraryIcon(LibraryGlyph.ink), value: '340', onTap: () {}),
            const SizedBox(height: 8),
            const ChunkyProgressBar(value: 0.4),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'no overflow on ${b.name}');
    }
  });

  testWidgets('Dewey stands in for the flame: streak, goal and his mood, read aloud as one', (tester) async {
    final handle = tester.ensureSemantics();
    var opened = false;
    await tester.pumpWidget(app(DeweyBadge(mood: DeweyMood.worried, streak: 12, goal: 0.4, onTap: () => opened = true)));
    expect(find.text('12'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r"^12-day streak\. Today's goal: 40%\. Dewey looks worried$")), findsOneWidget);
    await tester.tap(find.byType(DeweyBadge));
    expect(opened, isTrue);
    handle.dispose();
  });

  testWidgets('a progress bar says how far, and a chip whether it is chosen', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(app(const ChunkyProgressBar(value: 0.42, semanticLabel: "Today's goal")));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.byType(ChunkyProgressBar)), matchesSemantics(label: "Today's goal", value: '42%'));
    await tester.pumpWidget(app(ChunkyChip(label: 'Weekly', selected: true, onTap: () {})));
    expect(tester.getSemantics(find.byType(ChunkyChip)), matchesSemantics(label: 'Weekly', isButton: true, isSelected: true, hasSelectedState: true, hasTapAction: true));
    handle.dispose();
  });

  test('every drawn icon paints, from the tab bar to big', () {
    for (final g in LibraryGlyph.values) {
      for (final s in [16.0, 24.0, 48.0, 96.0]) {
        final rec = ui.PictureRecorder();
        LibraryIconPainter(g, fill: LibraryPalette.turquoise, shade: LibraryPalette.turquoiseLip, outline: LibraryPalette.abyss).paint(Canvas(rec), Size.square(s));
        rec.endRecording().dispose();
      }
    }
  });

  test('the display face is Fraunces, soft, at its optical size', () {
    final s = displayStyle(30);
    expect(s.fontFamily, 'Fraunces');
    expect(s.fontVariations, containsAll([const FontVariation('SOFT', 100), const FontVariation('opsz', 30), const FontVariation('wght', 800)]));
  });
}
