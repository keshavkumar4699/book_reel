import 'dart:io';

import 'package:book_reel/core/parsing/epub_parser.dart' show ParseProblem;
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/notebook.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/library/import_problem_sheet.dart';
import 'package:book_reel/features/notebook/notebook_screen.dart';
import 'package:book_reel/features/reader/goal_setup_sheet.dart';
import 'package:book_reel/services/notifications.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every state answered (PREMIUM_AUDIT.md §1): what happened, a way to take
/// it back, and what to do next.
void main() {
  final dirs = <Directory>[];
  tearDownAll(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final d in dirs) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  Future<ProviderContainer> container(WidgetTester tester, [void Function(ProviderContainer c)? seed]) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('undo');
    dirs.add(dir);
    late ProviderContainer c;
    await tester.runAsync(() async {
      final store = await JsonStore.open(dir);
      c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
      seed?.call(c);
    });
    addTearDown(c.dispose);
    return c;
  }

  Future<void> show(WidgetTester tester, ProviderContainer c, Widget home) async {
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(theme: buildAppTheme(Kit.appLight), home: home)));
    await tester.pumpAndSettle();
  }

  /// A toast's own frames: in, a look, and the time it stays.
  Future<void> toastIn(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> toastsGone(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets('Notebook: a removed card, highlight or word comes back with Undo; reflections can be rewritten and deleted', (tester) async {
    final c = await container(tester, (c) {
      final n = c.read(notebookProvider.notifier);
      n.toggleSaved(SavedCard(
        id: 'saved1',
        bookId: 'b',
        bookTitle: 'Walden',
        author: 'Thoreau',
        chapterTitle: 'Economy',
        startSid: 'c0.b0.s0',
        text: 'Most of the luxuries are not indispensable.',
        createdAt: DateTime.now(),
      ));
      n.addWord(word: 'sanguine', meaning: 'hopeful', sentence: 'She was sanguine.', bookTitle: 'Emma');
      n.addReflection(bookTitle: 'Walden', chapterTitle: 'Economy', text: 'Own less, live more.');
    });
    await show(tester, c, const NotebookScreen(tab: 'saved'));
    expect(find.text('Most of the luxuries are not indispensable.'), findsOneWidget, reason: 'opened on the Saved tab from the link');

    await tester.tap(find.bySemanticsLabel('Remove'));
    await toastIn(tester);
    expect(c.read(notebookProvider).saved, isEmpty);
    expect(find.text('Removed from saved'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(c.read(notebookProvider).saved.single.id, 'saved1');

    await toastsGone(tester);

    // Words: removed, and back.
    await tester.pumpWidget(const SizedBox());
    await show(tester, c, const NotebookScreen(tab: 'words'));
    await tester.tap(find.bySemanticsLabel('Remove sanguine'));
    await toastIn(tester);
    expect(find.text('“sanguine” removed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(c.read(notebookProvider).words.single.word, 'sanguine');

    await toastsGone(tester);

    // Reflections: tap to rewrite, swipe to delete (and Undo).
    await tester.pumpWidget(const SizedBox());
    await show(tester, c, const NotebookScreen(tab: 'reflections'));
    await tester.tap(find.text('Own less, live more.'));
    await tester.pumpAndSettle();
    expect(find.text('Edit reflection'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Own less, read more.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(notebookProvider).reflections.single.text, 'Own less, read more.');
    await tester.drag(find.text('Own less, read more.'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(c.read(notebookProvider).reflections, isEmpty);
    expect(find.text('Reflection deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(c.read(notebookProvider).reflections.single.text, 'Own less, read more.');
    await toastsGone(tester);
  });

  testWidgets('Notebook: an empty tab says how (a long press highlights) and offers the way back to the book', (tester) async {
    final c = await container(tester);
    await show(tester, c, const NotebookScreen(tab: 'highlights'));
    expect(find.text('Long-press a sentence while reading to highlight it.'), findsOneWidget);
    expect(find.text('Keep reading'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, c, const NotebookScreen(tab: 'words'));
    expect(find.text('Tap any word while reading, then “Add to word list”.'), findsOneWidget);
  });

  testWidgets('reminders the phone refuses: the switch goes back off, and the way to its settings', (tester) async {
    ReminderService.instance.askForTests = () async => false;
    addTearDown(() => ReminderService.instance.askForTests = null);
    final c = await container(tester, (c) => c.read(settingsProvider.notifier).update((s) => s.copyWith(goalSetupDone: true, reminderEnabled: false)));
    await show(tester, c, Builder(builder: (context) => Scaffold(body: Center(child: KitButton(label: 'Goal', onPressed: () => showGoalSheet(context))))));
    await tester.tap(find.text('Goal'));
    await tester.pumpAndSettle();
    final reminder = find.ancestor(of: find.text('Daily reminder'), matching: find.byType(KitRow));
    await tester.ensureVisible(reminder);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: reminder, matching: find.byType(KitSwitch)));
    await tester.pump();
    await toastIn(tester);
    expect(c.read(settingsProvider).reminderEnabled, isFalse, reason: 'no switch that’s on with a reminder that never comes');
    expect(find.text('Reminders need notifications'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    await toastsGone(tester);

    // Allowed: it stays on.
    ReminderService.instance.askForTests = () async => true;
    await tester.tap(find.descendant(of: reminder, matching: find.byType(KitSwitch)));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).reminderEnabled, isTrue);
  });

  testWidgets('a book that won’t import says why, where free books are, and offers another file', (tester) async {
    final c = await container(tester);
    bool? again;
    await show(
      tester,
      c,
      Builder(builder: (context) => Scaffold(body: Center(child: KitButton(label: 'Import', onPressed: () async {
        again = await showImportProblem(context, fileName: 'locked.epub', problem: ParseProblem.drm, details: 'DRM');
      })))),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t open “locked.epub”'), findsOneWidget);
    expect(find.textContaining('copy-protected (DRM)'), findsOneWidget);
    expect(find.text('Project Gutenberg'), findsOneWidget);
    expect(find.text('Standard Ebooks'), findsOneWidget);
    expect(find.text('Tell us about it'), findsOneWidget);
    await tester.tap(find.text('Choose another file'));
    await tester.pumpAndSettle();
    expect(again, isTrue);
  });
}
