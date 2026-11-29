import 'dart:io';

import 'package:book_reel/app.dart';
import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/journal/journal_screen.dart';
import 'package:book_reel/features/library/library_screen.dart';
import 'package:book_reel/features/notebook/notebook_screen.dart';
import 'package:book_reel/features/profile/profile_screen.dart';
import 'package:book_reel/features/reader/reader_screen.dart';
import 'package:book_reel/features/shell/swipe_tabs.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../silent_music.dart';

/// A sideways swipe moves between the tabs (from the reels too); the dock
/// follows, and a tab picked in the dock goes straight there.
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

  testWidgets('swipe left and right through the tabs; the reels count as the first', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('swipe_tabs');
    dirs.add(dir);
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = ProviderContainer(overrides: [storeProvider.overrideWithValue(await JsonStore.open(dir))]);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(
          onboardingDone: true, goalSetupDone: true, gestureTutorialSeen: true, animatedBackground: false, cardLength: CardLength.standard));
      await c.read(libraryProvider.notifier).ensureStarterBook();
    });
    addTearDown(c.dispose);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    final router = c.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(theme: buildAppTheme(Kit.appLight), routerConfig: router),
    ));
    for (var i = 0; i < 25 && find.byType(PageView).evaluate().length < 2; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    await settle(tester);
    String where() => router.routerDelegate.currentConfiguration.uri.path;
    expect(where(), '/reading');
    final reels = find.byType(ReaderScreen);
    expect(reels, findsOneWidget);

    // From the reels, a swipe left: the Library slides in.
    await tester.fling(reels, const Offset(-250, 0), 1500);
    await settle(tester);
    expect(where(), '/library');
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(ReaderScreen), findsNothing, reason: 'out of sight (kept, with its place)');

    // On through the Notebook to the Journal, then back.
    await tester.fling(find.byType(LibraryScreen), const Offset(-250, 0), 1500);
    await settle(tester);
    expect(find.byType(NotebookScreen), findsOneWidget);
    await tester.fling(find.byType(NotebookScreen), const Offset(-250, 0), 1500);
    await settle(tester);
    expect(where(), '/journal');
    expect(find.byType(JournalScreen), findsOneWidget);
    await tester.fling(find.byType(JournalScreen), const Offset(250, 0), 1500);
    await settle(tester);
    expect(where(), '/notebook');

    // A tab picked in the dock: straight there.
    await tester.tap(find.bySemanticsLabel('Profile tab'));
    await settle(tester);
    expect(where(), '/profile');
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Reading tab'));
    await settle(tester);
    expect(where(), '/reading');
    expect(find.byType(ReaderScreen), findsOneWidget);

    // While a highlight's handles are dragged, the tabs hold still.
    c.read(tabSwipeLockProvider.notifier).set(true);
    await tester.pump();
    await tester.fling(find.byType(ReaderScreen), const Offset(-250, 0), 1500);
    await settle(tester);
    expect(where(), '/reading');
    c.read(tabSwipeLockProvider.notifier).set(false);
  });
}
