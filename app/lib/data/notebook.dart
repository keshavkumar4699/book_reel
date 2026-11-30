import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/book.dart';
import 'store_provider.dart';

/// Highlight tints (UX_DESIGN.md §6.2): amber, green, blue, pink.
const highlightColorCount = 4;

/// A highlighted stretch of a book: from a character in one sentence to a
/// character in the same or a later sentence. Without [start], [end] and
/// [endSid] it covers the whole sentence [sid] (older highlights).
class Highlight {
  const Highlight({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.sid,
    required this.text,
    required this.createdAt,
    this.color = 0,
    this.note,
    this.endSid,
    this.start,
    this.end,
  });

  final String id;
  final String bookId;
  final String bookTitle;

  /// First sentence.
  final String sid;

  /// The exact highlighted words.
  final String text;
  final int color;
  final String? note;
  final DateTime createdAt;

  /// Last sentence, when the highlight runs over several (null: [sid]).
  final String? endSid;

  /// First highlighted character in [sid] (null: its first).
  final int? start;

  /// End, exclusive, in the last sentence (null: its last character).
  final int? end;

  String get lastSid => endSid ?? sid;

  /// The highlighted characters of sentence [s] (which has [length]
  /// characters), or null when the highlight does not touch it.
  ({int from, int to})? spanIn(String s, int length) {
    final after = compareSids(s, sid), before = compareSids(s, lastSid);
    if (after < 0 || before > 0) return null;
    final from = after == 0 ? (start ?? 0).clamp(0, length) : 0;
    final to = before == 0 ? (end ?? length).clamp(0, length) : length;
    return to > from ? (from: from, to: to) : null;
  }

  Highlight copyWith({int? color, String? note, String? text}) => Highlight(
        id: id,
        bookId: bookId,
        bookTitle: bookTitle,
        sid: sid,
        endSid: endSid,
        start: start,
        end: end,
        text: text ?? this.text,
        createdAt: createdAt,
        color: color ?? this.color,
        note: note ?? this.note,
      );

  /// The same highlight over a new range.
  Highlight withRange({required String sid, required String endSid, required int start, required int end, required String text}) =>
      Highlight(
        id: id,
        bookId: bookId,
        bookTitle: bookTitle,
        sid: sid,
        endSid: endSid == sid ? null : endSid,
        start: start,
        end: end,
        text: text,
        createdAt: createdAt,
        color: color,
        note: note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'book': bookId,
        'title': bookTitle,
        'sid': sid,
        'end_sid': ?endSid,
        'start': ?start,
        'end': ?end,
        'text': text,
        'color': color,
        'note': note,
        'at': createdAt.toIso8601String(),
      };

  factory Highlight.fromJson(Map<String, dynamic> j) => Highlight(
        id: j['id'] as String,
        bookId: j['book'] as String,
        bookTitle: j['title'] as String,
        sid: j['sid'] as String,
        endSid: j['end_sid'] as String?,
        start: j['start'] as int?,
        end: j['end'] as int?,
        text: j['text'] as String,
        color: (j['color'] as int?) ?? 0,
        note: j['note'] as String?,
        createdAt: DateTime.parse(j['at'] as String),
      );
}

class SavedCard {
  const SavedCard({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.author,
    required this.chapterTitle,
    required this.startSid,
    required this.text,
    required this.createdAt,
    this.collection = 'Saved',
  });

  final String id;
  final String bookId;
  final String bookTitle;
  final String author;
  final String chapterTitle;
  final String startSid;

  /// Full text snapshot so saved cards work offline and survive book deletion.
  final String text;
  final DateTime createdAt;
  final String collection;

  Map<String, dynamic> toJson() => {
        'id': id,
        'book': bookId,
        'title': bookTitle,
        'author': author,
        'chapter': chapterTitle,
        'sid': startSid,
        'text': text,
        'at': createdAt.toIso8601String(),
        'collection': collection,
      };

  factory SavedCard.fromJson(Map<String, dynamic> j) => SavedCard(
        id: j['id'] as String,
        bookId: j['book'] as String,
        bookTitle: j['title'] as String,
        author: (j['author'] as String?) ?? '',
        chapterTitle: (j['chapter'] as String?) ?? '',
        startSid: j['sid'] as String,
        text: j['text'] as String,
        createdAt: DateTime.parse(j['at'] as String),
        collection: (j['collection'] as String?) ?? 'Saved',
      );
}

/// A reel you liked, with its words, so the Profile can show it as a quote
/// (offline, and after the book is gone). A like from before words were kept
/// gets them the next time its book is opened.
class LikedQuote {
  const LikedQuote({
    required this.bookId,
    required this.sid,
    required this.bookTitle,
    required this.author,
    required this.chapterTitle,
    required this.text,
    this.likedAt,
  });

  final String bookId;

  /// The reel's first sentence (its anchor), as in [NotebookState.liked].
  final String sid;
  final String bookTitle;
  final String author;
  final String chapterTitle;

  /// The words on the reel, as they were shown.
  final String text;

  /// When it was liked; unknown for a like from before words were kept.
  final DateTime? likedAt;

  String get key => '$bookId|$sid';

  Map<String, dynamic> toJson() => {
        'book': bookId,
        'sid': sid,
        'title': bookTitle,
        'author': author,
        'chapter': chapterTitle,
        'text': text,
        if (likedAt != null) 'at': likedAt!.toIso8601String(),
      };

  /// Null for anything that isn't one (a like synced as just `true`).
  static LikedQuote? fromJson(Object? j) {
    if (j is! Map) return null;
    final book = j['book'], sid = j['sid'], text = j['text'];
    if (book is! String || sid is! String || text is! String) return null;
    return LikedQuote(
      bookId: book,
      sid: sid,
      bookTitle: (j['title'] as String?) ?? '',
      author: (j['author'] as String?) ?? '',
      chapterTitle: (j['chapter'] as String?) ?? '',
      text: text,
      likedAt: DateTime.tryParse((j['at'] as String?) ?? ''),
    );
  }
}

/// Leitner-style review intervals in days.
const reviewIntervals = [1, 3, 7, 16, 35, 90];

class WordEntry {
  const WordEntry({
    required this.word,
    required this.meaning,
    required this.sentence,
    required this.bookTitle,
    required this.addedAt,
    required this.dueAt,
    this.box = 0,
  });

  final String word;
  final String meaning;
  final String sentence;
  final String bookTitle;
  final DateTime addedAt;
  final DateTime dueAt;
  final int box;

  WordEntry reviewed({required bool remembered, required DateTime now}) {
    final nextBox = remembered ? (box + 1).clamp(0, reviewIntervals.length - 1) : 0;
    return WordEntry(
      word: word,
      meaning: meaning,
      sentence: sentence,
      bookTitle: bookTitle,
      addedAt: addedAt,
      dueAt: now.add(Duration(days: reviewIntervals[nextBox])),
      box: nextBox,
    );
  }

  Map<String, dynamic> toJson() => {
        'word': word,
        'meaning': meaning,
        'sentence': sentence,
        'title': bookTitle,
        'at': addedAt.toIso8601String(),
        'due': dueAt.toIso8601String(),
        'box': box,
      };

  factory WordEntry.fromJson(Map<String, dynamic> j) => WordEntry(
        word: j['word'] as String,
        meaning: j['meaning'] as String,
        sentence: (j['sentence'] as String?) ?? '',
        bookTitle: (j['title'] as String?) ?? '',
        addedAt: DateTime.parse(j['at'] as String),
        dueAt: DateTime.parse(j['due'] as String),
        box: (j['box'] as int?) ?? 0,
      );
}

class Reflection {
  const Reflection({
    required this.id,
    required this.bookTitle,
    required this.chapterTitle,
    required this.text,
    required this.createdAt,
    this.quote,
  });

  final String id;
  final String bookTitle;
  final String chapterTitle;
  final String text;
  final DateTime createdAt;

  /// The passage a note was written on (the reel's text), when there is one.
  final String? quote;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': bookTitle,
        'chapter': chapterTitle,
        'text': text,
        'at': createdAt.toIso8601String(),
        if (quote != null) 'quote': quote,
      };

  factory Reflection.fromJson(Map<String, dynamic> j) => Reflection(
        id: j['id'] as String,
        bookTitle: j['title'] as String,
        chapterTitle: (j['chapter'] as String?) ?? '',
        text: j['text'] as String,
        createdAt: DateTime.parse(j['at'] as String),
        quote: j['quote'] as String?,
      );
}

class NotebookState {
  const NotebookState({
    this.highlights = const [],
    this.saved = const [],
    this.words = const [],
    this.reflections = const [],
    this.liked = const {},
    this.likedQuotes = const {},
  });

  final List<Highlight> highlights;
  final List<SavedCard> saved;
  final List<WordEntry> words;
  final List<Reflection> reflections;

  /// Liked card start sIDs, keyed `bookId|sid` (double-tap).
  final Set<String> liked;

  /// The words of liked reels, by the same key (see [LikedQuote]).
  final Map<String, LikedQuote> likedQuotes;

  /// Liked reels with their words, the newest first (likes from before
  /// words were kept, and so when, last).
  List<LikedQuote> get likedNewestFirst {
    final quotes = [for (final k in liked) ?likedQuotes[k]];
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    // A stable sort: likes liked at the same (or an unknown) time keep their order.
    mergeSort(quotes, compare: (a, b) => (b.likedAt ?? epoch).compareTo(a.likedAt ?? epoch));
    return quotes;
  }

  NotebookState copyWith({
    List<Highlight>? highlights,
    List<SavedCard>? saved,
    List<WordEntry>? words,
    List<Reflection>? reflections,
    Set<String>? liked,
    Map<String, LikedQuote>? likedQuotes,
  }) =>
      NotebookState(
        highlights: highlights ?? this.highlights,
        saved: saved ?? this.saved,
        words: words ?? this.words,
        reflections: reflections ?? this.reflections,
        liked: liked ?? this.liked,
        likedQuotes: likedQuotes ?? this.likedQuotes,
      );

  Map<String, dynamic> toJson() => {
        'highlights': highlights.map((e) => e.toJson()).toList(),
        'saved': saved.map((e) => e.toJson()).toList(),
        'words': words.map((e) => e.toJson()).toList(),
        'reflections': reflections.map((e) => e.toJson()).toList(),
        'liked': liked.toList(),
        'likedQuotes': [for (final k in liked) ?likedQuotes[k]?.toJson()],
      };

  factory NotebookState.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const []).map((e) => f(e as Map<String, dynamic>)).toList();
    return NotebookState(
      highlights: list('highlights', Highlight.fromJson),
      saved: list('saved', SavedCard.fromJson),
      words: list('words', WordEntry.fromJson),
      reflections: list('reflections', Reflection.fromJson),
      liked: ((j['liked'] as List?) ?? const []).cast<String>().toSet(),
      likedQuotes: {
        for (final q in ((j['likedQuotes'] as List?) ?? const []).map(LikedQuote.fromJson).nonNulls) q.key: q,
      },
    );
  }

  bool isSaved(String bookId, String startSid) => saved.any((s) => s.bookId == bookId && s.startSid == startSid);

  /// Highlights that touch sentence [sid].
  List<Highlight> highlightsIn(String bookId, String sid) => [
        for (final h in highlights)
          if (h.bookId == bookId && compareSids(sid, h.sid) >= 0 && compareSids(sid, h.lastSid) <= 0) h,
      ];

  Highlight? highlightFor(String bookId, String sid) => highlightsIn(bookId, sid).firstOrNull;

  bool hasWord(String word) => words.any((w) => w.word.toLowerCase() == word.toLowerCase());

  List<WordEntry> dueWords(DateTime now) => words.where((w) => !w.dueAt.isAfter(now)).toList();
}

String _id() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

class NotebookNotifier extends Notifier<NotebookState> {
  @override
  NotebookState build() {
    final json = ref.read(storeProvider).doc('notebook');
    return json == null ? const NotebookState() : NotebookState.fromJson(json);
  }

  void _set(NotebookState next) {
    state = next;
    ref.read(storeProvider).saveDoc('notebook', next.toJson());
  }

  /// Toggles a highlight on a sentence; returns the new highlight or null when removed.
  Highlight? toggleHighlight({
    required String bookId,
    required String bookTitle,
    required String sid,
    required String text,
    int color = 0,
  }) {
    final existing = state.highlightFor(bookId, sid);
    if (existing != null) {
      _set(state.copyWith(highlights: state.highlights.where((h) => h.id != existing.id).toList()));
      return null;
    }
    final h = Highlight(
        id: _id(), bookId: bookId, bookTitle: bookTitle, sid: sid, text: text, color: color, createdAt: DateTime.now());
    _set(state.copyWith(highlights: [h, ...state.highlights]));
    return h;
  }

  /// A new highlight over sentence [sid] (the whole sentence, or a range).
  Highlight addHighlight({
    required String bookId,
    required String bookTitle,
    required String sid,
    required String text,
    String? endSid,
    int? start,
    int? end,
    int color = 0,
  }) {
    final h = Highlight(
      id: _id(),
      bookId: bookId,
      bookTitle: bookTitle,
      sid: sid,
      endSid: endSid == sid ? null : endSid,
      start: start,
      end: end,
      text: text,
      color: color,
      createdAt: DateTime.now(),
    );
    _set(state.copyWith(highlights: [h, ...state.highlights]));
    return h;
  }

  /// Saves [h] (after its range was adjusted), replacing the highlights it
  /// was merged with ([absorbed]).
  void saveHighlight(Highlight h, {Set<String> absorbed = const {}}) {
    final rest = [for (final x in state.highlights) if (!absorbed.contains(x.id) || x.id == h.id) x];
    final known = rest.any((x) => x.id == h.id);
    _set(state.copyWith(highlights: known ? [for (final x in rest) x.id == h.id ? h : x] : [h, ...rest]));
  }

  void updateHighlight(Highlight h) =>
      _set(state.copyWith(highlights: [for (final x in state.highlights) x.id == h.id ? h : x]));

  /// Takes highlight [id] out; returns it and where it was (for Undo).
  (Highlight, int)? removeHighlight(String id) {
    final at = state.highlights.indexWhere((h) => h.id == id);
    if (at < 0) return null;
    final h = state.highlights[at];
    _set(state.copyWith(highlights: [...state.highlights]..removeAt(at)));
    return (h, at);
  }

  /// Puts back a highlight removed a moment ago, where it was.
  void restoreHighlight(Highlight h, int at) {
    if (state.highlights.any((x) => x.id == h.id)) return;
    _set(state.copyWith(highlights: _insert(state.highlights, h, at)));
  }

  static List<T> _insert<T>(List<T> list, T item, int at) => [...list]..insert(at.clamp(0, list.length), item);

  /// Toggles a saved card; returns true when the card is now saved.
  bool toggleSaved(SavedCard card) {
    if (state.isSaved(card.bookId, card.startSid)) {
      _set(state.copyWith(
          saved: state.saved.where((s) => !(s.bookId == card.bookId && s.startSid == card.startSid)).toList()));
      return false;
    }
    _set(state.copyWith(saved: [card, ...state.saved]));
    return true;
  }

  /// Takes saved reel [id] out; returns it and where it was (for Undo).
  (SavedCard, int)? removeSaved(String id) {
    final at = state.saved.indexWhere((s) => s.id == id);
    if (at < 0) return null;
    final card = state.saved[at];
    _set(state.copyWith(saved: [...state.saved]..removeAt(at)));
    return (card, at);
  }

  /// Puts back a saved reel removed a moment ago, where it was.
  void restoreSaved(SavedCard card, int at) {
    if (state.isSaved(card.bookId, card.startSid)) return;
    _set(state.copyWith(saved: _insert(state.saved, card, at)));
  }

  /// Toggles a like; returns true when liked. [quote] keeps the reel's
  /// words, for the Profile's liked quotes.
  bool toggleLike(String bookId, String sid, {LikedQuote? Function()? quote}) {
    final key = '$bookId|$sid';
    final liked = {...state.liked};
    final added = liked.add(key);
    final quotes = {...state.likedQuotes};
    if (added) {
      if (quote?.call() case final q?) quotes[key] = q;
    } else {
      liked.remove(key);
      quotes.remove(key);
    }
    _set(state.copyWith(liked: liked, likedQuotes: quotes));
    return added;
  }

  void like(String bookId, String sid, {LikedQuote? quote}) {
    final key = '$bookId|$sid';
    if (state.liked.contains(key)) return;
    _set(state.copyWith(
      liked: {...state.liked, key},
      likedQuotes: quote == null ? null : {...state.likedQuotes, key: quote},
    ));
  }

  /// Words for likes that were kept without them (see [LikedQuote]).
  void keepLikedWords(Iterable<LikedQuote> quotes) {
    final add = {
      for (final q in quotes)
        if (state.liked.contains(q.key) && !state.likedQuotes.containsKey(q.key)) q.key: q,
    };
    if (add.isEmpty) return;
    _set(state.copyWith(likedQuotes: {...state.likedQuotes, ...add}));
  }

  void addWord({required String word, required String meaning, required String sentence, required String bookTitle}) {
    if (state.hasWord(word)) return;
    final now = DateTime.now();
    _set(state.copyWith(words: [
      WordEntry(
          word: word,
          meaning: meaning,
          sentence: sentence,
          bookTitle: bookTitle,
          addedAt: now,
          dueAt: now.add(const Duration(days: 1))),
      ...state.words,
    ]));
  }

  void reviewWord(String word, {required bool remembered}) {
    final now = DateTime.now();
    _set(state.copyWith(words: [
      for (final w in state.words)
        w.word == word ? w.reviewed(remembered: remembered, now: now) : w,
    ]));
  }

  /// Takes [word] off the list; returns it and where it was (for Undo).
  (WordEntry, int)? removeWord(String word) {
    final at = state.words.indexWhere((w) => w.word == word);
    if (at < 0) return null;
    final entry = state.words[at];
    _set(state.copyWith(words: [...state.words]..removeAt(at)));
    return (entry, at);
  }

  /// Puts back a word removed a moment ago, where it was (with its reviews).
  void restoreWord(WordEntry entry, int at) {
    if (state.words.any((w) => w.word == entry.word)) return;
    _set(state.copyWith(words: _insert(state.words, entry, at)));
  }

  /// Saves a reflection (end of a chapter) or a note on a reel ([quote]).
  void addReflection({required String bookTitle, required String chapterTitle, required String text, String? quote}) {
    if (text.trim().isEmpty) return;
    _set(state.copyWith(reflections: [
      Reflection(
          id: _id(), bookTitle: bookTitle, chapterTitle: chapterTitle, text: text.trim(), createdAt: DateTime.now(), quote: quote),
      ...state.reflections,
    ]));
  }

  /// A reflection rewritten; an empty text leaves it as it was.
  void editReflection(String id, String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    _set(state.copyWith(reflections: [
      for (final r in state.reflections)
        r.id == id ? Reflection(id: r.id, bookTitle: r.bookTitle, chapterTitle: r.chapterTitle, text: t, createdAt: r.createdAt, quote: r.quote) : r,
    ]));
  }

  /// Takes reflection [id] out; returns it and where it was (for Undo).
  (Reflection, int)? removeReflection(String id) {
    final at = state.reflections.indexWhere((r) => r.id == id);
    if (at < 0) return null;
    final r = state.reflections[at];
    _set(state.copyWith(reflections: [...state.reflections]..removeAt(at)));
    return (r, at);
  }

  /// Puts back a reflection removed a moment ago, where it was.
  void restoreReflection(Reflection r, int at) {
    if (state.reflections.any((x) => x.id == r.id)) return;
    _set(state.copyWith(reflections: _insert(state.reflections, r, at)));
  }

  String newId() => _id();

  /// Replaces the whole notebook (used when applying changes pulled from sync).
  void replace(NotebookState next) => _set(next);
}

final notebookProvider = NotifierProvider<NotebookNotifier, NotebookState>(NotebookNotifier.new);

/// Exports the notebook to Markdown (DESIGN.md §2.7).
String notebookToMarkdown(NotebookState n) {
  final b = StringBuffer('# My Cloro notebook\n');
  final byBook = <String, List<Highlight>>{};
  for (final h in n.highlights) {
    byBook.putIfAbsent(h.bookTitle, () => []).add(h);
  }
  if (byBook.isNotEmpty) b.writeln('\n## Highlights');
  for (final e in byBook.entries) {
    b.writeln('\n### ${e.key}\n');
    for (final h in e.value) {
      b.writeln('> ${h.text}');
      if (h.note != null && h.note!.isNotEmpty) b.writeln('\n${h.note}');
      b.writeln();
    }
  }
  if (n.saved.isNotEmpty) {
    b.writeln('\n## Saved cards\n');
    for (final s in n.saved) {
      b.writeln('> ${s.text}\n>\n> — ${s.bookTitle}, ${s.chapterTitle}\n');
    }
  }
  if (n.reflections.isNotEmpty) {
    b.writeln('\n## Reflections\n');
    for (final r in n.reflections) {
      b.writeln('- **${r.bookTitle} · ${r.chapterTitle}:** ${r.text}');
    }
  }
  if (n.words.isNotEmpty) {
    b.writeln('\n## Words\n');
    for (final w in n.words) {
      b.writeln('- **${w.word}**: ${w.meaning}');
    }
  }
  return b.toString();
}
