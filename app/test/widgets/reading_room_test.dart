import 'dart:io';
import 'dart:ui' as ui;

import 'package:book_reel/core/habit/habit_engine.dart';
import 'package:book_reel/core/models/book.dart';
import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/journal/journal_screen.dart';
import 'package:book_reel/features/room/reading_room.dart';
import 'package:book_reel/features/share/share_sheet.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:book_reel/ui/scenes.dart';
import 'package:book_reel/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The reading room (docs/GROWTH_PLAN.md, A1): the room shows your reading.
void main() {
  final now = DateTime(2026, 11, 30, 21, 30);
  String day(int back) => dateKey(DateTime(now.year, now.month, now.day - back));
  const goal = GoalConfig(dailyTarget: 10);

  BookMeta book(String id, {DateTime? finishedAt}) => BookMeta(
        id: id,
        title: 'Book $id',
        author: 'An Author',
        format: BookFormat.epub,
        addedAt: DateTime(2026, 1, 1),
        wordCount: 1000,
        chapterCount: 3,
        finishedAt: finishedAt,
      );

  group('from your reading', () {
    test('a new reader: an empty shelf, a sprout, her lamp off, and how to light it', () {
      final room = roomFor(habit: const HabitState(), books: const [], goal: goal, streak: 0, now: now);
      expect(room.away, isNull);
      expect(room.picture.shelf, isEmpty);
      expect(room.picture.plant, 0);
      expect(room.picture.lamp, 0);
      expect(room.picture.mood, RoomMood.waiting);
      expect(room.picture.welcomeBack, isFalse);
      expect(room.caption, ('Your reading room', 'Read a few cards to light her lamp'));
    });

    test('reading today: her lamp lit and brighter towards the goal; the goal met, she celebrates', () {
      final some = roomFor(
        habit: HabitState(stats: {day(0): const DailyStat(verifiedCards: 4, minutes: 3)}),
        books: const [],
        goal: goal,
        streak: 2,
        now: now,
      );
      expect(some.picture.mood, RoomMood.reading);
      expect(some.picture.lamp, closeTo(0.45 + 0.55 * 0.4, 1e-9));
      expect(some.left, 6);
      expect(some.caption.$1, '6 more cards for today’s goal');
      expect(some.picture.plant, 1);

      final done = roomFor(
        habit: HabitState(stats: {day(0): const DailyStat(verifiedCards: 12, minutes: 9)}),
        books: const [],
        goal: goal,
        streak: 8,
        now: now,
      );
      expect(done.picture.mood, RoomMood.celebrating);
      expect(done.picture.lamp, 1);
      expect(done.picture.plant, 3);
      expect(done.caption.$1, 'Today’s goal, done ✨');

      // A minutes goal counts minutes.
      final minutes = roomFor(
        habit: HabitState(stats: {day(0): const DailyStat(verifiedCards: 2, minutes: 4.2)}),
        books: const [],
        goal: const GoalConfig(unit: GoalUnit.minutes, dailyTarget: 15),
        streak: 0,
        now: now,
      );
      expect(minutes.left, 11);
      expect(minutes.caption.$1, '11 more minutes for today’s goal');
    });

    test('yesterday: she waits with your book, the lamp off until you read', () {
      final room = roomFor(
        habit: HabitState(stats: {day(1): const DailyStat(verifiedCards: 10)}),
        books: [book('a')],
        goal: goal,
        streak: 4,
        now: now,
        current: book('a'),
      );
      expect(room.away, 1);
      expect(room.picture.mood, RoomMood.waiting);
      expect(room.picture.lamp, 0);
      expect(room.picture.book, BookCover.colorFor('Book a'));
      expect(room.picture.drooping, isFalse);
      expect(room.caption, ('She’s kept your place in Book a', 'Read today to keep her plant growing'));
    });

    test('two days away: she fell asleep; the plant droops while a streak holds, or starts again as a sprout', () {
      final held = roomFor(
        habit: HabitState(stats: {day(3): const DailyStat(verifiedCards: 10)}, streak: const StreakState(current: 9, best: 9)),
        books: const [],
        goal: goal,
        streak: 9,
        now: now,
      );
      expect(held.picture.welcomeBack, isTrue);
      expect(held.picture.drooping, isTrue);
      expect(held.picture.plant, 3);
      expect(held.caption, ('Welcome back!', 'Her plant is thirsty: today’s goal waters it'));

      final lost = roomFor(
        habit: HabitState(stats: {day(5): const DailyStat(verifiedCards: 10)}, streak: const StreakState(current: 6, best: 12)),
        books: const [],
        goal: goal,
        streak: 0,
        now: now,
      );
      expect(lost.picture.welcomeBack, isTrue);
      expect(lost.picture.drooping, isFalse, reason: 'a new sprout, not a sad plant');
      expect(lost.picture.plant, 0);
      expect(lost.caption.$2, 'A fresh start and a new sprout. Your best stays 12 days');

      // A finished book is a celebration, whatever came before.
      final finishing = roomFor(
        habit: HabitState(stats: {day(5): const DailyStat(verifiedCards: 10)}),
        books: const [],
        goal: goal,
        streak: 0,
        now: now,
        finishing: true,
      );
      expect(finishing.picture.welcomeBack, isFalse);
      expect(finishing.picture.mood, RoomMood.celebrating);
    });

    test('her shelf: finished books oldest first, books since removed still there, a landing book last', () {
      final books = [
        book('new', finishedAt: DateTime(2026, 11, 20)),
        book('reading'),
        book('old', finishedAt: DateTime(2026, 3, 2)),
      ];
      Color colour(BookMeta b) => switch (b.id) {
            'old' => const Color(0xFF111111),
            'new' => const Color(0xFF222222),
            _ => const Color(0xFF333333),
          };
      final room = roomFor(habit: const HabitState(booksFinished: 3), books: books, goal: goal, streak: 0, now: now, colorOf: colour);
      expect(room.finished, 3);
      expect(room.picture.shelf.length, 3);
      expect(room.picture.shelf.sublist(1), const [Color(0xFF111111), Color(0xFF222222)], reason: 'one removed book first, then by date');

      final landing = roomFor(habit: const HabitState(booksFinished: 2), books: books, goal: goal, streak: 0, now: now, colorOf: colour, landed: books[0]);
      expect(landing.picture.shelf, const [Color(0xFF111111), Color(0xFF222222)], reason: 'the book landing is the newest');
      final before = roomFor(habit: const HabitState(booksFinished: 1), books: books, goal: goal, streak: 0, now: now, colorOf: colour, landed: books[1]);
      expect(before.picture.shelf.last, const Color(0xFF333333), reason: 'landing before it is marked finished');
      expect(before.finished, 3);
    });

    test('the plant grows at 1, 3, 7, 14 and 30 days; the window follows the clock', () {
      expect([for (final d in [0, 1, 2, 3, 6, 7, 13, 14, 29, 30, 400]) plantStageFor(d)], [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5]);
      expect(roomSkyAt(DateTime(2026, 1, 1, 7)), RoomSky.day);
      expect(roomSkyAt(DateTime(2026, 1, 1, 18)), RoomSky.evening);
      expect(roomSkyAt(DateTime(2026, 1, 1, 23)), RoomSky.night);
      expect(roomSkyAt(DateTime(2026, 1, 1, 3)), RoomSky.night);
    });
  });

  test('every state paints: each sky and mood, asleep to awake, a full shelf, a book landing', () {
    for (final sky in RoomSky.values) {
      for (final mood in RoomMood.values) {
        for (final (shelf, plant, drooping, welcome) in [
          (const <Color>[], 0, false, false),
          ([for (var i = 0; i < 45; i++) Color(0xFF000000 + i * 0x030507)], 5, true, true),
        ]) {
          final room = RoomState(shelf: shelf, plant: plant, drooping: drooping, lamp: 0.7, mood: mood, sky: sky, book: const Color(0xFF8C3B3B), welcomeBack: welcome);
          for (final t in [0.0, 0.5, 0.9, 1.0]) {
            final recorder = ui.PictureRecorder();
            ReadingRoomPainter(room, wake: t, light: t, landing: t).paint(Canvas(recorder), const Size(320, 200));
            recorder.endRecording().dispose();
          }
        }
      }
    }
    const a = RoomState(shelf: [Color(0xFF111111)], plant: 2);
    expect(const ReadingRoomPainter(a).shouldRepaint(const ReadingRoomPainter(RoomState(shelf: [Color(0xFF111111)], plant: 2))), isFalse);
    expect(const ReadingRoomPainter(a).shouldRepaint(const ReadingRoomPainter(a, wake: 0.5)), isTrue);
  });

  group('on screen', () {
    final dirs = <Directory>[];
    tearDownAll(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      for (final d in dirs) {
        if (d.existsSync()) d.deleteSync(recursive: true);
      }
    });

    Future<ProviderContainer> open(WidgetTester tester, {HabitState habit = const HabitState()}) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('room');
      dirs.add(dir);
      late ProviderContainer c;
      await tester.runAsync(() async {
        final store = await JsonStore.open(dir);
        store.saveDoc('habit', habit.toJson());
        c = ProviderContainer(overrides: [
          storeProvider.overrideWithValue(store),
          apiProvider.overrideWithValue(BookReelApi(baseUrl: '', deviceId: 'dev1')),
        ]);
        c.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true, goalSetupDone: true));
      });
      addTearDown(c.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: buildAppTheme(Kit.appLight), home: const JournalScreen()),
      ));
      await tester.pump();
      return c;
    }

    ReadingRoomPainter painter(WidgetTester tester) => tester
        .widget<CustomPaint>(find.descendant(of: find.byType(ReadingRoomView).first, matching: find.byType(CustomPaint)))
        .painter! as ReadingRoomPainter;

    testWidgets('the Journal opens on her room; tapped, it says what it shows, and shares your week', (tester) async {
      await open(tester, habit: HabitState(stats: {dateKey(DateTime.now()): const DailyStat(verifiedCards: 3, minutes: 2)}));
      expect(find.byType(ReadingRoomCard), findsOneWidget);
      expect(find.text('17 more cards for today’s goal'), findsOneWidget, reason: 'the goal is 20 cards');
      expect(find.text('Her lamp grows brighter as you read'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Your reading room\\. 17 more cards')), findsOneWidget);
      // Her lamp comes on as the Journal opens, then the room holds still.
      expect(painter(tester).light, lessThan(1));
      await tester.pumpAndSettle();
      expect(painter(tester).light, 1);
      expect(painter(tester).room.mood, RoomMood.reading);

      await tester.tap(find.byType(ReadingRoomCard));
      await tester.pumpAndSettle();
      for (final t in ['Her lamp', 'Her plant', 'Her shelf', 'While you’re away']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.text('Lit, and brighter as you near today’s goal'), findsOneWidget);
      await tester.tap(find.text('Share your room'));
      await tester.pumpAndSettle();
      expect(find.text('My week in the reading room'), findsWidgets);
      final card = tester.widget<ShareCardArt>(find.byType(ShareCardArt).first);
      expect((card.content as ProgressShare).room, isNotNull);
      expect(find.descendant(of: find.byType(ShareCardArt).first, matching: find.byType(CustomPaint)), findsWidgets);
    });

    testWidgets('back after days away: she wakes at her desk, once a day', (tester) async {
      ReadingRoomView.forgetWaking();
      final away = HabitState(stats: {dateKey(DateTime.now().subtract(const Duration(days: 4))): const DailyStat(verifiedCards: 10)});
      await open(tester, habit: away);
      expect(find.text('Welcome back!'), findsOneWidget);
      expect(painter(tester).wake, 0, reason: 'asleep as the Journal opens');
      await tester.pump(const Duration(milliseconds: 1600));
      expect(painter(tester).wake, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(painter(tester).wake, 1);

      // Seen again today (here, in a new Journal): already awake.
      await tester.pumpWidget(const SizedBox());
      await open(tester, habit: away);
      expect(painter(tester).wake, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('reduced motion: the room as it is, from the start', (tester) async {
      ReadingRoomView.forgetWaking();
      const room = RoomState(lamp: 0.6, mood: RoomMood.reading, welcomeBack: true);
      await tester.pumpWidget(const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(textDirection: TextDirection.ltr, child: SizedBox(width: 320, child: ReadingRoomView(room: room, landing: true))),
      ));
      expect(painter(tester).wake, 1);
      expect(painter(tester).light, 1);
      expect(painter(tester).landing, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
