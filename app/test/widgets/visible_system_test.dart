import 'dart:io';

import 'package:book_reel/core/habit/habit_engine.dart';
import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/settings.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/reader/goal_setup_sheet.dart';
import 'package:book_reel/features/settings/settings_screen.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/fake_server.dart';

/// Limits shown one way (KitAllowance), and a broken streak's ways on.
void main() {
  final dirs = <Directory>[];
  tearDownAll(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final d in dirs) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  Future<ProviderContainer> open(WidgetTester tester, Widget home, {Tier tier = Tier.free, FakeServer? server, HabitState? habit}) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('visible_ui');
    dirs.add(dir);
    late ProviderContainer c;
    await tester.runAsync(() async {
      final store = await JsonStore.open(dir);
      if (habit != null) store.saveDoc('habit', habit.toJson());
      c = ProviderContainer(overrides: [
        storeProvider.overrideWithValue(store),
        apiProvider.overrideWithValue(BookReelApi(baseUrl: server == null ? '' : 'http://fake', deviceId: 'dev1', httpClient: server?.client)),
      ]);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(tier: tier, onboardingDone: true, goalSetupDone: true));
    });
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(theme: buildAppTheme(Kit.appLight), home: home)));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    return c;
  }

  testWidgets('the plan’s limits, one way: what’s used, a bar, when it renews', (tester) async {
    await open(tester, const Scaffold(body: SingleChildScrollView(child: PlanAllowances())), tier: Tier.lite, server: FakeServer());
    expect(find.text('2 of 3 AI books this month'), findsOneWidget);
    expect(find.text('Renews 1 Dec'), findsOneWidget);
    expect(find.text('5 of 22 min of natural voice today'), findsOneWidget);
    expect(find.text('Renews tomorrow'), findsOneWidget);
    expect(find.byType(KitAllowance), findsNWidgets(2));
    expect(find.byType(KitProgress), findsNWidgets(2));

    // Used up: said in the danger colour.
    await tester.pumpWidget(const SizedBox());
    final full = FakeServer()..aiBooksUsed = 3;
    await open(tester, const Scaffold(body: SingleChildScrollView(child: PlanAllowances())), tier: Tier.lite, server: full);
    final title = tester.widget<Text>(find.text('3 of 3 AI books this month'));
    expect(title.style?.color, Kit.appLight.danger);
  });

  testWidgets('no server, nothing to show', (tester) async {
    await open(tester, const Scaffold(body: PlanAllowances()), tier: Tier.lite);
    expect(find.byType(KitAllowance), findsNothing);
  });

  HabitState broken() {
    final now = DateTime.now();
    return HabitState(streak: StreakState(current: 12, best: 20, lastGoalDate: dateKey(DateTime(now.year, now.month, now.day - 3)), freezesLeft: 0, freezeWeek: weekKey(now)));
  }

  Widget sheetOpener() => Builder(builder: (context) => Scaffold(body: Center(child: KitButton(label: 'Streak', onPressed: () => showStreakSheet(context)))));

  testWidgets('the streak sheet repairs a broken streak on a paid plan', (tester) async {
    final c = await open(tester, sheetOpener(), tier: Tier.lite, habit: broken());
    await tester.tap(find.text('Streak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repair your 12-day streak'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.read(habitProvider.notifier).displayStreak(), 12);
    expect(find.text('Repair your 12-day streak'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('on the Free plan the sheet says what Lite would do', (tester) async {
    await open(tester, sheetOpener(), habit: broken());
    await tester.tap(find.text('Streak'));
    await tester.pumpAndSettle();
    expect(find.text('Your 12-day streak ended'), findsOneWidget);
    expect(find.text('With Lite, you can repair a broken streak once a month.'), findsOneWidget);
    expect(find.text('Repair your 12-day streak'), findsNothing);
  });
}
