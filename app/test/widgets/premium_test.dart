import 'dart:async';
import 'dart:io';

import 'package:book_reel/app.dart';
import 'package:book_reel/core/habit/habit_engine.dart';
import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/settings.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/data/usage.dart';
import 'package:book_reel/features/premium/premium_screen.dart';
import 'package:book_reel/features/settings/settings_screen.dart';
import 'package:book_reel/services/billing.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../data/fake_server.dart';
import '../services/billing_test.dart' show FakeStore;
import '../silent_music.dart';

/// Cloro Lite's screen: in front of the app as it opens, on the Free plan,
/// once the app has been used on two days; one tap to Google Play's sheet.
void main() {
  late Directory dir;
  late JsonStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('premium');
    store = await JsonStore.open(dir);
    quietReader();
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// A few frames: animations run (the screen keeps a slow glow going, so it never settles).
  Future<void> frames(WidgetTester tester, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  String day(int back) {
    final now = DateTime.now();
    return dateKey(DateTime(now.year, now.month, now.day - back));
  }

  test('days of use: each day once; before they were kept, the days with reading', () async {
    final c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final usage = c.read(usageProvider.notifier);
    final now = DateTime(2026, 11, 30, 9);
    usage.recordOpen(now);
    usage.recordOpen(now.add(const Duration(hours: 5)));
    expect(c.read(usageProvider).days, 1, reason: 'a day counts once');
    expect(c.read(usageProvider).daysBefore(now), 0);
    usage.recordOpen(DateTime(2026, 12, 1, 8));
    expect(c.read(usageProvider).days, 2);
    expect(c.read(usageProvider).daysBefore(DateTime(2026, 12, 2)), 2);

    // An install from before: its reading days stand in.
    final before = Directory.systemTemp.createTempSync('premium_before');
    addTearDown(() => before.deleteSync(recursive: true));
    final oldStore = await JsonStore.open(before);
    oldStore.saveDoc('habit', HabitState(stats: {
      '2026-11-20': const DailyStat(verifiedCards: 3, minutes: 4),
      '2026-11-22': const DailyStat(verifiedCards: 1, minutes: 1),
    }).toJson());
    final older = ProviderContainer(overrides: [storeProvider.overrideWithValue(oldStore)]);
    addTearDown(older.dispose);
    expect(older.read(usageProvider).days, 2);
    expect(older.read(usageProvider).lastDay, '2026-11-22');

    // Due on the Free plan once set up, after two days of use.
    const free = AppSettings(onboardingDone: true);
    final today = DateTime(2026, 12, 2);
    expect(premiumDue(usage: const UsageState(days: 2, lastDay: '2026-12-01'), settings: free, now: today), isTrue);
    expect(premiumDue(usage: const UsageState(days: 2, lastDay: '2026-12-02'), settings: free, now: today), isFalse,
        reason: 'today is only the second day');
    expect(premiumDue(usage: const UsageState(days: 5, lastDay: '2026-12-01'), settings: free.copyWith(tier: Tier.lite), now: today), isFalse,
        reason: 'not on a paid plan');
    expect(premiumDue(usage: const UsageState(days: 5, lastDay: '2026-12-01'), settings: const AppSettings(), now: today), isFalse,
        reason: 'not before onboarding');
    await store.flush();
    await oldStore.flush();
  });

  Future<ProviderContainer> openApp(WidgetTester tester, {required int daysBefore, Tier tier = Tier.free}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    store.saveDoc('usage', {'days': daysBefore, 'lastDay': daysBefore == 0 ? null : day(1)});
    final c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    c.read(settingsProvider.notifier).update((s) => s.copyWith(
        onboardingDone: true, goalSetupDone: true, gestureTutorialSeen: true, animatedBackground: false, tier: tier));
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const BookReelApp()));
    await tester.pump();
    // The screen rises in, then its lines come in one after another.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    return c;
  }

  testWidgets('after two days of use the app opens on Cloro Lite; Not now goes to the book', (tester) async {
    final c = await openApp(tester, daysBefore: 2);
    expect(find.byType(PremiumScreen), findsOneWidget);
    expect(find.text('Cloro Lite'), findsOneWidget);
    for (final f in liteFeatures()) {
      await tester.scrollUntilVisible(find.text(f.title), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text(f.title), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Start Lite, \$3.99 a month'), findsOneWidget);
    expect(c.read(usageProvider).days, 3, reason: 'today is a day of use too');

    // Without Play subscriptions in this build, the button shows the plans.
    await tester.tap(find.bySemanticsLabel('Start Lite, \$3.99 a month'));
    await frames(tester);
    expect(find.byType(PlanPicker), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await frames(tester);
    expect(find.byType(PlanPicker), findsNothing);

    await tester.tap(find.text('Not now'));
    await frames(tester);
    expect(find.byType(PremiumScreen), findsNothing);
    expect(c.read(routerProvider).routerDelegate.currentConfiguration.uri.path, '/reading');
  });

  testWidgets('not in the first two days, and never on a paid plan', (tester) async {
    await openApp(tester, daysBefore: 1);
    expect(find.byType(PremiumScreen), findsNothing, reason: 'the second day');
    await tester.pumpWidget(const SizedBox());
    await openApp(tester, daysBefore: 9, tier: Tier.plus);
    expect(find.byType(PremiumScreen), findsNothing, reason: 'already paying');
  });

  testWidgets('plans read the same everywhere: one row, one way to say a price and a free trial', (tester) async {
    final server = FakeServer();
    final play = FakeStore();
    BillingController.gatewayFactory = () => play;
    addTearDown(() => BillingController.gatewayFactory = PlayStoreGateway.new);
    final c = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(BookReelApi(baseUrl: 'http://fake', deviceId: 'dev1', httpClient: server.client)),
    ]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildAppTheme(Kit.appLight), home: const Scaffold(body: SingleChildScrollView(child: PlanPicker()))),
    ));
    c.read(billingProvider);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    // As the premium screen says it: "{price} a month", "Free for {trial}, then {price} a month".
    expect(find.text('Lite · ₹149 a month'), findsOneWidget);
    expect(find.textContaining('Free for 7 days, then ₹249 a month.'), findsOneWidget, reason: 'Plus has a trial on Play');
    expect(find.text('Subscribe'), findsNWidgets(4));
    expect(find.textContaining('/mo'), findsNothing);
    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('Lite · ₹1199 a year'), findsOneWidget);
    expect(find.textContaining('Free for'), findsNothing, reason: 'no trial on the yearly offers');

    // On Lite: its row is ticked, with nothing to tap; the others switch.
    c.read(settingsProvider.notifier).update((s) => s.copyWith(tier: Tier.lite));
    await tester.pumpAndSettle();
    expect(find.text('Switch'), findsNWidgets(3));
    await tester.tap(find.text('Lite · ₹1199 a year'));
    await tester.pump();
    expect(play.bought, isEmpty);
    await tester.tap(find.text('Plus · ₹2199 a year'));
    await tester.pump();
    expect(play.bought.single.$1.tier, Tier.plus);
    expect(play.bought.single.$1.yearly, isTrue);
  });

  testWidgets('with Play live: one tap opens Google Play for Lite, monthly; once bought, the screen goes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    final play = FakeStore();
    BillingController.gatewayFactory = () => play;
    addTearDown(() => BillingController.gatewayFactory = PlayStoreGateway.new);
    final c = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(BookReelApi(baseUrl: 'http://fake', deviceId: 'dev1', httpClient: server.client)),
    ]);
    addTearDown(c.dispose);
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('Home'))),
      GoRoute(path: '/premium', builder: (_, _) => const PremiumScreen()),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(theme: buildAppTheme(Kit.appLight), routerConfig: router),
    ));
    c.read(billingProvider);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    unawaited(router.push('/premium'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // Play's price for this buyer (₹149 here).
    expect(find.bySemanticsLabel('Start Lite, ₹149 a month'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Start Lite, ₹149 a month'));
    await tester.pump();
    expect(play.bought.single.$1.tier, Tier.lite);
    expect(play.bought.single.$1.yearly, isFalse);

    // Bought and verified: Lite is on, and the screen gives way to the app.
    server.playTokens['tok-lite'] = 'lite';
    play.deliver([const StorePurchase(productId: 'bookreel_lite', token: 'tok-lite', state: PurchaseState.owned)]);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.read(settingsProvider).tier, Tier.lite);
    expect(find.byType(PremiumScreen), findsNothing);
    expect(find.text('Welcome to Lite'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
