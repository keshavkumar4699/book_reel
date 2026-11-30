import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:book_reel/core/models/reel_card.dart';
import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/data/habit.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/library.dart';
import 'package:book_reel/data/notebook.dart';
import 'package:book_reel/data/segments.dart';
import 'package:book_reel/data/settings_provider.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:book_reel/core/models/book.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late JsonStore store;
  late ProviderContainer container;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bookreel_test');
    store = await JsonStore.open(dir);
    container = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
  });

  tearDown(() async {
    container.dispose();
    await store.flush();
    await dir.delete(recursive: true);
  });

  test('imports the starter book once, parses and segments it', () async {
    final library = container.read(libraryProvider.notifier);
    final meta = await library.ensureStarterBook();
    expect(meta, isNotNull);
    expect(meta!.title, "Alice's Adventures in Wonderland");
    expect(meta.isPublicDomain, isTrue);
    expect(await library.ensureStarterBook(), isNull, reason: 'starter is imported only once');
    expect(container.read(libraryProvider), hasLength(1));

    final segments = await container.read(segmentsProvider((bookId: meta.id, length: CardLength.standard)).future);
    expect(segments, hasLength(11));
    expect(segments.values.every((s) => s.source == SegmentSource.rules), isTrue);
    expect(File(store.blobPath('${meta.id}.rules$ruleSegmentsVersion.standard.json')).existsSync(), isTrue);
  });

  test('re-importing the same file returns the existing entry', () async {
    final bytes = File('assets/books/alice.epub').readAsBytesSync();
    final library = container.read(libraryProvider.notifier);
    final a = await library.importBytes(bytes, 'a.epub');
    final b = await library.importBytes(bytes, 'copy.epub');
    expect(a.id, b.id);
    expect(container.read(libraryProvider), hasLength(1));
  });

  test('reading position and progress persist across restarts', () async {
    final library = container.read(libraryProvider.notifier);
    final meta = (await library.ensureStarterBook())!;
    final content = await container.read(bookContentProvider(meta.id).future);
    final sid = content.chapters[5].blocks[0].sentences[0].id;
    library.updatePosition(meta.id, sid: sid, offset: 187, progress: progressAt(content, sid));
    await store.flush();

    final store2 = await JsonStore.open(dir);
    final reopened = ProviderContainer(overrides: [storeProvider.overrideWithValue(store2)]);
    final again = reopened.read(libraryProvider).single;
    expect(again.positionSid, sid);
    // Part-way through a long sentence that continues over several reels.
    expect(again.positionOffset, 187);
    expect(again.progress, greaterThan(0.3));
    expect(again.progress, lessThan(0.7));
    // The book's fonts chosen on import survive too.
    expect(again.voice, meta.voice);
    expect(again.voiceSource, 'rules');
    // Moving on to the start of a sentence clears the offset.
    reopened.read(libraryProvider.notifier).updatePosition(meta.id, sid: sid, progress: 0.5);
    expect(reopened.read(libraryProvider).single.positionOffset, 0);
    reopened.dispose();
    await store2.flush();
  });

  test('habit: verified cards complete the goal once and start a streak', () {
    container.read(settingsProvider.notifier).update((s) => s.copyWith(dailyGoal: 3));
    final habit = container.read(habitProvider.notifier);
    habit.clock = () => DateTime(2026, 11, 9, 9);
    expect(habit.recordCard(words: 120, dwellMs: 2000).verified, isFalse, reason: 'skimmed');
    habit.recordCard(words: 120, dwellMs: 30000);
    habit.recordCard(words: 120, dwellMs: 30000);
    final third = habit.recordCard(words: 120, dwellMs: 30000);
    expect(third.goalJustMet, isTrue);
    expect(third.streak, 1);
    expect(habit.recordCard(words: 120, dwellMs: 30000).goalJustMet, isFalse);
    final today = container.read(habitProvider).today(DateTime(2026, 11, 9));
    expect(today.verifiedCards, 4);
    expect(today.skimmedCards, 1);
  });

  test('habit: a card counts once, however often it is seen again, after a restart too', () async {
    final habit = container.read(habitProvider.notifier);
    habit.clock = () => DateTime(2026, 11, 30, 9);
    expect(habit.recordCard(words: 120, dwellMs: 2000, bookId: 'bk', cardRef: 'bk:c1.b0.s0').verified, isFalse, reason: 'skimmed');
    expect(habit.recordCard(words: 120, dwellMs: 30000, bookId: 'bk', cardRef: 'bk:c1.b0.s0').verified, isTrue,
        reason: 'skimmed before, read now: it counts');
    final again = habit.recordCard(words: 120, dwellMs: 30000, bookId: 'bk', cardRef: 'bk:c1.b0.s0');
    expect(again.verified, isFalse);
    expect(again.again, isTrue);
    expect(container.read(habitProvider).today(DateTime(2026, 11, 30)).verifiedCards, 1);
    expect(container.read(habitProvider).today(DateTime(2026, 11, 30)).words, 120, reason: 'its words once too');
    // Kept across a restart.
    final c2 = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(c2.dispose);
    expect(c2.read(habitProvider.notifier).recordCard(words: 120, dwellMs: 30000, cardRef: 'bk:c1.b0.s0').again, isTrue);
    // Only the most recent are remembered.
    for (var i = 0; i < HabitState.countedKept; i++) {
      habit.recordCard(words: 20, dwellMs: 30000, cardRef: 'bk:c2.b$i.s0');
    }
    expect(container.read(habitProvider).counted, hasLength(HabitState.countedKept));
    expect(habit.recordCard(words: 120, dwellMs: 30000, cardRef: 'bk:c1.b0.s0').verified, isTrue, reason: 'long ago: it counts again');
  });

  test('habit: without a server nothing is queued for upload, and an old queue is dropped', () async {
    // An earlier version queued every card, even with nowhere to send it.
    await store.saveDoc('outbox', {
      'events': [for (var i = 0; i < 3000; i++) {'book_id': 'bk', 'card_ref': 'bk:$i', 'words': 50, 'dwell_ms': 9000, 'ts': '2026-11-01T09:00:00Z'}],
    });
    final c = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    c.read(habitProvider.notifier).recordCard(words: 120, dwellMs: 30000, bookId: 'bk', cardRef: 'bk:c0.b0.s0');
    expect(store.doc('outbox')!['events'], isEmpty);
    expect(c.read(habitProvider).totalVerifiedCards, 1, reason: 'the reading itself still counts');
  });

  test('notebook: highlights, saves, words and markdown export', () {
    final n = container.read(notebookProvider.notifier);
    final h = n.toggleHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s0', text: 'A key idea.');
    expect(h, isNotNull);
    n.updateHighlight(h!.copyWith(note: 'Use this at work'));
    n.toggleSaved(SavedCard(
      id: '1', bookId: 'b', bookTitle: 'Book', author: 'A', chapterTitle: 'One', startSid: 'c0.b0.s0',
      text: 'Card text', createdAt: DateTime(2026),
    ));
    n.addWord(word: 'sanguine', meaning: 'optimistic', sentence: 'She was sanguine.', bookTitle: 'Book');
    n.addReflection(bookTitle: 'Book', chapterTitle: 'One', text: 'Start small.');
    final state = container.read(notebookProvider);
    expect(state.isSaved('b', 'c0.b0.s0'), isTrue);
    expect(state.hasWord('Sanguine'), isTrue);
    final md = notebookToMarkdown(state);
    expect(md, contains('> A key idea.'));
    expect(md, contains('Use this at work'));
    expect(md, contains('**sanguine**: optimistic'));
    expect(md, contains('Start small.'));
    expect(n.toggleHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s0', text: 'A key idea.'), isNull);
  });

  test('notebook: a like keeps the reel’s words; unliked, they go too; they come back after a restart', () {
    final n = container.read(notebookProvider.notifier);
    LikedQuote quote(String sid, String text, int day) => LikedQuote(
        bookId: 'b', sid: sid, bookTitle: 'Walden', author: 'Thoreau', chapterTitle: 'Economy', text: text, likedAt: DateTime(2026, 11, day));
    expect(n.toggleLike('b', 'c0.b0.s0', quote: () => quote('c0.b0.s0', 'Simplify, simplify.', 2)), isTrue);
    expect(n.toggleLike('b', 'c0.b1.s0', quote: () => quote('c0.b1.s0', 'Our life is frittered away by detail.', 5)), isTrue);
    n.like('b', 'c0.b2.s0'); // as an older version kept it: no words
    var state = container.read(notebookProvider);
    expect(state.liked, hasLength(3));
    expect(state.likedNewestFirst.map((q) => q.text), ['Our life is frittered away by detail.', 'Simplify, simplify.'],
        reason: 'the newest first; a like without words isn’t a quote');

    // Words for the older like, once its book is opened; never over a kept one.
    n.keepLikedWords([
      const LikedQuote(bookId: 'b', sid: 'c0.b2.s0', bookTitle: 'Walden', author: 'Thoreau', chapterTitle: 'Economy', text: 'Be still.'),
      quote('c0.b0.s0', 'Something else.', 9),
      quote('c0.b9.s0', 'Not liked.', 9),
    ]);
    state = container.read(notebookProvider);
    expect(state.likedNewestFirst.map((q) => q.text), ['Our life is frittered away by detail.', 'Simplify, simplify.', 'Be still.'],
        reason: 'liked at a time nobody kept: last');

    final back = NotebookState.fromJson(state.toJson());
    expect(back.likedNewestFirst.map((q) => (q.text, q.likedAt, q.bookTitle)), state.likedNewestFirst.map((q) => (q.text, q.likedAt, q.bookTitle)));

    // Unliked: the words go with it.
    expect(n.toggleLike('b', 'c0.b0.s0'), isFalse);
    state = container.read(notebookProvider);
    expect(state.likedQuotes.keys, unorderedEquals(['b|c0.b1.s0', 'b|c0.b2.s0']));
  });

  test('highlights cover a range of words, possibly over several sentences', () {
    final at = DateTime(2026, 11, 12);
    // "quiet power" inside c0.b1.s2, and from c0.b1.s2[10] to c0.b2.s0[5].
    final word = Highlight(id: 'w', bookId: 'b', bookTitle: 'B', sid: 'c0.b1.s2', start: 4, end: 15, text: 'quiet power', createdAt: at);
    final span = Highlight(id: 's', bookId: 'b', bookTitle: 'B', sid: 'c0.b1.s2', endSid: 'c0.b2.s0', start: 10, end: 5, text: '…', createdAt: at);
    final whole = Highlight(id: 'h', bookId: 'b', bookTitle: 'B', sid: 'c0.b1.s2', text: 'All of it.', createdAt: at);
    expect(word.spanIn('c0.b1.s2', 40), (from: 4, to: 15));
    expect(word.spanIn('c0.b1.s3', 40), isNull);
    expect(span.spanIn('c0.b1.s2', 40), (from: 10, to: 40));
    expect(span.spanIn('c0.b1.s9', 30), (from: 0, to: 30), reason: 'sentences in between are covered whole');
    expect(span.spanIn('c0.b2.s0', 30), (from: 0, to: 5));
    expect(span.spanIn('c0.b2.s1', 30), isNull);
    expect(whole.spanIn('c0.b1.s2', 12), (from: 0, to: 12), reason: 'older highlights cover their whole sentence');
    // Order is by chapter, then block, then sentence (not string order).
    expect(compareSids('c0.b2.s0', 'c0.b10.s0'), lessThan(0));
    // Ranges survive storage and sync.
    final back = Highlight.fromJson(span.toJson());
    expect((back.sid, back.endSid, back.start, back.end), ('c0.b1.s2', 'c0.b2.s0', 10, 5));
    expect(Highlight.fromJson(whole.toJson()).start, isNull);
    expect(whole.toJson().containsKey('end_sid'), isFalse);
  });

  test('adjusted highlights are saved over the ones they absorbed', () {
    final n = container.read(notebookProvider.notifier);
    final a = n.addHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s0', text: 'First.');
    final b = n.addHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s1', text: 'Second.');
    expect(container.read(notebookProvider).highlightsIn('b', 'c0.b0.s1').map((h) => h.id), [b.id]);
    final merged = a.withRange(sid: 'c0.b0.s0', endSid: 'c0.b0.s1', start: 0, end: 7, text: 'First. Second.');
    n.saveHighlight(merged, absorbed: {b.id});
    final all = container.read(notebookProvider).highlights;
    expect(all.map((h) => h.id), [a.id]);
    expect((all.single.endSid, all.single.text), ('c0.b0.s1', 'First. Second.'));
    expect(container.read(notebookProvider).highlightsIn('b', 'c0.b0.s1').single.id, a.id);
  });

  test('removed notes come back where they were (Undo); reflections can be rewritten', () {
    final n = container.read(notebookProvider.notifier);
    final a = n.addHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s0', text: 'First.');
    final b = n.addHighlight(bookId: 'b', bookTitle: 'Book', sid: 'c0.b0.s1', text: 'Second.');
    expect(container.read(notebookProvider).highlights.map((h) => h.id), [b.id, a.id]);
    final (removed, at) = n.removeHighlight(a.id)!;
    expect(container.read(notebookProvider).highlights.map((h) => h.id), [b.id]);
    n.restoreHighlight(removed, at);
    n.restoreHighlight(removed, at); // twice: still once
    expect(container.read(notebookProvider).highlights.map((h) => h.id), [b.id, a.id]);
    expect(n.removeHighlight('gone'), isNull);

    for (final (i, sid) in ['c0.b0.s0', 'c0.b0.s1', 'c0.b0.s2'].indexed) {
      n.toggleSaved(SavedCard(id: 's$i', bookId: 'b', bookTitle: 'Book', author: 'A', chapterTitle: 'One', startSid: sid, text: 'Text $i', createdAt: DateTime(2026, 1, i + 1)));
    }
    final saved = n.removeSaved('s1')!;
    n.restoreSaved(saved.$1, saved.$2);
    expect(container.read(notebookProvider).saved.map((c) => c.id), ['s2', 's1', 's0']);

    n.addWord(word: 'serene', meaning: 'calm', sentence: 'A serene lake.', bookTitle: 'Book');
    n.addWord(word: 'lucid', meaning: 'clear', sentence: 'A lucid account.', bookTitle: 'Book');
    final before = container.read(notebookProvider).words.map((w) => w.word).toList();
    final word = n.removeWord('serene')!;
    n.restoreWord(word.$1, word.$2);
    expect(container.read(notebookProvider).words.map((w) => w.word), before);

    n.addReflection(bookTitle: 'Book', chapterTitle: 'One', text: 'Walk more.');
    final r = container.read(notebookProvider).reflections.single;
    n.editReflection(r.id, '  Walk every morning.  ');
    n.editReflection(r.id, '   ');
    expect(container.read(notebookProvider).reflections.single.text, 'Walk every morning.');
    expect(container.read(notebookProvider).reflections.single.createdAt, r.createdAt);
    final gone = n.removeReflection(r.id)!;
    expect(container.read(notebookProvider).reflections, isEmpty);
    n.restoreReflection(gone.$1, gone.$2);
    expect(container.read(notebookProvider).reflections.single.text, 'Walk every morning.');
  });

  test('a removed book waits for Undo before its files go; the starter book comes back only when asked', () async {
    final library = container.read(libraryProvider.notifier);
    final meta = (await library.ensureStarterBook())!;
    final content = File(store.blobPath('${meta.id}.content.json'));
    expect(content.existsSync(), isTrue);

    // Taken out: off the shelf, files kept; put back as it was.
    library.updatePosition(meta.id, sid: 'c3.b2.s1', progress: 0.3);
    final out = library.takeOut(meta.id)!;
    expect(container.read(libraryProvider), isEmpty);
    expect(content.existsSync(), isTrue, reason: 'kept for an Undo');
    library.putBack(out);
    expect(container.read(libraryProvider).single.positionSid, 'c3.b2.s1');
    await library.forget(meta.id);
    expect(content.existsSync(), isTrue, reason: 'never the files of a book on the shelf');

    // Removed for good: the files go, and the starter doesn't come back by itself.
    library.takeOut(meta.id);
    await library.forget(meta.id);
    expect(content.existsSync(), isFalse);
    expect(await library.ensureStarterBook(), isNull, reason: 'the flag survives later saves');
    expect(container.read(libraryProvider), isEmpty);

    // Asked for (Library → Add a free classic): there it is.
    final again = await library.addStarterBook();
    expect(again.id, meta.id);
    expect(container.read(libraryProvider), hasLength(1));
  });

  test('an older install that lost the starter flag doesn’t get the book back', () async {
    final bytes = File('assets/books/alice.epub').readAsBytesSync();
    final library = container.read(libraryProvider.notifier);
    final meta = await library.importBytes(bytes, 'mine.epub');
    // As an earlier version saved it: no flag; and a second book there.
    await store.saveDoc('library', {'books': [meta.toJson()]});
    final fresh = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(fresh.dispose);
    expect(await fresh.read(libraryProvider.notifier).ensureStarterBook(), isNull);
    expect(store.doc('library')?['starterImported'], isTrue);
  });

  test('word review moves words through spaced intervals', () {
    final now = DateTime(2026, 11, 9);
    var w = WordEntry(word: 'x', meaning: 'm', sentence: '', bookTitle: '', addedAt: now, dueAt: now);
    w = w.reviewed(remembered: true, now: now);
    expect(w.dueAt, now.add(const Duration(days: 3)));
    w = w.reviewed(remembered: false, now: now);
    expect(w.box, 0);
    expect(w.dueAt, now.add(const Duration(days: 1)));
  });

  test('every saved document comes back after a restart (mood and sessions included)', () async {
    final dir = Directory.systemTemp.createTempSync('store_reopen');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = await JsonStore.open(dir);
    for (final name in ['settings', 'mood', 'sessions', 'some_future_doc']) {
      await store.saveDoc(name, {'name': name});
    }
    await store.flush();
    File('${dir.path}/half.json.tmp').writeAsStringSync('{"broken"');
    File('${dir.path}/corrupt.json').writeAsStringSync('{"broken"');

    final again = await JsonStore.open(dir);
    for (final name in ['settings', 'mood', 'sessions', 'some_future_doc']) {
      expect(again.doc(name), {'name': name}, reason: name);
    }
    expect(again.doc('half'), isNull, reason: 'a half-written file is ignored');
    expect(again.doc('corrupt'), isNull, reason: 'a corrupt file starts fresh');
  });

  // Break it on purpose #4 (PREMIUM_AUDIT): a full phone.
  test('a save that fails (a full phone) neither crashes nor stops the saves after it', () async {
    final dir = Directory.systemTemp.createTempSync('store_full');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = await JsonStore.open(dir);
    // The phone won't take the file (its temporary copy can't be written).
    final blocker = Directory('${dir.path}/notes.json.tmp')..createSync();
    unawaited(store.saveDoc('notes', {'v': 1})); // nobody waits: no uncaught error
    final waited = store.saveDoc('notes', {'v': 2});
    await expectLater(waited, throwsA(isA<FileSystemException>()), reason: 'one who waits hears of it');
    await store.flush();
    expect(store.doc('notes'), {'v': 2}, reason: 'kept on the phone’s memory meanwhile');

    blocker.deleteSync();
    await store.saveDoc('notes', {'v': 3});
    expect(jsonDecode(File('${dir.path}/notes.json').readAsStringSync()), {'v': 3});
    expect((await JsonStore.open(dir)).doc('notes'), {'v': 3});
  });
}
