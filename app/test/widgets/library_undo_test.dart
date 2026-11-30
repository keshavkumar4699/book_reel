import 'dart:io';

import 'package:book_reel/app.dart';
import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/library/library_screen.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../silent_music.dart';

/// The Library's book menu: a removed book comes back with Undo (its files
/// go only once the toast has); "Start from the beginning" starts at the
/// book's own text, with the way back to where you were.
void main() {
  final dirs = <Directory>[];
  setUp(quietReader);
  tearDownAll(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final d in dirs) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  Future<void> settle(WidgetTester tester) =>
      tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));

  testWidgets('remove with Undo; start from the beginning, and back', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('library_undo');
    dirs.add(dir);
    late ProviderContainer c;
    late JsonStore store;
    late String id;
    await tester.runAsync(() async {
      store = await JsonStore.open(dir);
      c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(
          onboardingDone: true, goalSetupDone: true, gestureTutorialSeen: true, animatedBackground: false, cardLength: CardLength.standard));
      id = (await c.read(libraryProvider.notifier).ensureStarterBook())!.id;
      c.read(libraryProvider.notifier).updatePosition(id, sid: 'c5.b3.s0', progress: 0.42);
    });
    addTearDown(c.dispose);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    final router = c.read(routerProvider);
    router.go('/library');
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp.router(theme: buildAppTheme(Kit.appLight), routerConfig: router)));
    await settle(tester);
    expect(find.byType(LibraryScreen), findsOneWidget);
    final content = File(store.blobPath('$id.content.json'));

    Future<void> menu(String action) async {
      await tester.tap(find.bySemanticsLabel(RegExp('^More for Alice')));
      await settle(tester);
      await tester.tap(find.text(action));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Gone at once (no dialog), back with Undo.
    await menu('Remove from library');
    expect(c.read(libraryProvider), isEmpty);
    expect(find.text('Remove book?'), findsNothing);
    expect(find.textContaining('removed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(c.read(libraryProvider).single.positionSid, 'c5.b3.s0');
    expect(content.existsSync(), isTrue);

    // From the beginning: its own text, past the title page, with the way back.
    await menu('Start from the beginning');
    String where() => router.routerDelegate.currentConfiguration.uri.toString();
    expect(where(), contains('sid=start'));
    expect(find.text('From the beginning'), findsOneWidget);
    await tester.tap(find.text('Back to where you were'));
    await tester.pump();
    expect(where(), contains('sid=c5.b3.s0'));
    // (The reader keeps a spinner going while the book opens: frames, not settling.)
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    // Removed and left: its files go once the toast has.
    router.go('/library');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await menu('Remove from library');
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    for (var i = 0; i < 20 && content.existsSync(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    expect(content.existsSync(), isFalse);
    expect(c.read(libraryProvider), isEmpty);
    // The empty Library offers the free classic again, and it comes.
    expect(find.text('Add a free classic'), findsOneWidget);
  });
}
