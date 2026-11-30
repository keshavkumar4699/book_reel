import 'dart:io';

import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/onboarding/onboarding_screen.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Break it on purpose #8 (PREMIUM_AUDIT): a fresh install with no network,
/// no books and no server still reaches its first book; and when even that
/// can't be prepared, it says so, with a way on.
void main() {
  late Directory dir;
  late JsonStore store;
  late ProviderContainer c;
  late GoRouter router;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('fresh_install');
    store = await JsonStore.open(dir);
    c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
  });

  tearDown(() {
    c.dispose();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<void> open(WidgetTester tester) async {
    router = GoRouter(initialLocation: '/onboarding', routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/read/:id', builder: (_, s) => Text('Reading ${s.pathParameters['id']}')),
      GoRoute(path: '/library', builder: (_, _) => const Text('The Library')),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(theme: buildAppTheme(Kit.appDark), routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
  }

  String path() => router.routerDelegate.currentConfiguration.uri.path;

  /// Real work (the bundled book read, then parsed off the main thread) until [done].
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
    }
    expect(done(), isTrue, reason: 'still waiting');
  }

  /// The phone won't take the book's files (full, or its storage broken).
  void blockBookFiles() {
    Directory('${dir.path}/books').deleteSync(recursive: true);
    File('${dir.path}/books').writeAsStringSync('in the way');
  }

  void unblockBookFiles() {
    File('${dir.path}/books').deleteSync();
    Directory('${dir.path}/books').createSync();
  }

  testWidgets('no server, no network, no books: onboarding opens the first book', (tester) async {
    expect(c.read(apiProvider).enabled, isFalse, reason: 'no server in this build');
    expect(c.read(libraryProvider), isEmpty);
    await open(tester);
    await tester.tap(find.text('Start reading'));
    await tester.pump();
    expect(find.text('Preparing your first cards…'), findsOneWidget);
    await until(tester, () => path().startsWith('/read/'));
    final book = c.read(libraryProvider).single;
    expect(path(), '/read/${book.id}');
    expect(book.title, contains('Alice'));
    expect(c.read(settingsProvider).onboardingDone, isTrue);
  });

  testWidgets('the first book can’t be prepared: said plainly; Try again works once there’s room', (tester) async {
    blockBookFiles();
    await open(tester);
    await tester.tap(find.text('Start reading'));
    await tester.pump();
    await until(tester, () => find.text('Try again').evaluate().isNotEmpty);
    expect(find.text('Couldn’t prepare your first book. Try again, or pick one in the Library.'), findsOneWidget);
    expect(find.text('Go to Library'), findsOneWidget);
    expect(c.read(libraryProvider), isEmpty, reason: 'no half-imported book');
    expect(c.read(settingsProvider).onboardingDone, isFalse, reason: 'still onboarding');
    expect(path(), '/onboarding');

    unblockBookFiles();
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await until(tester, () => path().startsWith('/read/'));
    expect(c.read(libraryProvider), hasLength(1));
    expect(c.read(settingsProvider).onboardingDone, isTrue);
  });

  testWidgets('…or on to the Library, onboarding done', (tester) async {
    blockBookFiles();
    await open(tester);
    await tester.tap(find.text('Start reading'));
    await tester.pump();
    await until(tester, () => find.text('Go to Library').evaluate().isNotEmpty);
    await tester.tap(find.text('Go to Library'));
    await tester.pumpAndSettle();
    expect(path(), '/library');
    expect(find.text('The Library'), findsOneWidget);
    expect(c.read(settingsProvider).onboardingDone, isTrue);
  });
}
