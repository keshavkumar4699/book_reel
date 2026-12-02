import 'dart:ui' as ui;

import 'package:book_reel/features/dewey/meet_dewey_screen.dart';
import 'package:book_reel/ui/dewey.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Dewey, Cloro's librarian owl (docs/DESIGN_LANGUAGE.md §2).
void main() {
  /// Paints [painter] at [size] into a picture, as the engine would.
  void paintAt(CustomPainter painter, Size size) {
    final rec = ui.PictureRecorder();
    painter.paint(Canvas(rec), size);
    rec.endRecording().dispose();
  }

  test('every mood paints, full and as his face, from icon size to big', () {
    for (final mood in DeweyMood.values) {
      final pose = DeweyPose.of(mood);
      for (final size in [const Size(24, 24), const Size(48, 48), const Size(160, 192), const Size(400, 480)]) {
        paintAt(DeweyPainter(pose), size);
        paintAt(DeweyPainter(pose, mark: true), size);
        paintAt(DeweyPainter(pose, onDark: true, glint: 0.5, hop: 0.6, ruffle: 0.4), size);
      }
    }
    paintAt(const DeweyGlyphPainter(), const Size(24, 24));
    paintAt(const DeweyGlyphPainter(detail: false), const Size(96, 96));
    expect(DeweyGlyphPainter.glyph().getBounds().isEmpty, isFalse);
  });

  test('moods blend smoothly; props cross-fade; a blink shuts the eyes and talking opens the beak', () {
    final a = DeweyPose.of(DeweyMood.pleased), b = DeweyPose.of(DeweyMood.worried);
    expect(DeweyPose.lerp(a, b, 0), same(a));
    expect(DeweyPose.lerp(a, b, 1), same(b));
    final mid = DeweyPose.lerp(a, b, 0.5);
    expect(mid.browTilt, closeTo((a.browTilt + b.browTilt) / 2, 1e-9));
    expect(mid.prop(DeweyProp.book), closeTo(0.5, 1e-9), reason: 'the book fades in');
    expect(mid.prop(DeweyProp.flush), closeTo(a.prop(DeweyProp.flush) / 2, 1e-9), reason: 'the blush fades out');

    expect(a.blinking(1).eyeOpen, 0);
    expect(a.blinking(0), same(a));
    expect(DeweyPose.of(DeweyMood.proud).blinking(1).eyeOpen, 0, reason: 'shut eyes stay shut');
    expect(a.talking(1).beakOpen, greaterThan(a.beakOpen));
  });

  test('every mood has its own look: no two poses are the same', () {
    final seen = <String>{};
    for (final m in DeweyMood.values) {
      final p = DeweyPose.of(m);
      final key = [p.eyeOpen, p.eyeSmile, p.browTilt, p.tuft, p.tuftDroop, p.beakOpen, p.glassesDrop, p.leftWing, p.rightWing, p.props.keys.join(',')].join('|');
      expect(seen.add(key), isTrue, reason: '${m.name} looks like another mood');
    }
  });

  testWidgets('alive, then still: he blinks and settles; screen readers hear his mood', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: Center(child: DeweyView(mood: DeweyMood.worried, size: 120))));
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'his idle life is playing');
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'and it ends: nothing loops forever');
    expect(find.bySemanticsLabel('Dewey looks worried'), findsOneWidget);

    // A new mood blends in, then settles again.
    await tester.pumpWidget(const MaterialApp(home: Center(child: DeweyView(mood: DeweyMood.proud, size: 120))));
    await tester.pump(const Duration(milliseconds: 150));
    final painter = tester.widget<CustomPaint>(find.descendant(of: find.byType(DeweyView), matching: find.byType(CustomPaint))).painter! as DeweyPainter;
    expect(painter.pose.eyeOpen, inExclusiveRange(DeweyPose.of(DeweyMood.proud).eyeOpen, DeweyPose.of(DeweyMood.worried).eyeOpen));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Dewey looks proud'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('still from the start when the phone asks for reduced motion', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, page) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: page!),
      home: const Center(child: DeweyView(mood: DeweyMood.celebrating, size: 120)),
    ));
    expect(await tester.pumpAndSettle(), 1, reason: 'nothing to play');
    final painter = tester.widget<CustomPaint>(find.descendant(of: find.byType(DeweyView), matching: find.byType(CustomPaint))).painter! as DeweyPainter;
    expect(painter.hop, 0);
    expect(painter.pose.eyeOpen, DeweyPose.of(DeweyMood.celebrating).eyeOpen);
  });

  testWidgets('the logo is his face, read as "Cloro"', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: Center(child: CloroLogo(size: 40))));
    expect(find.byType(DeweyMark), findsOneWidget);
    expect(find.bySemanticsLabel('Cloro'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: Center(child: CloroLogo(size: 40, wordmark: true))));
    expect(find.text('Cloro'), findsOneWidget);
    expect(find.bySemanticsLabel('Dewey looks pleased'), findsNothing, reason: 'the name is read once, from the wordmark');
    handle.dispose();
  });

  testWidgets('Meet Dewey: every mood, his line for each, and a tap on him for the next', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/start', routes: [
      GoRoute(path: '/start', builder: (c, s) => Scaffold(body: TextButton(onPressed: () => c.push('/dewey'), child: const Text('open')))),
      GoRoute(path: '/dewey', builder: (c, s) => const MeetDeweyScreen()),
      GoRoute(path: '/reading', builder: (c, s) => const Text('Reading tab')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Meet Dewey'), findsOneWidget);
    expect(find.text('Up. Books won’t read themselves.'), findsOneWidget);
    for (final m in DeweyMood.values) {
      expect(find.text(deweyMoodName(m)), findsOneWidget, reason: m.name);
    }
    await tester.tap(find.text('Worried'));
    await tester.pumpAndSettle();
    expect(find.text('Your streak is wobbling.'), findsOneWidget);
    expect(tester.widget<DeweyView>(find.byType(DeweyView)).mood, DeweyMood.worried);

    await tester.tap(find.byType(DeweyView));
    await tester.pumpAndSettle();
    expect(tester.widget<DeweyView>(find.byType(DeweyView)).mood, DeweyMood.stern, reason: 'the next mood');

    await tester.tap(find.text('READ WITH DEWEY'));
    await tester.pumpAndSettle();
    expect(find.text('Reading tab'), findsOneWidget);
  });
}
