import 'dart:math' as math;
import 'dart:ui' show Size;

import '../models/book.dart';
import '../models/reel_card.dart';
import '../segmentation/rule_segmenter.dart' show CardLength;

/// One display line of a card in the lyric-style layout: a phrase of the
/// author's text. Every line of a reel has the same size; [level] > 1 marks
/// emphasis (brighter colour, heavier weight). Hero lines get a spotlight reel
/// of their own (feed_builder.dart), so big and small type never mix.
class LyricPiece {
  const LyricPiece({
    required this.text,
    required this.sid,
    required this.level,
    required this.start,
    required this.end,
    required this.blockType,
    this.newBlock = false,
  });

  final String text;
  final String sid;
  final int level;

  /// Character range of [text] within its sentence.
  final int start;
  final int end;
  final BlockType blockType;

  /// First piece of a new paragraph (gets a larger gap above).
  final bool newBlock;

  LyricPiece copyWith({String? text, int? level, int? end}) => LyricPiece(
        text: text ?? this.text,
        sid: sid,
        level: level ?? this.level,
        start: start,
        end: end ?? this.end,
        blockType: blockType,
        newBlock: newBlock,
      );
}

typedef LyricSentence = ({String sid, String text, int block, BlockType type});

final RegExp _word = RegExp(r"[\p{L}\p{N}][\p{L}\p{N}'’\-]*", unicode: true);
final RegExp _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);
int _words(String s) => _word.allMatches(s).length;

/// Closing punctuation that belongs to the end of the previous line.
final RegExp _leadingClose = RegExp(r'''^(?:[,.;:!?)\]}”’»…]+|['"](?=\s|$))+''');

/// Opening punctuation that belongs to the start of the next line.
final RegExp _trailingOpen = RegExp(r'[(\[{“‘«]+$');

/// Clause boundaries inside plain text: after , ; : or around dashes
/// (spaced, or unspaced between words: "simply—never", "is--be").
final RegExp _clauseBreak = RegExp(
  r'(?<=[,;:])\s+|\s+(?=[—–]\s)|(?<=\s[—–])\s+|(?<=[\p{L}"\x27’”!?](?:[—–]|--))(?=["\x27‘“\p{L}])',
  unicode: true,
);

/// Splits a card into display lines: AI [emphasis] phrases become their own
/// lines, the rest is split at clause boundaries (phrase-per-line reading).
/// Without AI direction, the card's key sentence is emphasised (free tier).
List<LyricPiece> buildLyricPieces(
  List<LyricSentence> sentences, {
  List<Emphasis> emphasis = const [],
  Set<String> keySids = const {},
  bool aiDirected = false,
}) {
  final pieces = <LyricPiece>[];
  int? previousBlock;
  for (final s in sentences) {
    final text = s.text;
    // 1. Locate emphasis spans in this sentence.
    final spans = <(int, int, int)>[];
    for (final e in emphasis.where((e) => e.sid == s.sid)) {
      var at = text.indexOf(e.text);
      if (at < 0) at = text.toLowerCase().indexOf(e.text.toLowerCase());
      if (at < 0) continue;
      final end = at + e.text.length;
      if (spans.any((x) => at < x.$2 && end > x.$1)) continue;
      spans.add((at, end, e.level.clamp(2, 3)));
    }
    spans.sort((a, b) => a.$1.compareTo(b.$1));

    // 2. Segments: emphasis spans and the plain text between them.
    final segments = <(int, int, int)>[];
    var cursor = 0;
    for (final sp in spans) {
      if (sp.$1 > cursor) segments.add((cursor, sp.$1, 1));
      segments.add(sp);
      cursor = sp.$2;
    }
    if (cursor < text.length) segments.add((cursor, text.length, 1));

    // 3. Plain segments split at clause boundaries (long ones only).
    final ranges = <(int, int, int)>[];
    for (final seg in segments) {
      if (seg.$3 > 1 || _words(text.substring(seg.$1, seg.$2)) <= 8) {
        ranges.add(seg);
        continue;
      }
      var from = seg.$1;
      for (final m in _clauseBreak.allMatches(text.substring(seg.$1, seg.$2))) {
        final cut = seg.$1 + m.start;
        if (_words(text.substring(from, cut)) >= 3 && _words(text.substring(seg.$1 + m.end, seg.$2)) >= 3) {
          ranges.add((from, cut, 1));
          from = seg.$1 + m.end;
        }
      }
      ranges.add((from, seg.$2, 1));
    }

    // 4. Trim, attach punctuation-only fragments, merge tiny plain fragments.
    final local = <LyricPiece>[];
    for (final r in ranges) {
      var a = r.$1, b = r.$2;
      while (a < b && text[a].trim().isEmpty) {
        a++;
      }
      while (b > a && text[b - 1].trim().isEmpty) {
        b--;
      }
      if (a >= b) continue;
      // Keep closing punctuation with the previous line ("…stupid)," not "), whether").
      final close = _leadingClose.firstMatch(text.substring(a, b));
      if (close != null && local.isNotEmpty && local.last.end <= a) {
        final last = local.removeLast();
        final to = a + close.end;
        local.add(last.copyWith(end: to, text: text.substring(last.start, to)));
        a = to;
        while (a < b && text[a].trim().isEmpty) {
          a++;
        }
        if (a >= b) continue;
      }
      final piece = text.substring(a, b);
      if (!_letter.hasMatch(piece) && local.isNotEmpty) {
        final last = local.removeLast();
        local.add(last.copyWith(end: b, text: text.substring(last.start, b)));
        continue;
      }
      local.add(LyricPiece(text: piece, sid: s.sid, level: r.$3, start: a, end: b, blockType: s.type));
    }
    // Move opening punctuation at a line's end to the next line ("(as" not "(" + "as").
    for (var i = 0; i + 1 < local.length; i++) {
      final open = _trailingOpen.firstMatch(local[i].text);
      if (open == null || open.start == 0) continue;
      final cut = local[i].start + open.start;
      var head = cut;
      while (head > local[i].start && text[head - 1].trim().isEmpty) {
        head--;
      }
      local[i] = local[i].copyWith(end: head, text: text.substring(local[i].start, head));
      final next = local[i + 1];
      local[i + 1] = LyricPiece(
        text: text.substring(cut, next.end),
        sid: next.sid,
        level: next.level,
        start: cut,
        end: next.end,
        blockType: next.blockType,
        newBlock: next.newBlock,
      );
    }
    for (var i = 0; i < local.length; i++) {
      final p = local[i];
      if (p.level > 1 || _words(p.text) >= 2 || local.length == 1) continue;
      final j = i > 0 && local[i - 1].level == 1 ? i - 1 : (i + 1 < local.length && local[i + 1].level == 1 ? i + 1 : -1);
      if (j < 0) continue;
      final lo = j < i ? local[j] : p;
      final hi = j < i ? p : local[j];
      local[j < i ? j : i] = lo.copyWith(end: hi.end, text: text.substring(lo.start, hi.end));
      local.removeAt(j < i ? i : i + 1);
      i--;
    }
    for (var i = 0; i < local.length; i++) {
      final first = i == 0 && previousBlock != null && previousBlock != s.block;
      pieces.add(LyricPiece(
        text: local[i].text,
        sid: local[i].sid,
        level: local[i].level,
        start: local[i].start,
        end: local[i].end,
        blockType: local[i].blockType,
        newBlock: first,
      ));
    }
    previousBlock = s.block;
  }
  // The AI may deliberately leave a plain card plain; only rule cards get heuristics.
  return emphasis.isEmpty && !aiDirected ? _heuristicLevels(pieces, sentences, keySids) : pieces;
}

/// Words that make a short line worth stressing.
const _stressCues = [
  'never', 'always', 'nothing', 'everything', 'forever', 'impossible', 'must', 'only', 'truth', 'secret',
  'remember', 'suddenly', 'at last', 'the best', 'the worst', 'the key', 'the point', 'in short',
  'what matters', 'the end', 'no one', 'nobody', 'everyone', 'love', 'fear',
];
final _stressCueRe = RegExp('\\b(${_stressCues.map(RegExp.escape).join('|')})\\b', caseSensitive: false);
final _exclaims = RegExp(r'!\s*[’”"\x27)]*\s*$');
final _asks = RegExp(r'\?\s*[’”"\x27)]*\s*$');

/// How much a line of a reel asks to be stressed, on the phone (no AI): an
/// exclamation, a question, a strong word ("never", "the secret"…), the
/// card's key sentence, a sentence that is a paragraph of its own, a spoken
/// line. 0 for a line that isn't a whole short sentence (or one that ends
/// its sentence with "!" or "?"): a stressed fragment reads oddly.
double stressScore(String line, {required bool wholeSentence, bool key = false, bool alone = false, bool spoken = false}) {
  final t = line.trim();
  final words = _words(t);
  final exclaims = _exclaims.hasMatch(t), asks = _asks.hasMatch(t);
  final eligible = (wholeSentence && words <= 12) || ((exclaims || asks) && words <= 10);
  if (!eligible || words < 2) return 0;
  var score = 0.0;
  if (exclaims) score += 1.4;
  if (asks) score += 0.5;
  if (_stressCueRe.hasMatch(t)) score += 1.0;
  if (key) score += 0.8;
  if (alone && words <= 10) score += 0.6;
  if (spoken || RegExp(r'^[“"‘\x27]').hasMatch(t)) score += 0.3;
  if (words <= 6) score += 0.2;
  return score;
}

/// Free-tier art direction, on the phone: the line worth stressing on a
/// card, shown larger and bolder (text_card.dart). The best-scoring line
/// ([stressScore] of 1 or more), and on a long card a second strong one
/// further on; [limitEmphasis] then keeps it to a minority of each reel.
List<LyricPiece> _heuristicLevels(List<LyricPiece> pieces, List<LyricSentence> sentences, Set<String> keySids) {
  if (pieces.length <= 1) return pieces;
  final byId = {for (final s in sentences) s.sid: s};
  final blockCount = <int, int>{};
  for (final s in sentences) {
    blockCount[s.block] = (blockCount[s.block] ?? 0) + 1;
  }
  final scores = [
    for (final p in pieces)
      if (p.blockType == BlockType.heading || byId[p.sid] == null)
        0.0
      else
        stressScore(
          p.text,
          wholeSentence: p.start == 0 && p.end >= byId[p.sid]!.text.trimRight().length,
          key: keySids.contains(p.sid),
          alone: blockCount[byId[p.sid]!.block] == 1,
          spoken: p.blockType == BlockType.dialogue,
        ),
  ];
  var best = -1;
  for (var i = 0; i < pieces.length; i++) {
    if (scores[i] >= 1.0 && (best < 0 || scores[i] > scores[best])) best = i;
  }
  if (best < 0) return pieces;
  var second = -1;
  if (pieces.length >= 6) {
    for (var i = 0; i < pieces.length; i++) {
      if (i == best || (i - best).abs() < 2 || scores[i] < 2.0) continue;
      if (second < 0 || scores[i] > scores[second]) second = i;
    }
  }
  return [for (var i = 0; i < pieces.length; i++) i == best || i == second ? pieces[i].copyWith(level: 2) : pieces[i]];
}

/// The display lines of [sentences] (a card, or one part of it) with the
/// card's art direction. The feed builder and the reel widget both use this,
/// so line ranges ([chunkPieces]) mean the same thing in both.
List<LyricPiece> piecesForCard(SegmentCard card, List<LyricSentence> sentences) => buildLyricPieces(
      sentences,
      emphasis: card.emphasis,
      keySids: card.keySids.toSet(),
      // Cards that went through AI art direction always carry a layout.
      aiDirected: card.layout != null,
    );

/// Emphasis only works as contrast: when more than 40 % of the words on a
/// reel would be emphasised, keep the first emphasised line if it is small
/// enough, otherwise none.
List<LyricPiece> limitEmphasis(List<LyricPiece> pieces) {
  final total = pieces.fold(0, (n, p) => n + _words(p.text));
  final marked = pieces.where((p) => p.level > 1).fold(0, (n, p) => n + _words(p.text));
  if (marked == 0 || marked <= total * 0.4) return pieces;
  final first = pieces.indexWhere((p) => p.level > 1);
  final keep = _words(pieces[first].text) <= total * 0.4 ? first : -1;
  return [
    for (var i = 0; i < pieces.length; i++)
      i == keep || pieces[i].level == 1 ? pieces[i] : pieces[i].copyWith(level: 1),
  ];
}

int lyricWords(Iterable<LyricPiece> pieces) => pieces.fold(0, (n, p) => n + _words(p.text));

/// How much larger than the body text an emphasised line is drawn: a short,
/// punchy line (or the AI's hero phrase) most of all. The reel draws these
/// sizes and [chunkPieces] counts the room they take, so a reel still fits.
double emphasisGrowth(LyricPiece p) {
  if (p.level <= 1) return 1;
  return p.level >= 3 || _words(p.text) <= 5 ? 1.32 : 1.2;
}

/// The most room a word can take, in body-size words ([emphasisGrowth]
/// squared: larger type takes more of the width and more of the height).
const maxWordRoom = 1.32 * 1.32;

/// The room a line takes on a reel, in body-size words.
double _room(LyricPiece p) {
  final g = emphasisGrowth(p);
  return _words(p.text) * g * g;
}

/// Splits a reel's lines into consecutive ranges of at most about [maxWords]
/// words each, so a long sentence continues on the next reel instead of
/// filling the screen. Reels come out as even as the lines allow, never
/// over the budget when that can be avoided, and preferably end where a
/// sentence ends. Returns a single range when everything fits. Emphasised
/// lines count for the room their larger type takes ([emphasisGrowth]).
List<({int from, int to})> chunkPieces(List<LyricPiece> pieces, int maxWords) {
  final whole = [(from: 0, to: pieces.length)];
  final m = pieces.length;
  if (maxWords <= 0 || m < 2) return whole;
  final cum = <double>[0];
  for (final p in pieces) {
    cum.add(cum.last + _room(p));
  }
  final total = cum.last;
  if (total <= maxWords) return whole;

  // Cost of one reel holding lines [a, b).
  double cost(int a, int b, double target) {
    final words = cum[b] - cum[a];
    var c = (words - target) * (words - target);
    // The budget is an estimate: a tenth over is fine, more is not.
    final over = words - maxWords * 1.1;
    if (over > 0) c += 400.0 * over * over;
    // Ending on a full sentence reads much better than stopping mid-sentence,
    // and at the end of a paragraph better still.
    if (b < m && pieces[b].sid != pieces[b - 1].sid) c -= target * target * (pieces[b].newBlock ? 0.16 : 0.1);
    return c;
  }

  List<int>? bestBreaks;
  var bestCost = double.infinity;
  final least = (total / maxWords).ceil();
  // One more reel than strictly needed is allowed when it avoids an overfull one.
  for (var k = least; k <= math.min(least + 1, m); k++) {
    final target = total / k;
    // dp[j][i]: cheapest way to put the first i lines on j reels.
    final dp = List.generate(k + 1, (_) => List.filled(m + 1, double.infinity));
    final from = List.generate(k + 1, (_) => List.filled(m + 1, 0));
    dp[0][0] = 0;
    for (var j = 1; j <= k; j++) {
      for (var i = j; i <= m - (k - j); i++) {
        for (var a = j - 1; a < i; a++) {
          if (dp[j - 1][a] == double.infinity) continue;
          final c = dp[j - 1][a] + cost(a, i, target);
          if (c < dp[j][i]) {
            dp[j][i] = c;
            from[j][i] = a;
          }
        }
      }
    }
    // An extra reel must earn its place.
    final c = dp[k][m] + (k - least) * maxWords * maxWords * 0.3;
    if (c < bestCost) {
      bestCost = c;
      final breaks = <int>[];
      var i = m;
      for (var j = k; j > 0; j--) {
        breaks.add(i);
        i = from[j][i];
      }
      bestBreaks = breaks.reversed.toList();
    }
  }
  if (bestBreaks == null) return whole;
  final out = <({int from, int to})>[];
  var prev = 0;
  for (final b in bestBreaks) {
    out.add((from: prev, to: b));
    prev = b;
  }
  return out;
}

// ---------------------------------------------------------------------------
// Stress inside a line

/// Capitals in running text, which is how plain-text editions print the
/// author's italics ("nothing so VERY remarkable", "TOOK A WATCH OUT OF ITS
/// WAISTCOAT-POCKET"): words of two capitals or more, with "A" and "I"
/// inside a run.
final _capsRun = RegExp(r"(?<![A-Za-z'’])[A-Z][A-Z'’\-]*[A-Z](?:\s+(?:[A-Z][A-Z'’\-]*[A-Z]|A|I)(?![A-Za-z'’]))*(?![A-Za-z'’])");
final _trailingLetters = RegExp(r'(\s+[AI])+$');
final _romanNumeral = RegExp(r'^[IVXLCDM]+$');

/// Strong words a reel draws bolder when nothing else on it is stressed,
/// the most striking first.
final _popWords = [
  for (final w in ['suddenly', 'impossible', 'never', 'forever', 'at last', 'finally', 'secret', 'truth', 'nobody', 'no one', 'everything', 'nothing'])
    RegExp('\\b$w\\b', caseSensitive: false),
];

/// The stretches of each line that a reel draws bolder and brighter, at the
/// body size so nothing moves: the author's own stress in capitals (up to
/// three on a reel); otherwise, on a reel with no line emphasised already,
/// one strong word ("suddenly", "never"…). [isWord] tells words from
/// acronyms ("NASA", "BBC"): a lone capitalised word counts only when it is
/// one, and only from four letters.
List<List<({int start, int end})>> reelStress(List<LyricPiece> pieces, {bool Function(String word)? isWord}) {
  final out = [for (final _ in pieces) <({int start, int end})>[]];
  var caps = 0;
  for (var i = 0; i < pieces.length && caps < 3; i++) {
    final p = pieces[i];
    if (p.blockType == BlockType.heading || p.level > 1) continue;
    final letters = p.text.replaceAll(RegExp('[^A-Za-z]'), '');
    final upper = letters.replaceAll(RegExp('[^A-Z]'), '').length;
    // A line in capitals is a title or a shout: nothing stands out in it.
    if (letters.length < 4 || upper > letters.length * 0.6) continue;
    for (final m in _capsRun.allMatches(p.text)) {
      final run = m.group(0)!.replaceFirst(_trailingLetters, '');
      final words = run.split(RegExp(r'\s+'));
      if (words.length == 1) {
        final bare = run.replaceAll(RegExp('[^A-Z]'), '');
        if (bare.length < 4 || _romanNumeral.hasMatch(bare)) continue;
        if (isWord != null && !run.toLowerCase().split(RegExp("[-'’]")).where((w) => w.length > 1).every(isWord)) continue;
      }
      out[i].add((start: m.start, end: m.start + run.length));
      if (++caps >= 3) break;
    }
  }
  if (caps > 0 || pieces.any((p) => p.level > 1)) return out;
  for (final word in _popWords) {
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].blockType == BlockType.heading) continue;
      final m = word.firstMatch(pieces[i].text);
      if (m == null) continue;
      out[i].add((start: m.start, end: m.end));
      return out;
    }
  }
  return out;
}

/// The part of a spotlight line drawn in the spotlight colour: the AI's hero
/// phrase, or the whole line (same size either way).
({int start, int end}) spotlightFocus(String text, List<Emphasis> emphasis, String sid) {
  for (final e in emphasis.where((e) => e.sid == sid && e.level >= 3)) {
    var at = text.indexOf(e.text);
    if (at < 0) at = text.toLowerCase().indexOf(e.text.toLowerCase());
    if (at < 0) continue;
    if (_words(e.text) >= _words(text) * 0.75) break;
    return (start: at, end: at + e.text.length);
  }
  return (start: 0, end: text.length);
}

enum LyricAlign { centered, left, staggered }

/// The AI's layout when valid; otherwise dialogue → staggered, a few short
/// lines → centered, anything longer → left-aligned (easier to read).
LyricAlign lyricAlignFor(String? aiLayout, List<LyricPiece> pieces) {
  switch (aiLayout) {
    case 'centered':
      return LyricAlign.centered;
    case 'left':
      return LyricAlign.left;
    case 'staggered':
      return LyricAlign.staggered;
  }
  final words = pieces.fold(0, (s, p) => s + _words(p.text));
  if (pieces.where((p) => p.blockType == BlockType.dialogue).length >= 2) return LyricAlign.staggered;
  return words <= 20 ? LyricAlign.centered : LyricAlign.left;
}

// ---------------------------------------------------------------------------
// Reel geometry

/// Where a reel's text may sit: below the top bar and above the book row, and
/// never in the top or bottom fifth of the screen, so the scene always shows
/// above and below the words (and text stays where the scene's shade gives
/// it full contrast).
({double top, double bottom}) reelTextInsets({required Size screen, required double topInset, required double bottomInset}) {
  final gap = (screen.height * 0.055).clamp(20.0, 60.0);
  return (
    top: math.max(topInset + 70 + gap, screen.height * 0.2),
    bottom: math.max(bottomInset + 92 + gap * 0.6, screen.height * 0.2),
  );
}

/// Widest text column (a comfortable measure on tablets too).
const reelMaxTextWidth = 540.0;

/// Space kept free beside the text: the margin, and the action rail.
const reelSideMargin = 30.0, reelRailMargin = 78.0;

/// How many words sit comfortably on one reel at the reader's font size: the
/// text may use only part of the text area, so there is always air around it.
/// Readers who choose longer cards accept denser reels.
int reelWordBudget({
  required Size screen,
  required double topInset,
  required double bottomInset,
  required double fontSize,
  required CardLength length,
  double textScale = 1,
}) {
  final insets = reelTextInsets(screen: screen, topInset: topInset, bottomInset: bottomInset);
  final height = screen.height - insets.top - insets.bottom;
  final width = math.min(reelMaxTextWidth, screen.width - reelSideMargin - reelRailMargin);
  final size = fontSize * textScale;
  // About half an em per character and 5.7 characters per word with its
  // space; a phrase per line leaves roughly a sixth of each line unused.
  final wordsPerLine = width / (size * 0.5) / 5.7 * 0.84;
  final lineHeight = size * 1.5 + size * 0.12;
  // Enough room that a long sentence mostly fits one reel (fragments of a
  // sentence spread over three reels read badly), with air left around it.
  final fill = switch (length) {
    CardLength.snack => 0.84,
    CardLength.bite => 0.88,
    CardLength.standard => 0.93,
    CardLength.deep => 0.98,
  };
  final lines = height * fill / lineHeight;
  return (lines * wordsPerLine).floor().clamp(14, 90);
}
