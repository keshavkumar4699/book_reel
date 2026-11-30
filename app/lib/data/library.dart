import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/book.dart';
import '../core/parsing/epub_parser.dart';
import '../core/parsing/pdf_extractor.dart';
import '../core/text/voice_classifier.dart';
import 'store_provider.dart';

const starterBookAsset = 'assets/books/alice.epub';

class LibraryNotifier extends Notifier<List<BookMeta>> {
  @override
  List<BookMeta> build() {
    final json = ref.read(storeProvider).doc('library');
    final books = ((json?['books'] as List?) ?? const [])
        .map((e) => BookMeta.fromJson(e as Map<String, dynamic>))
        .toList();
    return _sorted(books);
  }

  List<BookMeta> _sorted(List<BookMeta> books) => [...books]
    ..sort((a, b) => (b.lastReadAt ?? b.addedAt).compareTo(a.lastReadAt ?? a.addedAt));

  /// The starter book was added once (so a reader who removes it doesn't
  /// get it back unasked).
  bool get _starterImported => ref.read(storeProvider).doc('library')?['starterImported'] == true;

  void _set(List<BookMeta> books) {
    state = _sorted(books);
    ref.read(storeProvider).saveDoc('library', {
      'books': state.map((b) => b.toJson()).toList(),
      if (_starterImported) 'starterImported': true,
    });
  }

  BookMeta? byId(String id) => state.where((b) => b.id == id).firstOrNull;

  /// The most recently read unfinished book, for "Continue reading".
  BookMeta? get current =>
      state.where((b) => b.finishedAt == null && b.lastReadAt != null).firstOrNull ??
      state.where((b) => b.finishedAt == null).firstOrNull;

  /// Imports the bundled public-domain starter book on first launch, once:
  /// a library that already has books (an older install, whose flag an
  /// earlier version could lose) counts as having had it.
  Future<BookMeta?> ensureStarterBook() async {
    if (_starterImported) return null;
    if (state.isNotEmpty) {
      await ref.read(storeProvider).saveDoc('library', {'books': state.map((b) => b.toJson()).toList(), 'starterImported': true});
      return null;
    }
    return addStarterBook();
  }

  /// The bundled public-domain classic, added now (Library → Add a free
  /// classic); the one already there if it is.
  Future<BookMeta> addStarterBook() async {
    final data = await rootBundle.load(starterBookAsset);
    final meta = await importBytes(data.buffer.asUint8List(), 'alice.epub');
    await ref.read(storeProvider).saveDoc('library', {'books': state.map((b) => b.toJson()).toList(), 'starterImported': true});
    return meta;
  }

  /// Imports an EPUB or text PDF. Returns the existing entry for duplicates.
  Future<BookMeta> importBytes(Uint8List bytes, String fileName) async {
    final store = ref.read(storeProvider);
    final id = sha256.convert(bytes).toString();
    final existing = byId(id);
    if (existing != null) return existing;

    final lower = fileName.toLowerCase();
    BookContent content;
    BookFormat format;
    var publicDomain = false;
    String? coverPath;
    var subjects = const <String>[];
    var description = '';
    if (lower.endsWith('.epub')) {
      format = BookFormat.epub;
      final parsed = await compute(_parseEpub, bytes);
      content = parsed.content;
      publicDomain = parsed.isPublicDomain;
      subjects = parsed.subjects;
      description = parsed.description;
      if (parsed.coverBytes != null) {
        final name = '$id.cover.${parsed.coverExtension ?? 'jpg'}';
        await store.writeBytes(name, parsed.coverBytes!);
        coverPath = store.blobPath(name);
      }
    } else if (lower.endsWith('.pdf')) {
      format = BookFormat.pdf;
      final path = store.blobPath('$id.pdf');
      await File(path).writeAsBytes(bytes, flush: true);
      content = await const PdfExtractor().extract(path, fallbackTitle: _titleFromFileName(fileName));
    } else {
      throw ParseException('Cloro supports EPUB and PDF files.', ParseProblem.notBook);
    }

    await store.writeBlob('$id.content.json', await compute(_encode, content));
    // First guess at the book's fonts; the AI refines it on paid tiers.
    final voice = classifyVoice(
      title: content.title,
      author: content.author,
      subjects: subjects,
      description: description,
      sample: voiceSample(content),
    ).voice;
    final meta = BookMeta(
      id: id,
      title: content.title,
      author: content.author,
      format: format,
      addedAt: DateTime.now(),
      wordCount: content.wordCount,
      chapterCount: content.chapters.length,
      isPublicDomain: publicDomain,
      coverPath: coverPath,
      subjects: subjects,
      voice: voice.name,
      voiceSource: 'rules',
      // Kept from the start: only books from before words were kept get an estimate.
      wordsRead: 0,
    );
    _set([...state, meta]);
    return meta;
  }

  /// Stores the book's typographic voice ("rules" or "ai").
  void setVoice(String bookId, String voice, String source) {
    final b = byId(bookId);
    if (b == null || (b.voice == voice && b.voiceSource == source)) return;
    _set([for (final x in state) x.id == bookId ? x.copyWith(voice: voice, voiceSource: source) : x]);
  }

  void updatePosition(String bookId, {required String sid, int offset = 0, required double progress, DateTime? at}) {
    final b = byId(bookId);
    if (b == null) return;
    _set([
      for (final x in state)
        x.id == bookId
            ? x.copyWith(positionSid: sid, positionOffset: offset, progress: progress, lastReadAt: at ?? DateTime.now())
            : x,
    ]);
  }

  /// Adds [words] really read in a book. A book opened before words were
  /// kept starts from [before] (an estimate from where its reader got to).
  void addWordsRead(String bookId, int words, {int before = 0}) {
    final b = byId(bookId);
    if (b == null || words <= 0) return;
    _set([for (final x in state) x.id == bookId ? x.copyWith(wordsRead: (x.wordsRead ?? before) + words) : x]);
  }

  /// Marks a book finished; returns true the first time.
  bool markFinished(String bookId) {
    final b = byId(bookId);
    if (b == null || b.finishedAt != null) return false;
    _set([for (final x in state) x.id == bookId ? x.copyWith(finishedAt: DateTime.now(), progress: 1) : x]);
    return true;
  }

  Future<void> remove(String bookId) async {
    takeOut(bookId);
    await forget(bookId);
  }

  /// Takes a book off the shelf but keeps its files, for an Undo; returns it.
  BookMeta? takeOut(String bookId) {
    final book = byId(bookId);
    if (book != null) _set(state.where((b) => b.id != bookId).toList());
    return book;
  }

  /// Puts back a book taken out a moment ago, as it was.
  void putBack(BookMeta book) {
    if (byId(book.id) == null) _set([...state, book]);
  }

  /// Deletes the files of a book that's no longer on the shelf.
  Future<void> forget(String bookId) async {
    if (byId(bookId) != null) return;
    await ref.read(storeProvider).deleteBlobsWithPrefix(bookId);
  }
}

ParsedBook _parseEpub(Uint8List bytes) => const EpubParser().parse(bytes);

String _encode(BookContent c) => jsonEncode(c.toJson());

BookContent _decode(String s) => BookContent.fromJson(jsonDecode(s) as Map<String, dynamic>);

String _titleFromFileName(String name) {
  final base = name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_\-]+'), ' ').trim();
  return base.isEmpty ? 'Untitled' : base[0].toUpperCase() + base.substring(1);
}

final libraryProvider = NotifierProvider<LibraryNotifier, List<BookMeta>>(LibraryNotifier.new);

final bookContentProvider = FutureProvider.family<BookContent, String>((ref, bookId) async {
  final raw = await ref.read(storeProvider).readBlob('$bookId.content.json');
  if (raw == null) throw StateError('Book content missing for $bookId');
  return compute(_decode, raw);
});

/// Words before [sid] divided by total words.
double progressAt(BookContent book, String sid) {
  final target = parseSid(sid);
  if (target == null || book.wordCount == 0) return 0;
  var before = 0;
  for (final c in book.chapters) {
    if (c.index < target.chapter) {
      before += c.wordCount;
      continue;
    }
    if (c.index > target.chapter) break;
    for (final s in c.sentences) {
      if (s.id == sid) return before / book.wordCount;
      before += s.wordCount;
    }
  }
  return (before / book.wordCount).clamp(0, 1).toDouble();
}
