import 'dart:io';

import 'package:book_reel/core/habit/habit_engine.dart';
import 'package:book_reel/core/models/reel_card.dart';
import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/core/text/lyric_layout.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/segments.dart';
import 'package:book_reel/data/sessions.dart';
import 'package:book_reel/data/settings.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/reader/cards/special_cards.dart';
import 'package:book_reel/features/reader/cards/text_card.dart';
import 'package:book_reel/features/reader/reader_screen.dart';
import 'package:book_reel/features/room/reading_room.dart';
import 'package:book_reel/services/music.dart';
import 'package:book_reel/ui/backdrops.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:book_reel/ui/scenes.dart';
import 'package:book_reel/ui/theme.dart';
import 'package:book_reel/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../silent_music.dart';

/// Swiping, saving and celebrating in the reader: nothing is written while a
/// reel moves, a rebuilt feed keeps the reel on screen, and meeting the goal
/// never stops the reading.
void main() {
  final dirs = <Directory>[];
  setUp(() {
    quietReader();
  });
  tearDown(() => ReaderScreen.clock = DateTime.now);
  tearDownAll(() async {
    // Writes from the last test can still be landing: wait, then clean up.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final d in dirs) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  Future<(ProviderContainer, String)> open(WidgetTester tester,
      {AppSettings Function(AppSettings)? settings, String? Function(ProviderContainer, String)? startAt, HabitState? habit}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('reader_flow');
    dirs.add(dir);
    late ProviderContainer container;
    late String bookId;
    String? start;
    await tester.runAsync(() async {
      final store = await JsonStore.open(dir);
      if (habit != null) store.saveDoc('habit', habit.toJson());
      container = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
      container.read(settingsProvider.notifier).update((s) {
        final base = s.copyWith(
            onboardingDone: true, goalSetupDone: true, gestureTutorialSeen: true, animatedBackground: false, cardLength: CardLength.standard);
        return settings == null ? base : settings(base);
      });
      bookId = (await container.read(libraryProvider.notifier).ensureStarterBook())!.id;
      if (startAt != null) {
        await container.read(segmentsProvider((bookId: bookId, length: container.read(settingsProvider).cardLength)).future);
        start = startAt(container, bookId);
      }
    });
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(Kit.forScene(Vibe.forest, ReadingTheme.of(ReadingThemeId.paper))),
        home: ReaderScreen(bookId: bookId, startSid: start),
      ),
    ));
    for (var i = 0; i < 25 && find.byType(PageView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    await tester.pump();
    return (container, bookId);
  }

  Future<void> settle(WidgetTester tester) =>
      tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));

  testWidgets('reading time counts once the reel comes to rest; the goal met is a toast, not a stop', (tester) async {
    var now = DateTime(2026, 11, 17, 9);
    ReaderScreen.clock = () => now;
    final (c, bookId) = await open(tester, settings: (s) => s.copyWith(dailyGoal: 1));
    int verified() => c.read(habitProvider).totalVerifiedCards;
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500); // past the chapter card
    await settle(tester);

    // A minute on each reel, until a whole card has been read.
    for (var i = 0; i < 8 && verified() == 0; i++) {
      now = now.add(const Duration(minutes: 1));
      final g = await tester.startGesture(const Offset(180, 420));
      await g.moveBy(const Offset(0, -40));
      await tester.pump();
      await g.moveBy(const Offset(0, -420)); // past halfway: the next reel is the page now
      await tester.pump();
      expect(verified(), 0, reason: 'nothing is written while the reel moves');
      await g.up();
      await settle(tester);
    }
    expect(verified(), 1);
    expect(c.read(libraryProvider).single.positionSid, isNotNull, reason: 'the place is saved too');

    // Goal met: a toast with the celebration a tap away, while the reels stay live.
    expect(find.text('Goal done · 1-day streak'), findsOneWidget);
    expect(find.text('See'), findsOneWidget);
    expect(find.text('Keep reading'), findsNothing, reason: 'no screen in the way');
    double page() => tester.widget<PageView>(find.byType(PageView)).controller!.page!;
    final before = page();
    now = now.add(const Duration(minutes: 1));
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
    await settle(tester);
    expect(page(), before + 1, reason: 'swiping goes on under the toast');
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(find.text('Goal done · 1-day streak'), findsNothing, reason: 'it leaves on its own');
  });

  testWidgets('a glance at the notification shade loses none of the reel’s reading time', (tester) async {
    var now = DateTime(2026, 11, 17, 9);
    ReaderScreen.clock = () => now;
    final (c, _) = await open(tester, settings: (s) => s.copyWith(dailyGoal: 1));
    int verified() => c.read(habitProvider).totalVerifiedCards;
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500); // past the chapter card
    await settle(tester);
    // A minute on each reel, with the shade pulled down and back near the end
    // of it: the reels still count as read.
    for (var i = 0; i < 8 && verified() == 0; i++) {
      now = now.add(const Duration(seconds: 59));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      now = now.add(const Duration(seconds: 1));
      await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
      await settle(tester);
    }
    expect(verified(), 1);
  });

  testWidgets('a look at the reel a book opens on counts nothing; reading on from it does, once', (tester) async {
    var now = DateTime(2026, 11, 30, 9);
    ReaderScreen.clock = () => now;
    late SegmentCard before;
    // The book reopens (where it was left) on a short card, whole on one reel.
    final (c, _) = await open(tester, settings: (s) => s.copyWith(cardLength: CardLength.snack), startAt: (c, id) {
      final cards = c.read(segmentsProvider((bookId: id, length: CardLength.snack))).value![1]!.cards;
      final budget = reelWordBudget(
          screen: const Size(360, 780), topInset: 0, bottomInset: 0, fontSize: c.read(settingsProvider).fontSize, length: CardLength.snack);
      final i = cards.indexWhere((k) => k.wordCount * maxWordRoom <= budget, 3);
      before = cards[i - 1];
      return cards[i].startSid;
    });
    final card = tester.widget<PostCard>(find.byType(PostCard));
    expect(card.lines, isNull, reason: 'the whole card on one reel');
    expect(card.spotlight, isFalse);
    int verified() => c.read(habitProvider).totalVerifiedCards;
    String onScreen() {
      final cards = find.byType(PostCard).evaluate();
      return cards.isEmpty ? '' : (cards.single.widget as PostCard).card.startSid;
    }

    void away() {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
    }

    void back() {
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
    }

    // Two minutes on it, then the app is left: only a look.
    now = now.add(const Duration(minutes: 2));
    away();
    await tester.pump();
    expect(verified(), 0, reason: 'a look at the reel the book opened on counts nothing');
    back();
    await tester.pump();

    // Read on from it: it counts, its time from the look included.
    now = now.add(const Duration(seconds: 2));
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
    await settle(tester);
    expect(verified(), 1, reason: 'two minutes and two seconds on it');

    // Back to it and on again: a card counts once.
    await tester.fling(find.byType(PageView), const Offset(0, 500), 1500);
    await settle(tester);
    expect(onScreen(), card.card.startSid);
    now = now.add(const Duration(minutes: 1));
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
    await settle(tester);
    expect(verified(), 1, reason: 'counted already');

    // Reels swiped in this visit: the one on screen counts as the app is
    // left. Back to the end of the card before, a minute on it.
    for (var i = 0; i < 8 && onScreen() != before.startSid; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, 500), 1500);
      await settle(tester);
    }
    expect(onScreen(), before.startSid);
    now = now.add(const Duration(minutes: 1));
    away();
    await tester.pump();
    expect(verified(), 2, reason: 'read in this visit: the reel on screen counts as the app goes');
    back();
    await tester.pump();
  });

  testWidgets('a feed rebuilt under the reader keeps the same reel on screen', (tester) async {
    // Card 12 of chapter 1: past the quick check after card 10.
    final (c, _) = await open(tester, startAt: (c, id) {
      final seg = c.read(segmentsProvider((bookId: id, length: CardLength.standard))).value!;
      return seg[1]!.cards[12].startSid;
    });
    final before = tester.widget<PostCard>(find.byType(PostCard));
    final pager = tester.widget<PageView>(find.byType(PageView)).controller!;
    final pageBefore = pager.page;
    // Quick checks off: fewer cards before this one (in chapters 0 and 1).
    c.read(settingsProvider.notifier).update((s) => s.copyWith(recallCards: false));
    await tester.pump();
    await settle(tester);
    final after = tester.widget<PostCard>(find.byType(PostCard));
    expect(identical(after.card, before.card), isTrue, reason: 'the same card');
    expect(after.lines, before.lines, reason: 'and the same part of it');
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, lessThan(pageBefore!), reason: 'its index moved; the reel did not');
    expect(after.animateIn, isFalse, reason: 'it was already on screen: no second fade-in');
  });

  testWidgets('each book opens on a random picture and track; pictures at the top, music at the bottom', (tester) async {
    final (c, _) = await open(tester);
    Kit kit() => Kit.of(tester.element(find.byType(PageView)));
    expect(kit().backdrop, const Backdrop.scene(Vibe.studyNight), reason: 'the study scenes come first; no pictures added yet');
    expect(c.read(musicProvider).track!.label, 'First · Artist');

    // A tap shows the controls: the chapter and every picture in a row at the top, the music at the bottom.
    await tester.tapAt(const Offset(30, 420));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(find.bySemanticsLabel('Background: Night desk'), findsOneWidget);
    expect(find.bySemanticsLabel('Background: Meadow'), findsOneWidget);
    expect(find.bySemanticsLabel('Add pictures'), findsOneWidget, reason: 'a + to add your own, at the start');
    await tester.dragUntilVisible(find.bySemanticsLabel('Background: Night'), find.byType(BackdropStrip), const Offset(-150, 0));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Background: Night'));
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect(kit().backdrop, const Backdrop.scene(Vibe.night));
    expect(kit().dark, isTrue, reason: 'light text on the night scene: sheets follow');
    expect(c.read(settingsProvider).lastBackdrop, 'scene:night', reason: 'the next book opens on another');
    expect(c.read(readerChromeProvider), isTrue, reason: 'picking keeps the controls up');

    expect(find.bySemanticsLabel('Playing First · Artist. Choose a track'), findsOneWidget);
    expect(tester.getCenter(find.bySemanticsLabel('Next track')).dy, greaterThan(tester.getCenter(find.byType(BackdropStrip)).dy));
    await tester.tap(find.bySemanticsLabel('Next track'));
    await tester.pump();
    expect(c.read(musicProvider).track!.label, 'Second · Artist');
    expect(find.bySemanticsLabel('Playing Second · Artist. Choose a track'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Pause music'));
    await tester.pump();
    expect(c.read(musicProvider).playing, isFalse);
    await tester.tap(find.bySemanticsLabel('Play music'));
    await tester.pump();
    expect(c.read(musicProvider).playing, isTrue);
    await tester.tap(find.bySemanticsLabel('Previous track'));
    await tester.pump();
    expect(c.read(musicProvider).track!.label, 'First · Artist');

    // A tap on the track: every track, to try one; it plays at once and
    // stays the track.
    await tester.tap(find.bySemanticsLabel('Playing First · Artist. Choose a track'));
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect(find.text('Tap a track to hear it; it plays on from there'), findsOneWidget);
    expect(find.text('Playing'), findsOneWidget, reason: 'the one playing is marked');
    await tester.tap(find.text('Second'));
    await tester.pump();
    expect((c.read(musicProvider).track!.label, c.read(musicProvider).playing), ('Second · Artist', true));
    await tester.tap(find.text('Second'));
    await tester.pump();
    expect(c.read(musicProvider).playing, isFalse, reason: 'the one playing: pause');
    await tester.tap(find.text('Second'));
    await tester.pump();
    expect(c.read(musicProvider).playing, isTrue);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('Tap a track to hear it; it plays on from there'), findsNothing);

    // Plain, at the end of the row (scroll it along): the reading theme's own page.
    await tester.dragUntilVisible(find.byWidgetPredicate((w) => w is BackdropThumb && w.backdrop.isPaper), find.byType(BackdropStrip), const Offset(-200, 0));
    await settle(tester);
    await tester.tap(find.byWidgetPredicate((w) => w is BackdropThumb && w.backdrop.isPaper));
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect(kit().backdrop, Backdrop.paper);
    expect(kit().palette, isNull);
  });

  testWidgets('skimmed reels count toward nothing: not the goal, the session, the words or the book', (tester) async {
    var now = DateTime(2026, 11, 17, 9);
    ReaderScreen.clock = () => now;
    final (c, bookId) = await open(tester);
    // Everything on the same (made-up) day, whatever today's date is.
    c.read(habitProvider.notifier).clock = () => now;
    c.read(sessionLogProvider.notifier).clock = () => now;
    await tester.fling(find.byType(PageView), const Offset(0, -500), 1500); // past the chapter card
    await settle(tester);
    final first = c.read(libraryProvider).single.positionSid;
    // A second on each reel: skimming.
    for (var i = 0; i < 6; i++) {
      now = now.add(const Duration(seconds: 1));
      await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
      await settle(tester);
    }
    final habit = c.read(habitProvider);
    final today = habit.today(now);
    expect(today.verifiedCards, 0);
    expect(today.skimmedCards, greaterThan(0));
    expect((today.minutes, today.words), (0.0, 0));
    expect(c.read(sessionLogProvider), isEmpty, reason: 'nothing for the feed');
    expect(c.read(libraryProvider).single.wordsRead, 0);
    expect(c.read(libraryProvider).single.positionSid, isNot(first), reason: 'the place in the book still moves on');
    // Not in silence: the rule was said (once a day: it's been said today).
    expect(c.read(storeProvider).doc('moments')?['skimmed'], dateKey(DateTime.now()));

    // A minute on each reel: reading. Cards, minutes, words and the session all count.
    for (var i = 0; i < 4; i++) {
      now = now.add(const Duration(minutes: 1));
      await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
      await settle(tester);
    }
    final read = c.read(habitProvider).today(now);
    expect(read.verifiedCards, greaterThan(0));
    expect(read.words, greaterThan(0));
    expect(c.read(sessionLogProvider).single.cards, read.verifiedCards);
    expect(c.read(libraryProvider).single.wordsRead, read.words);
  });

  testWidgets('a streak that ended while you were away: a calm fresh start, once; a paid plan can repair it', (tester) async {
    final now = DateTime.now();
    String back(int d) => dateKey(DateTime(now.year, now.month, now.day - d));
    final broken = HabitState(streak: StreakState(current: 12, best: 20, lastGoalDate: back(4), freezesLeft: 0, freezeWeek: weekKey(now)));
    final (c, _) = await open(tester, habit: broken, settings: (s) => s.copyWith(tier: Tier.lite));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Your 12-day streak ended while you were away. You can repair it once a month.'), findsOneWidget);
    await tester.tap(find.text('Repair it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.read(habitProvider.notifier).displayStreak(), 12);
    expect(find.text('Streak repaired: 12 days. Today’s goal keeps it going.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('on the Free plan, a fresh start that keeps the best; said once per broken streak', (tester) async {
    final now = DateTime.now();
    String back(int d) => dateKey(DateTime(now.year, now.month, now.day - d));
    final broken = HabitState(streak: StreakState(current: 7, best: 20, lastGoalDate: back(5), freezesLeft: 0, freezeWeek: weekKey(now)));
    final (c, _) = await open(tester, habit: broken);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('A fresh start: today’s goal begins a new streak. Your best stays 20 days 🏅'), findsOneWidget);
    expect(find.text('Repair it'), findsNothing);
    expect(c.read(storeProvider).doc('moments')?['freshStart'], back(5), reason: 'not said again for this streak');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('not finished yet: Read what you skipped goes back into the book, to a reel not read', (tester) async {
    String lastCard(ProviderContainer c, String id) {
      final seg = c.read(segmentsProvider((bookId: id, length: CardLength.standard))).value!;
      return seg[seg.keys.reduce((a, b) => a > b ? a : b)]!.cards.last.startSid;
    }

    final (c, _) = await open(tester, startAt: lastCard);
    for (var i = 0; i < 6 && find.byType(MilestoneCardView).evaluate().isEmpty; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
      await settle(tester);
    }
    await tester.tap(find.text('Read what you skipped'));
    await settle(tester);
    expect(find.byType(MilestoneCardView), findsNothing, reason: 'back in the book');
    final post = tester.widget<PostCard>(find.byType(PostCard).first);
    expect(c.read(habitProvider).counted.any((ref) => ref.endsWith(':${post.card.startSid}')), isFalse, reason: 'a reel not read yet');
  });

  testWidgets('a book skimmed to the end is not finished; one mostly read is', (tester) async {
    Future<void> toTheEnd(WidgetTester tester) async {
      for (var i = 0; i < 6 && find.byType(MilestoneCardView).evaluate().isEmpty; i++) {
        await tester.fling(find.byType(PageView), const Offset(0, -500), 1500);
        await settle(tester);
      }
      expect(find.byType(MilestoneCardView), findsOneWidget);
    }

    String lastCard(ProviderContainer c, String id) {
      final seg = c.read(segmentsProvider((bookId: id, length: CardLength.standard))).value!;
      return seg[seg.keys.reduce((a, b) => a > b ? a : b)]!.cards.last.startSid;
    }

    // Skimmed: the last card, then straight to the end.
    final (c, bookId) = await open(tester, startAt: lastCard);
    await toTheEnd(tester);
    expect(c.read(libraryProvider).single.finishedAt, isNull);
    expect(c.read(habitProvider).booksFinished, 0);
    expect(find.textContaining('doesn’t count as finished yet'), findsOneWidget);
    expect(find.text('You finished'), findsNothing);
    expect(find.byType(FinishedBookRoom), findsNothing);
    // The disappointment, a path: back to what was skipped (see below).
    expect(find.text('Read what you skipped'), findsOneWidget);

    // Mostly read (70 % of its words): back a reel and to the end again, and it counts.
    final total = c.read(libraryProvider).single.wordCount;
    c.read(libraryProvider.notifier).addWordsRead(bookId, (total * 0.7).round());
    await tester.fling(find.byType(PageView), const Offset(0, 500), 1500);
    await settle(tester);
    await toTheEnd(tester);
    expect(c.read(libraryProvider).single.finishedAt, isNotNull);
    expect(c.read(habitProvider).booksFinished, 1);
    expect(find.text('You finished'), findsOneWidget);
    // It lands on her shelf: the newest book there, in its cover's colour.
    expect(find.byType(FinishedBookRoom), findsOneWidget);
    expect(find.text('It’s on her shelf now'), findsOneWidget);
    final room = tester.widget<ReadingRoomView>(find.byType(ReadingRoomView)).room;
    expect(room.shelf.last, BookCover.colorFor(c.read(libraryProvider).single.title));
    expect(room.mood, RoomMood.celebrating);
  });
}
