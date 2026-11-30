import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../services/error_reporter.dart';
import 'api_client.dart';
import 'store_provider.dart';

/// What felt wrong about how a reel was cut.
enum CutProblem {
  midThought('cut mid-thought'),
  tooLong('too long'),
  tooShort('too short'),
  emphasis('wrong emphasis');

  const CutProblem(this.english);

  /// As it's sent to us (in English, whatever the app's language).
  final String english;

  String get label => switch (this) {
    CutProblem.midThought => tr('Cut mid-thought'),
    CutProblem.tooLong => tr('Too long'),
    CutProblem.tooShort => tr('Too short'),
    CutProblem.emphasis => tr('Wrong emphasis'),
  };
}

/// "This cut feels wrong": a reel, as it was cut, and what felt wrong.
class CutReport {
  const CutReport({
    required this.bookId,
    required this.bookTitle,
    required this.chapter,
    required this.startSid,
    required this.endSid,
    required this.source,
    required this.length,
    required this.at,
    this.problem,
    this.text = '',
    this.sent = false,
  });

  final String bookId;
  final String bookTitle;

  /// The chapter (from 1, as readers count).
  final int chapter;
  final String startSid;
  final String endSid;

  /// Who cut it: "rules" (the phone) or "ai".
  final String source;

  /// The card length it was cut for.
  final String length;
  final DateTime at;
  final CutProblem? problem;

  /// The reel's words: only for a public-domain book (anyone's to read).
  final String text;
  final bool sent;

  /// How it reads to us: what felt wrong, where, and how it was cut.
  String get message {
    final lines = [
      'Cut report: ${problem?.english ?? 'no reason given'}',
      'Book: $bookTitle · chapter $chapter',
      'Reel: $startSid – $endSid · cut by ${source == 'ai' ? 'AI' : 'the phone'} · $length cards',
      if (text.isNotEmpty) 'Text: “${text.length > 600 ? '${text.substring(0, 599)}…' : text}”',
    ];
    return lines.join('\n');
  }

  CutReport sentNow() => CutReport(
    bookId: bookId,
    bookTitle: bookTitle,
    chapter: chapter,
    startSid: startSid,
    endSid: endSid,
    source: source,
    length: length,
    at: at,
    problem: problem,
    text: text,
    sent: true,
  );

  Map<String, dynamic> toJson() => {
    'book': bookId,
    'title': bookTitle,
    'ch': chapter,
    'start': startSid,
    'end': endSid,
    'source': source,
    'length': length,
    'at': at.toIso8601String(),
    if (problem != null) 'problem': problem!.name,
    if (text.isNotEmpty) 'text': text,
    if (sent) 'sent': true,
  };

  factory CutReport.fromJson(Map<String, dynamic> j) => CutReport(
    bookId: j['book'] as String? ?? '',
    bookTitle: j['title'] as String? ?? '',
    chapter: (j['ch'] as num?)?.toInt() ?? 0,
    startSid: j['start'] as String? ?? '',
    endSid: j['end'] as String? ?? '',
    source: j['source'] as String? ?? 'rules',
    length: j['length'] as String? ?? '',
    at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
    problem: CutProblem.values.where((p) => p.name == j['problem']).firstOrNull,
    text: j['text'] as String? ?? '',
    sent: j['sent'] as bool? ?? false,
  );
}

/// Cut reports, kept on the phone (the last [kept]) and sent to us with the
/// next sync. Without a server they wait for Settings → Send feedback.
class CutReportsNotifier extends Notifier<List<CutReport>> {
  static const kept = 50;

  @override
  List<CutReport> build() {
    final items = (ref.read(storeProvider).doc('cut_reports')?['items'] as List?) ?? const [];
    return [for (final i in items) CutReport.fromJson((i as Map).cast<String, dynamic>())];
  }

  void _save(List<CutReport> next) {
    state = next.length > kept ? next.sublist(next.length - kept) : next;
    ref.read(storeProvider).saveDoc('cut_reports', {
      'items': [for (final r in state) r.toJson()],
    });
  }

  List<CutReport> get unsent => [
    for (final r in state)
      if (!r.sent) r,
  ];

  /// Keeps [report], and sends it (and any still waiting) when it can.
  void add(CutReport report) {
    _save([...state, report]);
    unawaited(flush().catchError((Object _) => 0));
  }

  Future<int>? _flushing;

  /// Sends the reports not sent yet (one pass at a time, so none goes
  /// twice); returns how many went.
  Future<int> flush() => _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<int> _flush() async {
    final api = ref.read(apiProvider);
    if (!api.enabled) return 0;
    var sentCount = 0;
    // Until none wait (one added meanwhile goes in the same pass).
    for (var r = unsent.firstOrNull; r != null; r = unsent.firstOrNull) {
      await api.sendFeedback(kind: 'cut', message: r.message, version: ErrorReporter.version);
      sentCount++;
      final sent = r;
      _save([for (final x in state) identical(x, sent) ? x.sentNow() : x]);
    }
    return sentCount;
  }

  /// Marks the waiting reports as sent another way (with feedback shared
  /// from the phone, without a server).
  void markAllSent() => _save([for (final r in state) r.sent ? r : r.sentNow()]);
}

final cutReportsProvider = NotifierProvider<CutReportsNotifier, List<CutReport>>(CutReportsNotifier.new);
