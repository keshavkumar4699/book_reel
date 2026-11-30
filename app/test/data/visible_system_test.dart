import 'dart:io';

import 'package:book_reel/core/habit/habit_engine.dart';
import 'package:book_reel/data/allowances.dart';
import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/segments.dart';
import 'package:book_reel/data/settings.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/data/sync_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';

/// A visible system (PREMIUM_AUDIT §1–2): freezes and fresh starts said,
/// limits shown one way, Claude's cuts accounted for, sync status known.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late JsonStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('visible');
    store = await JsonStore.open(dir);
  });

  tearDown(() async {
    await store.flush();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  ProviderContainer container({FakeServer? server, Tier tier = Tier.free, HabitState? habit, DateTime? now}) {
    if (habit != null) store.saveDoc('habit', habit.toJson());
    final c = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(BookReelApi(baseUrl: server == null ? '' : 'http://fake', deviceId: 'dev1', httpClient: server?.client)),
    ]);
    addTearDown(c.dispose);
    c.read(settingsProvider.notifier).update((s) => s.copyWith(tier: tier, dailyGoal: 2, goalUnit: GoalUnit.cards));
    if (now != null) c.read(habitProvider.notifier).clock = () => now;
    return c;
  }

  String day(DateTime d, int back) => dateKey(DateTime(d.year, d.month, d.day - back));

  test('a freeze that keeps the streak, and a streak that starts again, are told with the goal', () {
    final now = DateTime(2026, 11, 30, 10); // a Monday: a fresh freeze
    final c = container(now: now, habit: HabitState(streak: StreakState(current: 6, best: 9, lastGoalDate: day(now, 2), freezesLeft: 1)));
    final habit = c.read(habitProvider.notifier);
    habit.recordCard(words: 60, dwellMs: 30000, cardRef: 'a');
    final met = habit.recordCard(words: 60, dwellMs: 30000, cardRef: 'b');
    expect(met.goalJustMet, isTrue);
    expect(met.freezesUsed, 1, reason: 'yesterday was missed; a freeze covered it');
    expect(met.restartedFrom, isNull);
    expect(met.streak, 7);

    final later = DateTime(2026, 12, 9, 10);
    final d = container(now: later, habit: HabitState(streak: StreakState(current: 12, best: 12, lastGoalDate: day(later, 5), freezesLeft: 0, freezeWeek: weekKey(later))));
    final h = d.read(habitProvider.notifier);
    h.recordCard(words: 60, dwellMs: 30000, cardRef: 'a');
    final again = h.recordCard(words: 60, dwellMs: 30000, cardRef: 'b');
    expect(again.restartedFrom, 12, reason: 'too many days missed: a new streak');
    expect(again.streak, 1);
    expect(again.freezesUsed, 0);
  });

  test('a broken streak can be repaired on a paid plan, once a month, after a week at most', () {
    final now = DateTime(2026, 11, 30, 10);
    final broken = HabitState(streak: StreakState(current: 12, best: 20, lastGoalDate: day(now, 4), freezesLeft: 0, freezeWeek: weekKey(now)));
    final free = container(now: now, habit: broken);
    expect(free.read(habitProvider.notifier).brokenStreak(), 12);
    expect(free.read(habitProvider.notifier).canRepairStreak(), isFalse, reason: 'the Free plan');
    expect(free.read(habitProvider.notifier).repairStreak(), isNull);

    final lite = container(now: now, tier: Tier.lite, habit: broken);
    final h = lite.read(habitProvider.notifier);
    expect(h.canRepairStreak(), isTrue);
    expect(h.repairStreak(), 12);
    expect(h.displayStreak(), 12, reason: 'kept, and today’s goal goes on from it');
    expect(h.brokenStreak(), isNull);
    expect(lite.read(habitProvider).streak.frozenDates, containsAll([day(now, 3), day(now, 2), day(now, 1)]));
    expect(lite.read(habitProvider).repairedMonth, '2026-11');
    // Today's goal continues it.
    h.recordCard(words: 60, dwellMs: 30000, cardRef: 'a');
    expect(h.recordCard(words: 60, dwellMs: 30000, cardRef: 'b').streak, 13);

    // Broken again the same month: no second repair.
    final later = DateTime(2026, 11, 30 + 0, 23);
    final again = container(now: later, tier: Tier.lite, habit: HabitState(
      streak: StreakState(current: 5, best: 20, lastGoalDate: day(later, 3), freezesLeft: 0, freezeWeek: weekKey(later)),
      repairedMonth: '2026-11',
    ));
    expect(again.read(habitProvider.notifier).canRepairStreak(), isFalse);

    // More than a week away: a fresh start instead.
    final long = container(now: now, tier: Tier.lite, habit: HabitState(streak: StreakState(current: 9, best: 9, lastGoalDate: day(now, 12), freezesLeft: 0, freezeWeek: weekKey(now))));
    expect(long.read(habitProvider.notifier).canRepairStreak(), isFalse);
  });

  test('Claude’s cuts: on their way, used up for the month, or offline', () {
    final c = container();
    final status = c.read(aiCutStatusProvider.notifier);
    status.asked('bk', [2, 3]);
    expect(c.read(aiCutStatusProvider).coming('bk', 2), isTrue);
    status.answered('bk', [2]);
    expect(c.read(aiCutStatusProvider).coming('bk', 2), isFalse);
    expect(c.read(aiCutStatusProvider).coming('bk', 3), isTrue);
    status.failed('bk', [3], quota: true, offline: false);
    expect(c.read(aiCutStatusProvider).quotaReached, isTrue);
    expect(c.read(aiCutStatusProvider).pending, isEmpty);
    status.failed('bk', [4], quota: false, offline: true);
    expect((c.read(aiCutStatusProvider).quotaReached, c.read(aiCutStatusProvider).offline), (true, true));
    status.answered('bk', [5]);
    expect((c.read(aiCutStatusProvider).quotaReached, c.read(aiCutStatusProvider).offline), (false, false));
  });

  test('the allowances, from the server: AI books this month and today’s natural voice', () async {
    final server = FakeServer();
    final c = container(server: server, tier: Tier.lite);
    final ai = (await c.read(aiAllowanceProvider.future))!;
    expect((ai.used, ai.limit, ai.left, ai.exhausted), (2, 3, 1, false));
    expect(ai.renews, DateTime.utc(2026, 12));
    final voice = (await c.read(speechAllowanceProvider.future))!;
    expect((voice.used, voice.limit), (5, 22));
    expect(voice.renews, DateTime.utc(2026, 12, 1));

    // On the Free plan there are no AI books to count; nor without a server.
    final free = container(server: server);
    expect(await free.read(aiAllowanceProvider.future), isNull);
    final offline = container(tier: Tier.lite);
    expect(await offline.read(aiAllowanceProvider.future), isNull);
    expect(await offline.read(speechAllowanceProvider.future), isNull);
  });

  test('sync status: when everything last went, and the days still waiting', () async {
    final server = FakeServer();
    store.saveDoc('outbox', {
      'events': [
        {'book_id': 'b', 'card_ref': 'b:1', 'words': 50, 'dwell_ms': 20000, 'ts': '2026-11-28T09:00:00.000Z'},
        {'book_id': 'b', 'card_ref': 'b:2', 'words': 50, 'dwell_ms': 20000, 'ts': '2026-11-28T09:01:00.000Z'},
        {'book_id': 'b', 'card_ref': 'b:3', 'words': 50, 'dwell_ms': 20000, 'ts': '2026-11-29T09:00:00.000Z'},
      ],
    });
    final c = container(server: server);
    expect(c.read(syncStatusProvider).waitingDays, 2);
    expect(c.read(syncStatusProvider).lastSync, isNull);
    await c.read(syncServiceProvider).syncNow();
    expect(c.read(syncStatusProvider).waitingDays, 0);
    expect(c.read(syncStatusProvider).lastSync, isNotNull);
    expect(DateTime.now().difference(c.read(syncStatusProvider).lastSync!).inMinutes, 0);
  });
}
