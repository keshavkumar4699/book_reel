import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/book.dart';
import '../../core/share/quote_limit.dart';
import '../../data/api_client.dart';
import '../../services/gallery.dart';
import '../../ui/kit.dart';
import '../../ui/scenes.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../l10n/l10n.dart';

enum ShareTemplate {
  paper,
  dark,
  flame,
  minimal,
  ocean,

  /// No background, as Strava's: a sticker to lay over your own photo in a
  /// story. White words with a soft shadow, cut to what's on it.
  transparent;

  String get label => switch (this) {
        paper => tr('Paper'),
        dark => tr('Dark'),
        flame => tr('Ember'),
        minimal => tr('Minimal'),
        ocean => tr('Ocean'),
        transparent => tr('Transparent'),
      };
}

enum ShareAspect {
  story(9 / 16, '9:16'),
  portrait(4 / 5, '4:5'),
  square(1, '1:1');

  const ShareAspect(this.ratio, this.label);
  final double ratio;
  final String label;
}

/// What is being shared: a quote from a card, or a progress stat.
sealed class ShareContent {
  const ShareContent();
}

class QuoteShare extends ShareContent {
  const QuoteShare({
    required this.sentences,
    required this.bookTitle,
    required this.author,
    required this.publicDomain,
    this.chapter,
    this.runs,
  });
  final List<String> sentences;
  final String bookTitle;
  final String author;
  final bool publicDomain;
  final String? chapter;

  /// The words as the reel showed them, with your highlights and its
  /// emphasis; null: [sentences], plain.
  final List<QuoteRun>? runs;
}

/// A stretch of a shared quote as the reel showed it: in one of your
/// highlight colours ([highlight], their index), in the reel's emphasis
/// (bold), or plain.
@immutable
class QuoteRun {
  const QuoteRun(this.text, {this.highlight, this.emphasis = false});
  final String text;
  final int? highlight;
  final bool emphasis;

  @override
  bool operator ==(Object other) => other is QuoteRun && other.text == text && other.highlight == highlight && other.emphasis == emphasis;

  @override
  int get hashCode => Object.hash(text, highlight, emphasis);

  @override
  String toString() => 'QuoteRun(${[text, if (highlight != null) 'h$highlight', if (emphasis) 'bold'].join(', ')})';
}

/// [runs] as shared: whole for a book in the public domain, otherwise cut
/// after [maxWords] words (as [limitQuote]), with "…".
List<QuoteRun> limitRuns(List<QuoteRun> runs, {required bool publicDomain, int maxWords = maxSharedWordsCopyrighted}) {
  if (publicDomain) return runs;
  final out = <QuoteRun>[];
  var words = 0;
  for (final r in runs) {
    final tokens = RegExp(r'\S+\s*').allMatches(r.text).map((m) => m.group(0)!).toList();
    if (words + tokens.length <= maxWords) {
      out.add(r);
      words += tokens.length;
      continue;
    }
    final keep = tokens.take(maxWords - words).join().trimRight();
    if (keep.isNotEmpty) out.add(QuoteRun(keep, highlight: r.highlight, emphasis: r.emphasis));
    out.add(const QuoteRun('…'));
    return out;
  }
  return out;
}

/// A figure on a progress card: its value, its label, and its kind (the
/// colour it has in the app: orange for time, indigo for pages, blue for
/// cards, green for the streak, pink for books).
typedef ShareStat = (String value, String label, KitHue kind);

/// Reading progress to share, Strava-style: a headline, what it was about,
/// and the figures (cards, words, time, streak…) in a grid.
class ProgressShare extends ShareContent {
  const ProgressShare({
    required this.headline,
    this.lines = const [],
    this.emoji = '📚',
    this.subtitle,
    this.stats = const [],
    this.book,
    this.room,
  });
  final String headline;

  /// The book, or who's sharing.
  final String? subtitle;
  final List<String> lines;
  final String emoji;

  /// Figures, e.g. ('3.1k', 'words', KitHue.pages).
  final List<ShareStat> stats;

  /// The book being read, its cover on the card.
  final BookMeta? book;

  /// The reading room, pictured on the card (in place of the emoji).
  final RoomState? room;

  /// The same card with the reading room on it.
  ProgressShare withRoom(RoomState? room) =>
      ProgressShare(headline: headline, lines: lines, emoji: emoji, subtitle: subtitle, stats: stats, book: book, room: room);

  /// The figures in one line: "24 cards · 3.1k words · 18 min" (a time
  /// carries its own unit).
  String get statsLine => [for (final (v, l, _) in stats) l == tr('time') ? v : '$v $l'].join(' · ');
}

/// Minutes as "18 min", "1 h 5 min" or "3 h".
String shareDuration(double minutes) {
  final m = minutes.round();
  if (m < 60) return tr('{n} min', {'n': m});
  return m % 60 == 0 ? tr('{h} h', {'h': m ~/ 60}) : tr('{h} h {m} min', {'h': m ~/ 60, 'm': m % 60});
}

/// One-tap share sheet with a live preview (UX_DESIGN.md §5.6): the preview is
/// rendered locally the moment the sheet opens; one more tap shares it.
/// [choices]: other versions of it to pick from above the preview (today,
/// this week, all time), each with its label; [content] is the one shown first.
Future<void> showShareSheet(BuildContext context, ShareContent content, {List<(String, ShareContent)> choices = const [], String? title}) {
  return showKitSheet<void>(
    context,
    title: title ?? tr('Share'),
    maxHeight: 0.94,
    builder: (_) => _ShareSheet(content: content, choices: choices),
  );
}

class _ShareSheet extends ConsumerStatefulWidget {
  const _ShareSheet({required this.content, this.choices = const []});
  final ShareContent content;
  final List<(String, ShareContent)> choices;

  @override
  ConsumerState<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<_ShareSheet> {
  final _boundaryKey = GlobalKey();
  ShareTemplate _template = ShareTemplate.paper;
  ShareAspect _aspect = ShareAspect.story;
  bool _busy = false;
  late ShareContent _content = widget.content;

  String get _plainText {
    final c = _content;
    return switch (c) {
      QuoteShare() =>
        '“${limitQuote(c.sentences, publicDomain: c.publicDomain).text}”\n— ${c.author}, ${c.bookTitle}\n\n${tr('Read it on Cloro')}',
      ProgressShare() => [
          '${c.emoji} ${c.headline}',
          ?c.subtitle,
          if (c.stats.isNotEmpty) c.statsLine,
          ...c.lines,
          '',
          tr('Reading on Cloro'),
        ].join('\n'),
    };
  }

  /// A short link to a web preview, when the server is available. Sharing
  /// never waits more than a few seconds for it.
  Future<String?> _link() async {
    final api = ref.read(apiProvider);
    if (!api.enabled) return null;
    final c = _content;
    final payload = switch (c) {
      QuoteShare() => {
          'type': 'quote',
          'text': limitQuote(c.sentences, publicDomain: c.publicDomain).text,
          'book_title': c.bookTitle,
          'author': c.author,
          'public_domain': c.publicDomain,
        },
      ProgressShare() => {
          'type': 'progress',
          'headline': c.headline,
          // The web page shows up to 4 lines of up to 140 characters.
          'lines': [
            ?c.subtitle,
            if (c.stats.isNotEmpty) c.statsLine,
            ...c.lines,
          ].take(4).map((l) => l.length > 140 ? '${l.substring(0, 139)}…' : l).toList(),
        },
    };
    try {
      return await api.createShare(payload).timeout(const Duration(seconds: 4));
    } catch (_) {
      return null;
    }
  }

  /// The card as a PNG (a transparent one keeps its transparency).
  Future<Uint8List> _png() async {
    final boundary = _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  /// To the phone's gallery, to post later (a sticker over a photo, say).
  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final ok = await Gallery.savePng(await _png(), 'cloro_${DateTime.now().millisecondsSinceEpoch}.png');
      if (!mounted) return;
      ok
          ? showKitToast(context, tr('Saved to your gallery (Pictures/Cloro)'), icon: Icons.check_rounded)
          : showKitToast(context, tr('Couldn’t save it here; use Share instead'), icon: Icons.error_outline_rounded);
    } catch (e) {
      if (mounted) showKitToast(context, tr('Couldn’t save it here; use Share instead'), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final link = await _link();
      final png = await _png();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/cloro_share_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(png);
      final text = link == null ? _plainText : '$_plainText\n$link';
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], text: text));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showKitToast(context, tr('Could not share: {error}', {'error': e}), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final choices = widget.choices;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (choices.length > 1) ...[
        KitSegmented<ShareContent>(
          values: [for (final (_, c) in choices) c],
          selected: _content,
          label: (c) => choices.firstWhere((x) => identical(x.$2, c)).$1,
          onChanged: (c) => setState(() => _content = c),
        ),
        const SizedBox(height: 12),
      ],
      SizedBox(
        height: height * (choices.length > 1 ? 0.38 : 0.42),
        child: FittedBox(
          // A transparent sticker over a checkerboard, as image editors show
          // transparency (the board isn't in the picture).
          child: DecoratedBox(
            decoration: _template == ShareTemplate.transparent ? const _CheckerDecoration() : const BoxDecoration(),
            child: RepaintBoundary(
              key: _boundaryKey,
              child: ShareCardArt(content: _content, template: _template, aspect: _aspect),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final t in ShareTemplate.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: KitChip(
                label: t.label,
                selected: t == _template,
                onTap: () => setState(() => _template = t),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      // A sticker has no frame to shape: it's cut to its words.
      if (_template != ShareTemplate.transparent)
        KitSegmented<ShareAspect>(
          values: ShareAspect.values,
          selected: _aspect,
          label: (a) => a.label,
          onChanged: (a) => setState(() => _aspect = a),
        )
      else
        Text(tr('A sticker for your story: save it, then add it over a photo.'), textAlign: TextAlign.center, style: Kit.of(context).caption),
      const SizedBox(height: 16),
      Row(children: [
        KitIconButton(
          icon: Icons.copy_rounded,
          semanticLabel: tr('Copy text'),
          glass: false,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _plainText));
            if (context.mounted) showKitToast(context, tr('Copied'), icon: Icons.check_rounded);
          },
        ),
        const SizedBox(width: 4),
        Expanded(
          child: KitButton.secondary(
            label: tr('Save'),
            icon: Icons.download_rounded,
            expand: true,
            onPressed: _busy ? null : _save,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KitButton(
            label: _busy ? tr('Preparing…') : tr('Share'),
            leading: _busy ? const SizedBox(width: 18, height: 18, child: KitSpinner(size: 18)) : const ShareArrowIcon(),
            expand: true,
            onPressed: _busy ? null : _share,
          ),
        ),
      ]),
    ]);
  }
}

/// The shareable image, laid out at 360 logical px wide (1080 px at 3×).
class ShareCardArt extends StatelessWidget {
  const ShareCardArt({super.key, required this.content, required this.template, required this.aspect});

  final ShareContent content;
  final ShareTemplate template;
  final ShareAspect aspect;

  static const width = 360.0;

  @override
  Widget build(BuildContext context) {
    final transparent = template == ShareTemplate.transparent;
    final (bg, fg, muted, gradient) = switch (template) {
      ShareTemplate.paper => (const Color(0xFFFBF8F1), const Color(0xFF1F1D1A), const Color(0xFF7A746A), null),
      ShareTemplate.dark => (const Color(0xFF141414), const Color(0xFFE6E1D6), const Color(0xFF9A948A), null),
      ShareTemplate.minimal => (Colors.white, Colors.black, const Color(0xFF777777), null),
      // The logo's gradient, as artwork on a shared card.
      ShareTemplate.flame => (
          const Color(0xFFFF3131),
          Colors.white,
          Colors.white70,
          const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF3131), Color(0xFFFF914D)]),
        ),
      ShareTemplate.ocean => (
          const Color(0xFF2F5D62),
          Colors.white,
          Colors.white70,
          const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3D7C83), Color(0xFF1E3B4D)]),
        ),
      ShareTemplate.transparent => (Colors.transparent, Colors.white, const Color(0xF2FFFFFF), null),
    };
    final c = content;
    // Each figure in the colour it has in the app, on the plain cards; white
    // on the coloured ones and on a sticker.
    final Color Function(KitHue) tint = switch (template) {
      ShareTemplate.paper || ShareTemplate.minimal => Kit.appLight.hue,
      ShareTemplate.dark => Kit.appDark.hue,
      ShareTemplate.flame || ShareTemplate.ocean || ShareTemplate.transparent => (_) => fg,
    };
    // Words laid over someone's photo stay legible on any of it.
    final shadows = transparent
        ? const [Shadow(color: Color(0x8C000000), blurRadius: 10), Shadow(color: Color(0x73000000), blurRadius: 2, offset: Offset(0, 1))]
        : null;
    final Widget body = switch (c) {
      QuoteShare() => _quoteBody(c, fg, muted),
      ProgressShare() => _progressBody(c, fg, muted, tint),
    };
    final brand = ShareBrand(color: fg, onColour: switch (template) {
      ShareTemplate.flame || ShareTemplate.ocean || ShareTemplate.transparent => true,
      _ => false,
    }, shadows: shadows);
    final style = TextStyle(color: fg, fontFamily: 'Literata', decoration: TextDecoration.none, shadows: shadows);
    if (transparent) {
      // A sticker: just the words or figures and the brand, nothing around them.
      return MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.noScaling),
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
            child: DefaultTextStyle(
              style: style,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                body,
                const SizedBox(height: 24),
                brand,
              ]),
            ),
          ),
        ),
      );
    }
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Container(
        width: width,
        height: width / aspect.ratio,
        decoration: BoxDecoration(color: bg, gradient: gradient),
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 26),
        child: DefaultTextStyle(
          style: style,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: Center(child: body)),
            brand,
          ]),
        ),
      ),
    );
  }

  /// The words of a reel as it showed them: your highlights in their marker
  /// colours, its emphasis in bold.
  Widget _quoteBody(QuoteShare q, Color fg, Color muted) {
    final runs = q.runs == null
        ? [QuoteRun(limitQuote(q.sentences, publicDomain: q.publicDomain).text)]
        : limitRuns(q.runs!, publicDomain: q.publicDomain);
    final length = runs.fold(0, (n, r) => n + r.text.length);
    final long = length > 420;
    final size = aspect == ShareAspect.square && template != ShareTemplate.transparent ? (long ? 13.0 : 17.0) : (long ? 15.0 : 20.0);
    // Light text (the coloured cards, a sticker) gets the light markers with
    // dark words, as on a dark reel; dark text the deep ones with light words.
    final lightText = fg.computeLuminance() > 0.5;
    final fills = highlightFills(darkSurface: lightText, family: const Color(0xFFF2B84B));
    final ink = lightText ? const Color(0xFF1F1D1A) : Colors.white;
    final accent = switch (template) {
      ShareTemplate.paper => const Color(0xFFB3420B),
      ShareTemplate.dark => const Color(0xFFFFB27A),
      ShareTemplate.ocean => const Color(0xFFFFE3A6),
      _ => fg,
    };
    TextStyle styleOf(QuoteRun r) {
      final h = r.highlight;
      return TextStyle(
        color: h != null ? ink : (r.emphasis ? accent : fg),
        fontWeight: r.emphasis ? FontWeight.w700 : null,
        fontVariations: r.emphasis ? const [FontVariation('wght', 700)] : null,
        background: h == null ? null : (Paint()..color = fills[h % fills.length].withValues(alpha: 1)),
        shadows: h != null ? const <Shadow>[] : null,
      );
    }

    final words = Text.rich(
      // Runs carry their own spaces (between a reel's lines too).
      TextSpan(children: [for (final r in runs) TextSpan(text: r.text, style: styleOf(r))]),
      overflow: TextOverflow.fade,
      style: TextStyle(fontSize: size, height: 1.45, color: fg),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('“', style: TextStyle(fontSize: 56, height: 0.8, color: muted)),
      // A framed card fits the words to its height; a sticker is as tall as they are.
      if (template == ShareTemplate.transparent) words else Flexible(child: words),
      const SizedBox(height: 18),
      Text('— ${q.author}', style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w600)),
      Text(q.bookTitle, style: TextStyle(fontSize: 13, color: muted, fontStyle: FontStyle.italic)),
    ]);
  }

  Widget _progressBody(ProgressShare p, Color fg, Color muted, Color Function(KitHue) tint) {
    if (p.stats.isNotEmpty) return _statsBody(p, fg, muted, tint);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(p.emoji, style: const TextStyle(fontSize: 56)),
      const SizedBox(height: 16),
      Text(p.headline, textAlign: TextAlign.center, style: TextStyle(fontSize: 24, height: 1.25, color: fg, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      for (final l in p.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: muted, fontFamily: null)),
        ),
    ]);
  }

  /// Strava-style: the headline and what it was about at the top, then the
  /// figures in a grid, each a big value over a small label.
  Widget _statsBody(ProgressShare p, Color fg, Color muted, Color Function(KitHue) tint) {
    final square = aspect == ShareAspect.square;
    final columns = p.stats.length <= 4 ? 2 : 3;
    final valueSize = square ? 24.0 : (columns == 2 ? 34.0 : 28.0);
    // The app's own sans faces for figures, as on a run's summary.
    // (A little room after each, so a long time never runs into the next.)
    Widget figure(ShareStat f) => Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.$2.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                  fontVariations: const [FontVariation('wght', 800)],
                  color: muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(f.$1,
                maxLines: 1,
                style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: valueSize,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    fontVariations: const [FontVariation('wght', 700)],
                    color: tint(f.$3))),
          ),
        ]));
    final rows = <Widget>[];
    for (var i = 0; i < p.stats.length; i += columns) {
      rows.add(Padding(
        padding: EdgeInsets.only(bottom: square ? 12 : 20),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var j = i; j < i + columns; j++) Expanded(child: j < p.stats.length ? figure(p.stats[j]) : const SizedBox()),
        ]),
      ));
    }
    final room = p.room;
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (room == null) ...[
        Text(p.emoji, style: TextStyle(fontSize: square ? 36 : 48)),
        SizedBox(height: square ? 8 : 14),
      ],
      Text(p.headline, style: TextStyle(fontSize: square ? 21 : 26, height: 1.2, color: fg, fontWeight: FontWeight.w600)),
      if (p.subtitle != null) ...[
        const SizedBox(height: 6),
        Text(p.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: muted, fontStyle: FontStyle.italic)),
      ],
    ]);
    // The reading room: across the top of a tall card, beside the headline on a shorter one.
    final roomOnTop = aspect == ShareAspect.story;
    Widget roomPicture() => ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(aspectRatio: ReadingRoomPainter.aspect, child: CustomPaint(painter: ReadingRoomPainter(room!))),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (room != null && roomOnTop) ...[
        SizedBox(width: double.infinity, child: roomPicture()),
        const SizedBox(height: 22),
      ],
      if (room != null && !roomOnTop)
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: heading),
          const SizedBox(width: 14),
          SizedBox(width: 128, child: roomPicture()),
        ])
      // The book being read beside the headline, its cover as on a shelf.
      else if (p.book != null)
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: heading),
          const SizedBox(width: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: BookCover(book: p.book!, width: square ? 54 : 72, radius: 6),
          ),
        ])
      else
        heading,
      SizedBox(height: square ? 18 : 30),
      ...rows,
      for (final l in p.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(l, style: TextStyle(fontSize: 13.5, color: muted, fontFamily: null)),
        ),
    ]);
  }
}

/// The brand on every shared card, once and centred, as a run's summary
/// carries its app's: the logo and the name. On a coloured card or a sticker
/// the white mark; on a plain one the app icon.
class ShareBrand extends StatelessWidget {
  const ShareBrand({super.key, required this.color, this.onColour = false, this.shadows});

  final Color color;
  final bool onColour;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final mark = onColour
        ? Image.asset('assets/images/logo_mark.png', height: 22, color: color, colorBlendMode: BlendMode.srcIn)
        : ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.asset('assets/images/logo_512.png', width: 24, height: 24));
    return Semantics(
      label: 'Cloro',
      excludeSemantics: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (shadows != null)
          DecoratedBox(
            decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 10)]),
            child: mark,
          )
        else
          mark,
        const SizedBox(width: 8),
        Text(
          'Cloro',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 19,
            height: 1,
            fontWeight: FontWeight.w800,
            fontVariations: const [FontVariation('wght', 800)],
            letterSpacing: -0.4,
            color: color,
            shadows: shadows,
          ),
        ),
      ]),
    );
  }
}

/// The grey-and-white squares that stand for "transparent" behind a sticker
/// (in the preview only).
class _CheckerDecoration extends Decoration {
  const _CheckerDecoration();

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _CheckerPainter();
}

class _CheckerPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    const cell = 12.0;
    final light = Paint()..color = const Color(0xFFE9E9E9);
    final dark = Paint()..color = const Color(0xFFBDBDBD);
    canvas.drawRect(offset & size, light);
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = (y % 2); x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(offset.dx + x * cell, offset.dy + y * cell, cell, cell).intersect(offset & size), dark);
      }
    }
  }
}
