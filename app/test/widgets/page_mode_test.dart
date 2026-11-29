import 'dart:io';

import 'package:book_reel/app.dart';
import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/reader/page_mode.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reels_finder.dart';
import '../silent_music.dart';

/// Page mode (the long press's "Read the chapter as one page") always has a
/// way back to the reels: the back arrow, and the phone's Back.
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

  Future<ProviderContainer> openReader(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('page_mode');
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
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(theme: buildAppTheme(Kit.appLight), routerConfig: c.read(routerProvider)),
    ));
    for (var i = 0; i < 25 && reelPages.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    await settle(tester);
    await tester.fling(reelPages, const Offset(0, -500), 1500);
    await settle(tester);
    return c;
  }

  Future<void> openPageMode(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Options'));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    await tester.tap(find.text('Page mode'));
    await settle(tester);
    expect(find.byType(PageModeView), findsOneWidget);
  }

  testWidgets('the phone’s Back leaves page mode for the reels', (tester) async {
    await openReader(tester);
    await openPageMode(tester);
    expect(await tester.binding.handlePopRoute(), isTrue, reason: 'handled: not out of the app');
    await settle(tester);
    expect(find.byType(PageModeView), findsNothing);
    expect(reelPages, findsOneWidget, reason: 'back on the reels');
  });

  testWidgets('the back arrow leaves page mode for the reels', (tester) async {
    await openReader(tester);
    await openPageMode(tester);
    await tester.tap(find.bySemanticsLabel('Back to reels'));
    await settle(tester);
    expect(find.byType(PageModeView), findsNothing);
    expect(reelPages, findsOneWidget);
  });
}
