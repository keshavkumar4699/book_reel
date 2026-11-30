import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/habit/habit_engine.dart';
import '../../core/models/book.dart';
import '../../core/models/reel_card.dart';
import '../../core/segmentation/feed_builder.dart';
import '../../core/segmentation/rule_segmenter.dart';
import '../../core/text/lyric_layout.dart';
import '../../core/text/lexicon.dart';
import '../../data/allowances.dart';
import '../../data/api_client.dart';
import '../../data/book_voice.dart';
import '../../data/cut_reports.dart';
import '../../data/habit.dart';
import '../../data/lexicon_loader.dart';
import '../../data/library.dart';
import '../../data/local_ai.dart';
import '../../data/notebook.dart';
import '../../data/segments.dart';
import '../../data/settings.dart';
import '../../data/sessions.dart';
import '../../data/settings_provider.dart';
import '../../data/store_provider.dart';
import '../../data/user_pictures.dart';
import '../../services/notifications.dart';
import '../../services/on_device_ai.dart';
import '../../services/music.dart';
import '../../services/read_aloud.dart';
import '../../services/screen_awake.dart';
import 'add_pictures.dart';
import '../../ui/backdrops.dart';
import '../../ui/haptics.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../../ui/typography.dart';
import '../../ui/vibes.dart';
import '../../ui/widgets.dart';
import '../room/reading_room.dart';
import '../settings/feedback_sheet.dart';
import 'cut_report_sheet.dart';
import '../share/progress_shares.dart';
import '../share/share_sheet.dart';
import 'cards/special_cards.dart';
import 'cards/text_card.dart';
import 'goal_setup_sheet.dart';
import 'music_list.dart';
import 'page_mode.dart';
import '../shell/swipe_tabs.dart';
import 'session_complete.dart';
import 'word_sheet.dart';
import '../../l10n/l10n.dart';

/// Whether the reader's controls are showing (the tab bar follows them).
class ReaderChrome extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool visible) {
    // Called just after a reader is torn down, when the app may be closing too.
    if (ref.mounted) state = visible;
  }
}

final readerChromeProvider = NotifierProvider<ReaderChrome, bool>(ReaderChrome.new);

/// Where a saved, liked or highlighted reel opens: over the app, leaving your
/// place in the book as it was (see [ReaderScreen.peek]). [from] says which:
/// `saved`, `liked` or `highlight`.
String reelLocation(String bookId, String sid, {required String from}) =>
    Uri(path: '/reel/$bookId', queryParameters: {'sid': sid, 'from': from}).toString();

/// Opens a saved, liked or highlighted reel over the screen it's on: back
/// comes back here, and the book you're reading is still where you left it.
void openReel(BuildContext context, {required String bookId, required String sid, required String from}) {
  final books = ProviderScope.containerOf(context, listen: false).read(libraryProvider);
  if (!books.any((b) => b.id == bookId)) {
    showKitToast(context, tr('That book isn’t in your Library any more'), emoji: '📚');
    return;
  }
  context.push(reelLocation(bookId, sid, from: from));
}

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.bookId, this.startSid, this.embedded = false, this.peek = false, this.peekLabel});

  final String bookId;
  final String? startSid;

  /// A [startSid] for the beginning of the book's own text (past the title
  /// page and the copyright).
  static const fromStart = 'start';

  /// Shown in the Reading tab (with the tab bar under the controls).
  final bool embedded;

  /// A look at a saved, liked or highlighted reel, opened over the app (see
  /// [openReel]). What's read in it counts as reading, but the book's place,
  /// when it was last read and whether it's finished stay as they were: the
  /// Reading tab and "Continue reading" still open the reel you were on.
  /// Back closes it.
  final bool peek;

  /// What's being looked at, beside the back button ("Saved", "Liked"…).
  final String? peekLabel;

  /// The time on each reel is measured with this clock (tests move it on).
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// While listening, a chapter's title card moves on by itself after this.
  static const passTitleAfter = Duration(milliseconds: 1600);

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> with WidgetsBindingObserver {
  PageController? _pager;

  /// Bumped when the pager is replaced: the page view starts afresh on it.
  int _pagerGeneration = 0;
  List<FeedItem> _feed = const [];
  Object? _feedKey;
  final FeedCache _feedCache = FeedCache();

  /// A swipe is under way (from the first move until the page comes to rest).
  bool _scrolling = false;

  /// The feed changed during a swipe: it's rebuilt once the page rests.
  bool _feedStale = false;

  /// Reading time of cards left during the swipe, credited when the page
  /// rests, so no frame of a swipe waits on storage or a rebuild.
  final List<({int words, int dwellMs, String cardRef})> _credits = [];

  /// The reel read aloud last, so a page coming to rest doesn't repeat it.
  FeedItem? _spoken;

  /// The reel that was on screen when the feed was rebuilt under it: it
  /// shows at once on the new page view instead of fading in again.
  FeedItem? _steady;

  /// The place last saved for this book.
  (String, int)? _savedAt;
  bool _goalSetupAsked = false;
  Map<String, CardSentence> _sentences = const {};
  BookContent? _sentencesFor;
  int _page = 0;
  DateTime _shownAt = ReaderScreen.clock();
  bool _tts = false;

  Timer? _passTitle;

  /// The next reel was turned to on its own (listening hands-free), not by a
  /// swipe.
  bool _autoTurn = false;

  /// The reel being read aloud is still being turned into audio.
  bool _preparing = false;

  void _onWaiting() {
    final preparing = _readAloud.waiting.value != null;
    if (preparing != _preparing && mounted) setState(() => _preparing = preparing);
  }
  int _textCardsThisSession = 0;

  /// Kept from initState: `ref` must not be used in dispose(), where the last
  /// card's reading time is still recorded.
  late final HabitNotifier _habit;
  late final SessionLog _sessions;
  late final LibraryNotifier _library;

  /// The book's library entry as last built (title, progress), for the
  /// session log, which can still be written to while the reader closes.
  BookMeta? _meta;
  late final MusicPlayer _music;

  /// The picture (or scene) behind the reels: a random one when the book
  /// opens, changed from the strip at the top.
  Backdrop? _backdrop;
  bool _looksWarmed = false;
  late final ReadAloud _readAloud;
  Map<int, ChapterSegments>? _segments;
  final Set<int> _requestedAi = {};

  /// The chapter and block of cards the on-device model last wrote ahead for.
  (int, int)? _localBlock;

  /// The controls that come and go (the top bar and pictures, the music at
  /// the bottom, the tab bar) are showing; the rail of actions always is. A
  /// tap on empty space shows them, or hides them again; they hide on their
  /// own six seconds after the last touch, so the reel is left alone.
  bool _chrome = false;
  late final ReaderChrome _chromeFlag;
  Timer? _chromeTimer;
  static const chromeFor = Duration(seconds: 6);

  void _setChrome(bool on) {
    _chromeTimer?.cancel();
    // With TalkBack and the like, controls stay until hidden: finding a
    // button by touch takes longer than a few seconds.
    if (on && !(MediaQuery.maybeAccessibleNavigationOf(context) ?? false)) {
      _chromeTimer = Timer(chromeFor, () {
        if (mounted) _setChrome(false);
      });
    }
    if (_chrome == on) return;
    setState(() => _chrome = on);
    // The tab bar follows the Reading tab's reader, never a look at a reel.
    if (!widget.peek) _chromeFlag.set(on);
    // (Measured already, as a rule: see [_warmTimer].)
    if (on) _warmLooks();
  }

  /// The pictures' colours are measured a moment after the book opens (when
  /// nothing else is happening), so the controls come straight up on a tap.
  Timer? _warmTimer;

  /// Dwell on the earlier reels of a split card (the card is credited once,
  /// on its last reel), and on a reel only looked at (see [_movedThisVisit]).
  /// By reel, which survives the feed being rebuilt.
  final Map<FeedItem, int> _partDwell = {};

  /// A reel has been swiped to since the reader came into sight. Until then
  /// this is a look (at the reel the book reopened on, as a rule): leaving
  /// counts nothing, and the time on the reel waits until it's read on from.
  bool _movedThisVisit = false;
  bool _voiceChecked = false;

  /// A highlight is being adjusted with its handles.
  bool _selecting = false;

  /// A context under the reader's own theme: sheets and toasts opened from
  /// here wear the picture on screen (which can differ from the app's).
  BuildContext? _themed;
  BuildContext get _ui => _themed != null && _themed!.mounted ? _themed! : context;

  @override
  void initState() {
    super.initState();
    _chromeFlag = ref.read(readerChromeProvider.notifier);
    _tabLock = ref.read(tabSwipeLockProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _habit = ref.read(habitProvider.notifier);
    _sessions = ref.read(sessionLogProvider.notifier);
    _library = ref.read(libraryProvider.notifier);
    _music = ref.read(musicProvider.notifier);
    _readAloud = ref.read(readAloudProvider);
    _readAloud.waiting.addListener(_onWaiting);
    _readAloud.usedUp.addListener(_onVoiceUsedUp);
    // A random track for this book (providers can change once the frame is
    // built), heard once the reader is in sight: a book can open while
    // another tab or page is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_music.start(this, visible: _visible));
      _warmTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) _warmLooks();
      });
    });
  }

  AiCutStatus _aiStatus = const AiCutStatus();
  Allowance? _aiAllowance;

  /// On a paid plan, how a chapter's cards were cut (PREMIUM_AUDIT #3–4):
  /// by Claude, or by the phone for now and why (on its way, this month's
  /// AI books used, offline). Nothing on the Free plan (always the phone).
  String? _cutNote(int chapter, AppSettings s) {
    if (!s.tier.paid || !ref.read(aiClientProvider).enabled) return null;
    if (_segments?[chapter]?.source == SegmentSource.ai) return tr('Cut by Claude');
    final status = _aiStatus;
    if (status.quotaReached) {
      final ai = _aiAllowance;
      return ai == null
          ? tr('Cut on your phone · this month’s AI books are used')
          : tr('Cut on your phone · this month’s {n} AI books are used · renews {date}', {'n': ai.limit, 'date': ai.renewsLabel});
    }
    if (status.coming(widget.bookId, chapter)) return tr('Cut on your phone · Claude’s cut is on its way');
    if (status.offline) return tr('Cut on your phone · Claude’s cut comes when you’re online');
    return null;
  }

  /// The way back to the first card of the book's own text that wasn't
  /// counted as read (skimmed, or skipped past); null if there's none.
  VoidCallback? _skippedFrom(BookContent book) {
    final counted = ref.read(habitProvider).counted.toSet();
    final prefix = '${widget.bookId.substring(0, 12)}:';
    for (var i = 0; i < _feed.length; i++) {
      final f = _feed[i];
      if (f.kind != CardKind.text || f.card == null || !f.lastPart || f.chapterIndex < book.bodyStart) continue;
      if (counted.contains('$prefix${f.card!.startSid}')) continue;
      // The card's first reel (a card can be shown as several).
      var first = i;
      while (first > 0 && identical(_feed[first - 1].card, f.card)) {
        first--;
      }
      return () => _pager?.animateToPage(first, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
    }
    return null;
  }

  /// Today's natural voice is used up: said once, as the phone's voice takes over.
  void _onVoiceUsedUp() {
    if (!mounted || !_visible) return;
    showKitToast(_ui, tr('Today’s natural voice is used up. The phone’s voice reads until tomorrow.'), icon: Icons.record_voice_over_rounded,
        duration: const Duration(seconds: 4));
  }

  /// The Reading tab is on screen (another tab or a page on top hides it but
  /// keeps it alive).
  bool _visible = true;
  bool _visibilityKnown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (!_visibilityKnown) {
      // As it opens: the music starts knowing (nothing to hold or release yet).
      _visibilityKnown = true;
      _visible = visible;
      if (visible) _freshStartSoon();
      return;
    }
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) {
      // Leaving the tab: no sound or voice in other tabs; count this reel
      // (just after: providers can't change while widgets are building).
      unawaited(_music.hold());
      if (_tts) _toggleTts();
      _recordCurrent(deferred: true);
    } else {
      _shownAt = ReaderScreen.clock();
      _movedThisVisit = false;
      unawaited(_music.release());
      _freshStartSoon();
    }
  }

  // ------------------------------------------------------------ moments

  /// A moment said once (per day, or per broken streak), kept with the app.
  bool _once(String what, String key) {
    if (widget.peek) return false;
    final store = ref.read(storeProvider);
    final moments = Map<String, dynamic>.from(store.doc('moments') ?? const {});
    if (moments[what] == key) return false;
    moments[what] = key;
    store.saveDoc('moments', moments);
    return true;
  }

  /// A streak that ended while you were away (PREMIUM_AUDIT §3): a calm
  /// fresh start, once per broken streak, a moment after the book opens; on
  /// a paid plan, with one repair a month.
  void _freshStartSoon() {
    if (widget.peek) return;
    _freshStartTimer?.cancel();
    _freshStartTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || !_visible) return;
      final broken = _habit.brokenStreak();
      final last = ref.read(habitProvider).streak.lastGoalDate;
      if (broken == null || last == null || !_once('freshStart', last)) return;
      final best = ref.read(habitProvider).streak.best;
      final repair = _habit.canRepairStreak();
      showKitToast(
        _ui,
        repair
            ? tr('Your {n}-day streak ended while you were away. You can repair it once a month.', {'n': broken})
            : tr('A fresh start: today’s goal begins a new streak. Your best stays {n} days 🏅', {'n': best}),
        emoji: '🌱',
        duration: const Duration(seconds: 4),
        actionLabel: repair ? tr('Repair it') : null,
        onAction: repair
            ? () {
                final kept = _habit.repairStreak();
                if (kept != null) {
                  Haptics.success();
                  showKitToast(_ui, tr('Streak repaired: {n} days. Today’s goal keeps it going.', {'n': kept}), emoji: '🔥');
                }
              }
            : null,
      );
    });
  }

  Timer? _freshStartTimer;

  /// Reels read too fast to count, said once a day, so the rule is learnt
  /// rather than met in silence (PREMIUM_AUDIT #2).
  void _skimmedNotice() {
    if (!_once('skimmed', dateKey(DateTime.now()))) return;
    showKitToast(_ui, tr('Too quick to count: take your time ✨'), duration: const Duration(seconds: 3));
  }

  /// Reads on [b] from now on: its colours are measured first, so it never
  /// shows with the wrong ones.
  Future<void> _setBackdrop(Backdrop b) async {
    if (b == _backdrop) return;
    Haptics.select();
    final source = b.source;
    if (source != null) {
      try {
        await ref.read(pictureLookProvider(pictureLookKey(source, MediaQuery.sizeOf(context))).future);
      } catch (_) {
        if (mounted) showKitError(_ui, tr('Couldn’t open that picture'));
        return;
      }
    }
    if (!mounted) return;
    setState(() => _backdrop = b);
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(lastBackdrop: b.id));
  }

  /// Measures every picture's colours once the strip is first shown, so
  /// picking one is instant.
  void _warmLooks() {
    if (_looksWarmed) return;
    final all = ref.read(backdropsProvider).value;
    if (all == null) return;
    _looksWarmed = true;
    final size = MediaQuery.sizeOf(context);
    for (final b in all) {
      if (b.source != null) ref.read(pictureLookProvider(pictureLookKey(b.source!, size)).future).ignore();
    }
  }

  @override
  void dispose() {
    _freshStartTimer?.cancel();
    // The tab bar shows again once the reader is gone, and the tabs swipe.
    if (!widget.peek) {
      final flag = _chromeFlag, lock = _tabLock;
      Future.microtask(() {
        flag.set(false);
        if (_selecting) lock.set(false);
      });
    }
    // Providers can't be modified while the tree is being torn down, so the
    // last card's reading time is recorded right after.
    _recordCurrent(deferred: true);
    final music = _music, me = this;
    scheduleMicrotask(() => music.stop(me));
    WidgetsBinding.instance.removeObserver(this);
    _chromeTimer?.cancel();
    _warmTimer?.cancel();
    _passTitle?.cancel();
    unawaited(ScreenAwake.keep(false));
    _pager?.dispose();
    _readAloud.waiting.removeListener(_onWaiting);
    _readAloud.usedUp.removeListener(_onVoiceUsedUp);
    unawaited(_readAloud.stop());
    super.dispose();
  }

  /// The app went to the background (not just behind the notification
  /// shade or a system dialog, which leave the reel and its music alone).
  bool _backgrounded = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _backgrounded = true;
      // No music while the app is in the background.
      unawaited(_music.hold());
      if (_tts) {
        // Listening goes on with the screen off (see [_turnOn]): the reel
        // being heard counts when it ends, its time in the background too.
        _creditQueued();
      } else {
        _recordCurrent();
      }
      final habit = ref.read(habitProvider);
      final notifier = ref.read(habitProvider.notifier);
      if (!habit.today(DateTime.now()).meets(ref.read(settingsProvider).goal)) {
        ReminderService.instance.scheduleStreakNudge(streak: notifier.displayStreak(), freezesLeft: notifier.freezesLeft());
      }
    } else if (state == AppLifecycleState.resumed && _backgrounded) {
      _backgrounded = false;
      if (!_visible) return;
      // The time away isn't reading (the reel's time so far was counted as
      // the app left), unless it was spent listening.
      if (!_tts) _shownAt = ReaderScreen.clock();
      unawaited(_music.release());
    }
  }

  // ---------------------------------------------------------------- feed

  void _ensureSentences(BookContent book) {
    if (identical(_sentencesFor, book)) return;
    final map = <String, CardSentence>{};
    for (final c in book.chapters) {
      for (final b in c.blocks) {
        for (var i = 0; i < b.sentences.length; i++) {
          map[b.sentences[i].id] = CardSentence(b.sentences[i], b, firstInBlock: i == 0);
        }
      }
    }
    _sentences = map;
    _sentencesFor = book;
    _bodyWords = book.chapters.where((c) => c.index >= book.bodyStart).fold(0, (n, c) => n + c.wordCount);
  }

  void _ensureFeed(BookContent book, Map<int, ChapterSegments> segments, AppSettings s, BookMeta? meta) {
    // A reel holds only as much text as sits comfortably on this screen at
    // the reader's size; longer text continues on the next reel.
    final padding = MediaQuery.paddingOf(context);
    final maxReelWords = reelWordBudget(
      screen: MediaQuery.sizeOf(context),
      topInset: padding.top,
      bottomInset: padding.bottom,
      fontSize: s.fontSize,
      length: s.cardLength,
      textScale: MediaQuery.textScalerOf(context).scale(1),
    );
    final key = (segments, s.recallCards, s.reflectCards, maxReelWords);
    if (_feedKey == key) return;
    // Never under a finger: a feed that changes mid-swipe waits for the page to rest.
    if (_scrolling && _feed.isNotEmpty) {
      _feedStale = true;
      return;
    }
    final feed = buildFeed(
      book,
      segments,
      FeedOptions(
        recallCards: s.recallCards,
        reflectCards: s.reflectCards,
        // Short cards: a quick check every ~15 cards instead of ~10.
        recallEvery: s.cardLength == CardLength.snack ? 15 : 10,
        maxReelWords: maxReelWords,
      ),
      cache: _feedCache,
    );
    int index;
    if (_feed.isNotEmpty) {
      // Rebuilt (recaps arrived, the AI's cut, a new text size): the same reel.
      index = feedIndexAfterRebuild(_feed, _page, feed);
    } else {
      // Where the reader is: an explicit start (or [ReaderScreen.fromStart]:
      // the book's own text, from the beginning), or the saved position.
      final (String? anchor, int offset) = widget.startSid == ReaderScreen.fromStart
          ? (null, 0)
          : widget.startSid != null
              ? (widget.startSid, 0)
              : (meta?.positionSid, meta?.positionOffset ?? 0);
      index = feedIndexForSid(feed, anchor, offset: offset);
      // A book opened for the first time starts at its own text (the
      // introduction or first chapter), past the title page and copyright.
      if (anchor == null) index = math.max(0, feed.indexWhere((f) => f.chapterIndex >= book.bodyStart));
      _shownAt = ReaderScreen.clock(); // reading starts once there's something to read
    }
    _feed = feed;
    _feedKey = key;
    _feedStale = false;
    if (_partDwell.length > 64) _partDwell.clear();
    // The pager follows in the same frame, so no frame shows the wrong reel.
    if (_pager == null || index != _page) {
      if (_pager != null && feed.isNotEmpty) _steady = feed[index];
      _newPager(index);
    }
    _page = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeRequestAi(book);
      _keepLikedWords(book);
    });
  }

  /// A pager that starts on [page]. The page view is rebuilt on it (a new
  /// key), and the old pager is let go once that frame is done.
  void _newPager(int page) {
    final old = _pager;
    _pager = PageController(initialPage: page, keepPage: false);
    _pagerGeneration++;
    _scrolling = false;
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  (String?, int) _currentAnchor() {
    for (var i = _page; i >= 0 && i < _feed.length; i--) {
      final sid = _feed[i].anchorSid;
      if (sid != null) return (sid, _feed[i].offset ?? 0);
    }
    return (null, 0);
  }

  /// Cards between recaps and quick checks.
  int get _blockSize => ref.read(settingsProvider).cardLength == CardLength.snack ? 15 : 10;

  /// Free with the on-device model: writes the next recaps, quick checks and
  /// the chapter teaser just ahead of the reader, a block at a time.
  void _maybeRequestLocal(BookContent book) {
    if (_feed.isEmpty || !ref.read(onDeviceAiProvider.notifier).usable) return;
    // The text card on screen, or the last one before it.
    FeedItem? item;
    for (var i = _page.clamp(0, _feed.length - 1); i >= 0; i--) {
      if (_feed[i].cardIndexInChapter != null) {
        item = _feed[i];
        break;
      }
    }
    final ch = item?.chapterIndex ?? _feed[_page.clamp(0, _feed.length - 1)].chapterIndex;
    final fromCard = item?.cardIndexInChapter ?? 0;
    final seg = _segments?[ch];
    if (seg == null) return;
    final block = (ch, fromCard ~/ _blockSize);
    if (block == _localBlock) return;
    _localBlock = block;
    final length = ref.read(settingsProvider).cardLength;
    final writer = ref.read(localAiSegmenterProvider);
    void reload(bool changed) {
      if (!changed || !mounted) return;
      _localBlock = null; // look again from wherever the reader is now
      ref.invalidate(segmentsProvider((bookId: widget.bookId, length: length)));
    }

    writer.ensure(bookId: widget.bookId, book: book, seg: seg, fromCard: fromCard, length: length, every: _blockSize).then(reload);
    // In a chapter's last block, get the next chapter's teaser and first recap ready.
    final next = _segments?[ch + 1];
    if (next != null && fromCard >= seg.cards.length - _blockSize) {
      writer.ensure(bookId: widget.bookId, book: book, seg: next, fromCard: 0, length: length, every: _blockSize).then(reload);
    }
  }

  void _maybeRequestAi(BookContent book) async {
    _maybeRequestLocal(book);
    if (_feed.isEmpty) return;
    final ch = _feed[_page.clamp(0, _feed.length - 1)].chapterIndex;
    final wanted = [ch, ch + 1].where((c) => c < book.chapters.length && !_requestedAi.contains(c)).toList();
    if (wanted.isEmpty) return;
    _requestedAi.addAll(wanted);
    final changed = await ref.read(aiSegmenterProvider).ensureChapters(widget.bookId, book, wanted);
    if (changed && mounted) {
      ref.invalidate(segmentsProvider((bookId: widget.bookId, length: ref.read(settingsProvider).cardLength)));
    }
  }

  // ---------------------------------------------------------------- tracking

  int _wordsOf(FeedItem item) => item.words ?? item.card!.wordCount;

  /// The exact text on a reel (a reel may show only some lines of its sentences).
  String _reelText(FeedItem item) {
    final lines = item.lines;
    if (lines == null) return item.shownSids.map((sid) => _sentences[sid]?.sentence.text ?? '').join(' ');
    final pieces = piecesForCard(item.card!, [
      for (final sid in item.layoutSids)
        if (_sentences[sid] != null)
          (sid: sid, text: _sentences[sid]!.sentence.text, block: _sentences[sid]!.block.index, type: _sentences[sid]!.block.type),
    ]);
    return pieces.sublist(lines.from.clamp(0, pieces.length), lines.to.clamp(0, pieces.length)).map((p) => p.text).join(' ');
  }

  /// A liked reel's words, for the Profile's liked quotes.
  LikedQuote? _likedQuote(BookContent book, FeedItem item) {
    final card = item.card, sid = item.anchorSid;
    if (card == null || sid == null) return null;
    final text = _reelText(item).trim();
    if (text.isEmpty) return null;
    return LikedQuote(
      bookId: widget.bookId,
      sid: sid,
      bookTitle: book.title,
      author: book.author,
      chapterTitle: book.chapters[card.chapterIndex].title,
      text: text,
      likedAt: DateTime.now(),
    );
  }

  /// Likes in this book from before their words were kept get them now (from
  /// the reel that starts with the liked sentence, or else the one showing it).
  void _keepLikedWords(BookContent book) {
    final notebook = ref.read(notebookProvider);
    if (notebook.liked.every(notebook.likedQuotes.containsKey)) return; // all kept
    final prefix = '${widget.bookId}|';
    final quotes = <LikedQuote>[];
    for (final key in notebook.liked) {
      if (!key.startsWith(prefix) || notebook.likedQuotes.containsKey(key)) continue;
      final sid = key.substring(prefix.length);
      var i = _feed.indexWhere((f) => f.kind == CardKind.text && f.anchorSid == sid);
      if (i < 0) i = feedIndexForSid(_feed, sid);
      if (i < 0 || i >= _feed.length || _feed[i].kind != CardKind.text || !_feed[i].shownSids.contains(sid)) continue;
      final quote = _likedQuote(book, _feed[i]);
      if (quote == null) continue;
      // Liked at a time no one kept; under the key it was liked by.
      quotes.add(LikedQuote(
        bookId: quote.bookId,
        sid: sid,
        bookTitle: quote.bookTitle,
        author: quote.author,
        chapterTitle: quote.chapterTitle,
        text: quote.text,
      ));
    }
    if (quotes.isNotEmpty) ref.read(notebookProvider.notifier).keepLikedWords(quotes);
  }

  /// Ends the time on the reel on screen. A card shown as several reels
  /// (text · spotlight · text) counts once, when its last reel is left, for
  /// the reels read in this session; its credit is queued until the page
  /// rests (see [_settled]). With [counts] false (leaving after only a look)
  /// the reel's time is kept for when it's read on from.
  void _leave({bool counts = true}) {
    if (_feed.isEmpty || _page >= _feed.length) return;
    final item = _feed[_page];
    final now = ReaderScreen.clock();
    final dwell = now.difference(_shownAt).inMilliseconds;
    _shownAt = now;
    if (item.kind != CardKind.text || item.card == null) return;
    final card = item.card!;
    // Its time so far, with any from looks before.
    final here = dwell + (_partDwell.remove(item) ?? 0);
    if (!item.lastPart || !counts) {
      _partDwell[item] = here;
      return;
    }
    var total = here;
    var words = _wordsOf(item);
    for (var i = _page - 1; i >= 0 && identical(_feed[i].card, card); i--) {
      final earlier = _partDwell.remove(_feed[i]);
      if (earlier == null) continue; // not read in this session
      total += earlier;
      words += _wordsOf(_feed[i]);
    }
    if (total < 300) return;
    _credits.add((words: words, dwellMs: total, cardRef: '${widget.bookId.substring(0, 12)}:${card.startSid}'));
  }

  /// Credits the reading time queued so far: today's goal, the streak, the
  /// words read in this book, and this session's card in the feed. A card
  /// read too fast for reading (see `evaluateDwell`) counts toward none of
  /// them; only the place in the book moves on. Returns the record that met
  /// the goal.
  CardRecord? _creditQueued() {
    if (_credits.isEmpty) return null;
    final queued = [..._credits];
    _credits.clear();
    CardRecord? met;
    var words = 0;
    var skimmed = 0;
    for (final c in queued) {
      final r = _habit.recordCard(words: c.words, dwellMs: c.dwellMs, bookId: widget.bookId, cardRef: c.cardRef);
      if (r.goalJustMet) met = r;
      if (!r.verified) {
        if (!r.again) skimmed++;
        continue;
      }
      words += c.words;
      final meta = _meta;
      if (meta != null) {
        _sessions.record(
          bookId: widget.bookId,
          title: meta.title,
          author: meta.author,
          dwellMs: (r.minutes * 60000).round(),
          progress: meta.progress,
        );
      }
    }
    if (words > 0) _library.addWordsRead(widget.bookId, words, before: _wordsReadBefore());
    if (skimmed > 0 && mounted && _visible) _skimmedNotice();
    return met;
  }

  /// Words in the book's own text (the front matter left out).
  int _bodyWords = 0;

  /// For a book opened before words read were kept: an estimate from how
  /// far its reader had got.
  int _wordsReadBefore() => ((_meta?.progress ?? 0) * _bodyWords).round();

  /// The share of the book really read: words read over its words.
  double _readShare() {
    final meta = _library.byId(widget.bookId);
    if (meta == null || _bodyWords <= 0) return 1;
    return ((meta.wordsRead ?? _wordsReadBefore()) / _bodyWords).clamp(0.0, 1.0);
  }

  /// Saves the place in the book (the reel on screen, or the text before it).
  /// A look at a saved reel leaves the place where it was.
  void _savePosition(BookContent book) {
    if (widget.peek || _feed.isEmpty) return;
    final item = _feed[_page.clamp(0, _feed.length - 1)];
    if (item.kind != CardKind.text || item.card == null) return;
    final anchor = item.anchorSid ?? item.card!.startSid;
    final at = (anchor, item.offset ?? 0);
    if (at == _savedAt) return;
    _savedAt = at;
    _library.updatePosition(widget.bookId, sid: anchor, offset: at.$2, progress: progressAt(book, anchor));
  }

  /// Leaving the reader or the app, or switching tabs: the reel on screen
  /// counts now, with anything still queued, if reels were read in this
  /// visit (a look at the reel the book opened on counts nothing). [deferred]
  /// when providers can't be changed yet (while the reader is torn down).
  void _recordCurrent({bool deferred = false}) {
    _leave(counts: _movedThisVisit);
    if (deferred) {
      if (_credits.isNotEmpty) scheduleMicrotask(_creditQueued);
    } else {
      _creditQueued();
    }
  }

  /// A swipe moved to another reel: only what the next frame needs happens
  /// here (the new reel starts its reveal); the rest waits for [_settled].
  void _onPageChanged(int index) {
    _leave();
    _movedThisVisit = true;
    _page = index;
    _shownAt = ReaderScreen.clock();
    // A tick under the thumb; none when the reel turned on its own.
    if (!_autoTurn) Haptics.tick();
    _autoTurn = false;
    if (_feed[index].kind == CardKind.text) _textCardsThisSession++;
    setState(() {});
  }

  /// The page came to rest: credit the reels read, save the place, and do
  /// what the reel on screen asks for, between swipes rather than during one.
  void _settled(BookContent book, BookMeta? meta) {
    if (!mounted || _feed.isEmpty) return;
    _autoTurn = false;
    final met = _creditQueued();
    _savePosition(book);
    final item = _feed[_page.clamp(0, _feed.length - 1)];
    final settings = ref.read(settingsProvider);
    if (item.kind == CardKind.text && item.card != null) {
      if (!settings.goalSetupDone && !_goalSetupAsked && _textCardsThisSession >= 4) {
        _goalSetupAsked = true;
        showGoalSetup(_ui);
      }
      if (_tts && !identical(_spoken, item)) _speak(item);
    } else if (_tts) {
      // A reel without words to read aloud (a chapter's title, a recap, a
      // question): the reel before stops being read, and listening carries
      // on from the next reel with words. A chapter's title is passed after
      // a moment, so listening hands-free goes on into the chapter.
      if (_spoken != null) {
        _spoken = null;
        unawaited(_readAloud.stop());
        _music.duck(false);
      }
      _passTitle?.cancel();
      if (item.kind == CardKind.chapterTitle) {
        final page = _page;
        _passTitle = Timer(ReaderScreen.passTitleAfter, () {
          if (_page == page) _turnOn();
        });
      } else {
        // A recap, a question or the end waits for you: the screen may time
        // out again until reading aloud goes on.
        unawaited(ScreenAwake.keep(false));
      }
    }
    _maybeRequestAi(book);
    // The end: it counts as finished only when most of it was really read
    // (and not from a look at a saved reel, which leaves the book as it was).
    if (!widget.peek && item.kind == CardKind.milestone && _readShare() >= finishedShare && _library.markFinished(widget.bookId)) {
      _habit.bookFinished();
      final api = ref.read(apiProvider);
      if (api.enabled) unawaited(api.bookFinished(book.title).catchError((_) {}));
    }
    if (met != null) _celebrate(met, book);
    if (_feedStale) setState(() {});
  }

  /// Today's goal is met: a toast that leaves on its own (reading goes on
  /// undisturbed), with the full celebration a tap away.
  void _celebrate(CardRecord record, BookContent book) {
    ReminderService.instance.cancelStreakNudge();
    Haptics.success();
    final left = _habit.freezesLeft();
    final best = ref.read(habitProvider).streak.best;
    showKitToast(
      _ui,
      record.milestone != null
          ? tr('{n}-day streak! Goal done', {'n': record.milestone})
          : record.freezesUsed > 0
              ? left == 0
                  ? tr('Goal done. A freeze kept your {n}-day streak (more on Monday)', {'n': record.streak})
                  : trn(left, 'Goal done. A freeze kept your {streak}-day streak ({n} left this week)',
                      'Goal done. A freeze kept your {streak}-day streak ({n} left this week)', {'streak': record.streak})
              : record.restartedFrom != null
                  ? tr('Goal done: a new streak begins. Your best stays {n} days', {'n': best})
                  : tr('Goal done · {n}-day streak', {'n': record.streak}),
      emoji: record.freezesUsed > 0 && record.milestone == null ? '🧊' : (record.restartedFrom != null ? '🌱' : '🔥'),
      actionLabel: tr('See'),
      onAction: () => _showSessionComplete(record, book),
      duration: const Duration(seconds: 3),
    );
  }

  Future<void> _showSessionComplete(CardRecord record, BookContent book) async {
    if (!mounted) return;
    final today = ref.read(habitProvider).today(DateTime.now());
    final idea = _ideaOfTheDay();
    final choice = await showSessionComplete(
      _ui,
      cards: today.verifiedCards,
      minutes: today.minutes,
      words: today.words,
      streak: record.streak,
      milestone: record.milestone,
      ideaOfTheDay: idea,
      ideaSource: idea == null ? null : '${book.author}, ${book.title}',
    );
    if (!mounted) return;
    switch (choice) {
      case SessionChoice.share:
        await showShareSheet(
          _ui,
          goalShare(
            habit: ref.read(habitProvider),
            streak: record.streak,
            milestone: record.milestone,
            bookTitle: book.title,
            bookProgress: _meta?.progress ?? 0,
            now: DateTime.now(),
          ),
        );
      case SessionChoice.done:
        context.go('/journal');
      case SessionChoice.keepReading:
      case null:
        break;
    }
  }

  String? _ideaOfTheDay() {
    final notebook = ref.read(notebookProvider);
    final today = dateKey(DateTime.now());
    final h = notebook.highlights
        .where((h) => h.bookId == widget.bookId && dateKey(h.createdAt) == today)
        .firstOrNull;
    if (h != null) return h.text;
    for (var i = _page; i >= 0 && i > _page - 12; i--) {
      final card = _feed[i].card;
      if (card != null && card.keySids.isNotEmpty) return _sentences[card.keySids.first]?.sentence.text;
    }
    return null;
  }

  /// The texts of the next [count] reels that have words (looking a few
  /// reels on), to make their audio early.
  List<String> _reelTextsAhead(int from, {int count = 2}) => [
        for (var i = from + 1; i < _feed.length && i <= from + count + 4; i++)
          if (_feed[i].kind == CardKind.text && _feed[i].card != null) _reelText(_feed[i]),
      ].take(count).toList();

  /// The text of the reel with words before [from], if one is near.
  String? _reelTextBehind(int from) {
    for (var i = from - 1; i >= 0 && i >= from - 4; i--) {
      if (_feed[i].kind == CardKind.text && _feed[i].card != null) return _reelText(_feed[i]);
    }
    return null;
  }

  void _speak(FeedItem item) {
    _spoken = item;
    final text = _reelText(item);
    _music.duck(true);
    unawaited(ScreenAwake.keep(true));
    // The next two reels and the one before are made ready while this one plays.
    _readAloud.speak(
      text,
      ahead: _reelTextsAhead(_page),
      behind: _reelTextBehind(_page),
      onDone: () {
        _music.duck(false);
        _turnOn();
      },
      // A word pronounced over it, or audio that won't play: listening stops
      // (the music comes back up), rather than hanging on silently.
      onStopped: (why) {
        _music.duck(false);
        if (!mounted || !_tts) return;
        _spoken = null;
        unawaited(ScreenAwake.keep(false));
        setState(() => _tts = false);
        // Which voice failed, and the way on: the phone's voice reads now.
        if (why == SpeechStopped.naturalFailed) {
          showKitToast(_ui, tr('The natural voice stopped'), icon: Icons.volume_off_rounded, actionLabel: tr('Use the phone’s voice'), onAction: () {
            if (mounted && !_tts) _toggleTts();
          });
        } else if (why == SpeechStopped.failed) {
          showKitError(_ui, tr('The phone’s voice couldn’t read this. Check its text-to-speech in the phone’s settings.'));
        }
      },
    );
  }

  // ---------------------------------------------------------------- actions

  void _share(BookContent book, BookMeta? meta, FeedItem item) {
    final card = item.card;
    if (card == null) return;
    showShareSheet(
      _ui,
      QuoteShare(
        // The reel as it shows: its words, your highlights in their colours
        // and its emphasis in bold (a spotlight reel, its line).
        sentences: [_reelText(item)],
        runs: _reelRuns(item),
        bookTitle: book.title,
        author: book.author,
        publicDomain: meta?.isPublicDomain ?? false,
        chapter: book.chapters[card.chapterIndex].title,
      ),
    );
  }

  /// The words on a reel as it shows them, line by line (a space between
  /// lines): highlighted stretches with their colour, emphasised lines bold.
  List<QuoteRun> _reelRuns(FeedItem item) {
    final card = item.card!;
    final notebook = ref.read(notebookProvider);
    final List<LyricPiece> pieces;
    if (item.spotlight) {
      final sid = item.shownSids.first;
      final text = _sentences[sid]?.sentence.text ?? '';
      pieces = [LyricPiece(text: text, sid: sid, level: 3, start: 0, end: text.length, blockType: BlockType.paragraph)];
    } else {
      final all = piecesForCard(card, [
        for (final sid in item.layoutSids)
          if (_sentences[sid] != null)
            (sid: sid, text: _sentences[sid]!.sentence.text, block: _sentences[sid]!.block.index, type: _sentences[sid]!.block.type),
      ]);
      final r = item.lines;
      pieces = limitEmphasis(r == null ? all : all.sublist(r.from.clamp(0, all.length), r.to.clamp(0, all.length)));
    }
    // The author's stress, as on the reel (bold on the card too).
    final lexicon = ref.read(lexiconProvider).value ?? Lexicon.empty;
    final stress = item.spotlight ? const <List<({int start, int end})>>[] : reelStress(pieces, isWord: lexicon.isEmpty ? null : (w) => lexicon.zipf(w) != null);
    final runs = <QuoteRun>[];
    void add(String text, {int? highlight, required bool emphasis}) {
      final last = runs.isEmpty ? null : runs.last;
      if (last != null && last.text != ' ' && last.highlight == highlight && last.emphasis == emphasis) {
        runs[runs.length - 1] = QuoteRun(last.text + text, highlight: highlight, emphasis: emphasis);
      } else {
        runs.add(QuoteRun(text, highlight: highlight, emphasis: emphasis));
      }
    }

    for (final (i, p) in pieces.indexed) {
      if (runs.isNotEmpty) runs.add(const QuoteRun(' '));
      final bold = p.level > 1;
      final stressed = [for (final r in i < stress.length ? stress[i] : const <({int start, int end})>[]) (from: p.start + r.start, to: p.start + r.end)];
      final sentence = _sentences[p.sid]?.sentence.text;
      if (sentence == null || p.end > sentence.length || p.start < 0 || sentence.substring(p.start, p.end) != p.text) {
        runs.add(QuoteRun(p.text, emphasis: bold));
        continue;
      }
      final marks = <({int from, int to, int color})>[];
      for (final h in notebook.highlightsIn(widget.bookId, p.sid)) {
        final span = h.spanIn(p.sid, sentence.length);
        if (span == null || math.min(span.to, p.end) <= math.max(span.from, p.start)) continue;
        final m = (from: math.max(span.from, p.start), to: math.min(span.to, p.end), color: h.color);
        // Overlapping highlights: the first one shows.
        if (marks.any((o) => m.from < o.to && m.to > o.from)) continue;
        marks.add(m);
      }
      final cuts = {p.start, p.end, for (final m in marks) ...[m.from, m.to], for (final r in stressed) ...[r.from, r.to]}.toList()..sort();
      for (var k = 0; k + 1 < cuts.length; k++) {
        final a = cuts[k], b = cuts[k + 1];
        if (a < p.start || b > p.end || b <= a) continue;
        final mark = marks.where((m) => m.from <= a && m.to >= b).firstOrNull;
        add(sentence.substring(a, b), highlight: mark?.color, emphasis: bold || stressed.any((r) => r.from <= a && r.to >= b));
      }
    }
    return runs;
  }

  /// Likes or unlikes the reel; an unlike can be taken back (its words are
  /// kept until then, for the Profile's liked quotes).
  void _toggleLike(BookContent book, FeedItem item) {
    final sid = item.anchorSid;
    if (sid == null) return;
    final notebook = ref.read(notebookProvider.notifier);
    final quote = ref.read(notebookProvider).likedQuotes['${widget.bookId}|$sid'];
    final liked = notebook.toggleLike(widget.bookId, sid, quote: () => _likedQuote(book, item));
    if (liked) return;
    showUndoToast(_ui, tr('Removed from liked'), icon: Icons.favorite_border_rounded,
        onUndo: () => notebook.like(widget.bookId, sid, quote: quote ?? _likedQuote(book, item)));
  }

  void _toggleSave(BookContent book, FeedItem item) {
    final card = item.card;
    if (card == null) return;
    final notebook = ref.read(notebookProvider.notifier);
    final before = ref.read(notebookProvider).saved;
    final was = before.indexWhere((x) => x.bookId == widget.bookId && x.startSid == item.anchorSid);
    final saved = notebook.toggleSaved(SavedCard(
      id: notebook.newId(),
      bookId: widget.bookId,
      bookTitle: book.title,
      author: book.author,
      chapterTitle: book.chapters[card.chapterIndex].title,
      startSid: item.anchorSid!,
      text: [for (final sid in item.shownSids) _sentences[sid]?.sentence.text ?? ''].join(' '),
      createdAt: DateTime.now(),
    ));
    Haptics.tap();
    // A saved line from a public-domain book goes on the session's card.
    if (saved && (_meta?.isPublicDomain ?? false)) {
      _sessions.quote(widget.bookId, [for (final sid in item.shownSids) _sentences[sid]?.sentence.text ?? ''].join(' '));
    }
    if (!saved && was >= 0) {
      final removed = before[was];
      showUndoToast(_ui, tr('Removed from saved'), icon: Icons.bookmark_remove_rounded, onUndo: () => notebook.restoreSaved(removed, was));
      return;
    }
    // The next step, one tap away: the reel in the Notebook.
    showKitToast(
      _ui,
      tr('Saved to your Notebook 🔖'),
      icon: Icons.bookmark_rounded,
      actionLabel: tr('View'),
      onAction: () => context.go('/notebook?tab=saved&at=${DateTime.now().millisecondsSinceEpoch}'),
    );
  }

  /// A highlight's range is being adjusted: the page holds still.
  void _setSelecting(bool on) {
    if (_selecting != on && mounted) setState(() => _selecting = on);
    // The tabs hold still while a highlight's handles are dragged.
    if (!widget.peek) _tabLock.set(on);
  }

  late final TabSwipeLock _tabLock;

  void _toggleTts() {
    setState(() => _tts = !_tts);
    if (_tts && _feed[_page].card != null) {
      _speak(_feed[_page]);
    } else {
      _spoken = null;
      _passTitle?.cancel();
      unawaited(_readAloud.stop());
      unawaited(ScreenAwake.keep(false));
      _music.duck(false);
    }
  }

  /// Listening hands-free, on to the next reel: animated while it's in
  /// sight; at once while the app is in the background, where there are no
  /// frames to animate with, so listening carries on with the screen off.
  void _turnOn() {
    final pager = _pager;
    if (!mounted || !_tts || pager == null || !pager.hasClients) return;
    if (_page >= _feed.length - 1) {
      _toggleTts(); // the end: nothing more to read, listening stops
      return;
    }
    _autoTurn = true;
    if (SchedulerBinding.instance.framesEnabled) {
      pager.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      pager.jumpToPage(_page + 1);
    }
  }

  Future<void> _editNote(Highlight h) async {
    if (!mounted) return;
    final note = await showKitPrompt(_ui, title: tr('Note'), message: h.text, hint: tr('Your thoughts…'), initial: h.note ?? '', maxLines: 4);
    if (note != null) ref.read(notebookProvider.notifier).updateHighlight(h.copyWith(note: note));
  }

  Future<void> _openContents(BookContent book) async {
    final current = _feed.isNotEmpty ? _feed[_page].chapterIndex : -1;
    final wpm = ref.read(habitProvider).wpm;
    final chapter = await showKitSheet<int>(
      _ui,
      title: tr('Contents'),
      subtitle: book.title,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      builder: (context) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final c in book.chapters)
          KitRow(
            title: c.title,
            subtitle: c.index < book.bodyStart ? tr('Front matter') : tr('~{n} min', {'n': (c.wordCount / wpm).ceil()}),
            selected: c.index == current,
            chevron: false,
            onTap: () => Navigator.of(context).pop(c.index),
          ),
      ]),
    );
    if (chapter == null) return;
    final index = _feed.indexWhere((f) => f.kind == CardKind.chapterTitle && f.chapterIndex == chapter);
    if (index >= 0) _pager?.jumpToPage(index);
  }

  Future<void> _openPageMode(BookContent book, AppSettings s, ReadingTheme theme) async {
    _recordCurrent();
    final item = _feed[_page];
    // Over the whole app (no tab bar over the page), like any page.
    final sid = await Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(
      builder: (_) => PageModeView(
        book: book,
        chapterIndex: item.chapterIndex,
        anchorSid: _currentAnchor().$1,
        settings: s,
        theme: theme,
      ),
    ));
    _shownAt = ReaderScreen.clock();
    if (sid != null && mounted) _pager?.jumpToPage(feedIndexForSid(_feed, sid));
  }

  /// Five things, in one sheet (long press on empty space, or the rail's last
  /// button): contents, page mode, gestures, settings, and "this cut feels
  /// wrong". Pictures and music are in the controls on the reel, the goal on
  /// the rail.
  Future<void> _options(BookContent book, AppSettings s, ReadingTheme theme) async {
    final choice = await showKitSheet<String>(
      _ui,
      title: book.title,
      subtitle: book.author,
      builder: (context) {
        void pick(String v) => Navigator.of(context).pop(v);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          KitGroup(children: [
            KitRow(icon: Icons.format_list_bulleted_rounded, title: tr('Contents'), onTap: () => pick('toc')),
            KitRow(icon: Icons.chrome_reader_mode_rounded, title: tr('Page mode'), subtitle: tr('Read the chapter as one page'), onTap: () => pick('page')),
            KitRow(icon: Icons.touch_app_rounded, title: tr('Gestures'), onTap: () => pick('gestures')),
            KitRow(icon: Icons.settings_rounded, title: tr('Settings'), onTap: () => pick('settings')),
          ]),
          KitGroup(divided: true, children: [
            KitRow(icon: Icons.content_cut_rounded, title: tr('This cut feels wrong'), chevron: false, onTap: () => pick('report')),
          ]),
        ]);
      },
    );
    if (!mounted) return;
    switch (choice) {
      case 'toc':
        _openContents(book);
      case 'page':
        _openPageMode(book, s, theme);
      case 'gestures':
        ref.read(settingsProvider.notifier).update((x) => x.copyWith(gestureTutorialSeen: false));
      case 'settings':
        context.push('/settings');
      case 'report':
        await _reportCut(book, s);
    }
  }

  /// "This cut feels wrong": what felt off about this reel, kept on the phone
  /// and sent to us with the next sync. A reel too long or too short can
  /// change the card length here and now.
  Future<void> _reportCut(BookContent book, AppSettings s) async {
    final item = _feed[_page];
    final result = await showCutReportSheet(_ui, length: s.cardLength);
    if (result == null || !mounted) return;
    final (problem, step) = result;
    final card = item.card;
    final shown = card == null ? const <String>[] : item.shownSids;
    final publicDomain = _library.byId(widget.bookId)?.isPublicDomain ?? false;
    ref.read(cutReportsProvider.notifier).add(CutReport(
          bookId: widget.bookId,
          bookTitle: book.title,
          chapter: item.chapterIndex + 1,
          startSid: shown.firstOrNull ?? '',
          endSid: shown.lastOrNull ?? '',
          source: (_segments?[item.chapterIndex]?.source ?? SegmentSource.rules).name,
          length: s.cardLength.name,
          at: DateTime.now(),
          problem: problem,
          // The words only of a book that's anyone's to read.
          text: publicDomain && card != null ? _reelText(item).trim() : '',
        ));
    if (step != 0) {
      final next = CardLength.values[(s.cardLength.index + step).clamp(0, CardLength.values.length - 1)];
      ref.read(settingsProvider.notifier).update((x) => x.copyWith(cardLength: next));
    }
    Haptics.success();
    showKitToast(
      _ui,
      step < 0
          ? tr('Thanks. Shorter cards from here on')
          : step > 0
              ? tr('Thanks. Longer cards from here on')
              : ref.read(apiProvider).enabled
                  ? tr('Thanks. Your report is on its way to us')
                  : tr('Thanks. It goes with your next feedback from Settings'),
      emoji: '✂️',
    );
  }

  /// Pictures from your phone to read on (several at once): kept by the app,
  /// in the row from now on, and the first one on screen now.
  Future<void> _addPictures() async {
    final added = await addPicturesFromPhone(_ui, ref);
    if (added == null || added.isEmpty || !mounted) return;
    await ref.read(backdropsProvider.future);
    if (mounted) await _setBackdrop(Backdrop.file(added.first));
  }

  /// One of your pictures, taken out of the app (not off the phone).
  Future<void> _removePicture(Backdrop b) async {
    final file = b.file;
    if (file == null) return;
    Haptics.press();
    final ok = await showKitConfirm(
      _ui,
      title: tr('Remove this picture?'),
      message: tr('It’s removed from Cloro, not from your phone.'),
      confirm: tr('Remove'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await UserPictures.remove(file);
    if (!mounted) return;
    ref.invalidate(backdropsProvider);
    final all = await ref.read(backdropsProvider.future);
    if (mounted && b == _backdrop) await _setBackdrop(pickBackdrop(all, lastId: b.id, random: backdropRandom));
  }

  /// The note box: an empty page for your own thoughts on this reel, kept in
  /// the Notebook with the passage it was written on.
  Future<void> _writeThought(BookContent book, FeedItem item) async {
    final text = await showKitPrompt(_ui, title: tr('Your thoughts'), hint: tr('What does this make you think?'), maxLines: 6);
    if (text == null || text.trim().isEmpty || !mounted) return;
    ref.read(notebookProvider.notifier).addReflection(
          bookTitle: book.title,
          chapterTitle: book.chapters[item.chapterIndex].title,
          text: text,
          quote: _reelText(item),
        );
    showKitToast(_ui, tr('Saved to your Notebook'), emoji: '📝', actionLabel: tr('View'), onAction: () {
      context.go('/notebook?tab=reflections&at=${DateTime.now().millisecondsSinceEpoch}');
    });
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final paperTheme = ReadingTheme.of(effectiveReadingTheme(settings, MediaQuery.platformBrightnessOf(context)));
    _segments = ref.watch(segmentsProvider((bookId: widget.bookId, length: settings.cardLength))).value ?? _segments;
    // A random picture for this book (never the one shown last).
    final backdrops = ref.watch(backdropsProvider).value;
    if (backdrops != null && _backdrop == null) {
      final first = _backdrop = pickBackdrop(backdrops, lastId: settings.lastBackdrop, random: backdropRandom);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(settingsProvider.notifier).update((x) => x.copyWith(lastBackdrop: first.id));
      });
    }
    // A picture shows once its colours are measured; one that can't be read gives way to the plain page.
    final lookAsync = _backdrop?.source == null ? null : ref.watch(pictureLookProvider(pictureLookKey(_backdrop!.source!, MediaQuery.sizeOf(context))));
    final look = lookAsync?.value;
    final backdrop = lookAsync != null && lookAsync.hasError ? Backdrop.paper : (_backdrop ?? Backdrop.paper);
    final readingTheme = readingThemeForPalette(paletteFor(backdrop, look), paperTheme);
    final backdropReady = _backdrop != null && (lookAsync == null || look != null || lookAsync.hasError);
    final meta = ref.watch(libraryProvider).where((b) => b.id == widget.bookId).firstOrNull;
    _meta = meta;
    final contentAsync = ref.watch(bookContentProvider(widget.bookId));
    // How Claude's cuts are doing, for the chapter cards (paid plans).
    _aiStatus = ref.watch(aiCutStatusProvider);
    _aiAllowance = settings.tier.paid && _aiStatus.quotaReached ? ref.watch(aiAllowanceProvider).value : null;
    final segmentsAsync = ref.watch(segmentsProvider((bookId: widget.bookId, length: settings.cardLength)));
    final lexicon = ref.watch(lexiconProvider).value ?? Lexicon.empty;

    Widget body;
    final error = contentAsync.error ?? segmentsAsync.error;
    if (error != null) {
      // In words, with every way on: again, the Library, remove it, tell us.
      body = _OpenFailed(
        title: meta?.title,
        color: readingTheme.text,
        onRetry: () {
          ref.invalidate(bookContentProvider(widget.bookId));
          ref.invalidate(segmentsProvider((bookId: widget.bookId, length: settings.cardLength)));
        },
        onLibrary: () => context.go('/library'),
        onRemove: meta == null
            ? null
            : () {
                final library = ref.read(libraryProvider.notifier);
                final removed = library.takeOut(meta.id);
                if (removed == null) return;
                context.go('/library');
                showUndoToast(_ui, tr('“{title}” removed', {'title': meta.title}),
                    icon: Icons.delete_outline_rounded, onUndo: () => library.putBack(removed), onDone: () => library.forget(removed.id));
              },
        onReport: () => showFeedbackSheet(context, kind: FeedbackKind.problem, message: 'A book won’t open: “${meta?.title ?? widget.bookId}”\n$error'),
      );
    } else if (contentAsync.value == null || segmentsAsync.value == null || !backdropReady) {
      // What's happening, not a bare spinner: opening it, then cutting it into cards.
      body = _Opening(
        title: meta?.title,
        cutting: contentAsync.value != null && segmentsAsync.value == null,
        color: readingTheme.text,
      );
    } else {
      final book = contentAsync.value!;
      _ensureSentences(book);
      _ensureFeed(book, segmentsAsync.value!, settings, meta);
      if (!_voiceChecked) {
        _voiceChecked = true;
        // The book's fonts: on-device guess now, the AI's choice on paid tiers.
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(bookVoiceProvider).ensure(widget.bookId, book));
      }
      final type = BookType(voiceByName(meta?.voice), settings);
      body = _buildReader(book, meta, settings, readingTheme, type, lexicon, backdrops ?? const [], backdrop, paperTheme);
    }

    // The reader wears the picture on screen: its sheets, menus and controls
    // follow its light or dark text, whatever the app's own theme is.
    final theme = cachedAppTheme(
      ('reader', backdrop.id, look?.palette, paperTheme, settings.animatedBackground),
      () => Kit.forBackdrop(backdrop, paperTheme, look: look, motion: settings.animatedBackground),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: readingTheme.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Theme(
        data: theme,
        child: Builder(builder: (context) {
          _themed = context;
          return _scaffold(backdropReady ? backdrop : Backdrop.paper, look, settings, paperTheme, readingTheme, body);
        }),
      ),
    );
  }

  Widget _scaffold(Backdrop backdrop, PictureLook? look, AppSettings settings, ReadingTheme paperTheme, ReadingTheme readingTheme, Widget body) {
    return Scaffold(
        backgroundColor: paperTheme.background,
        body: Stack(children: [
          // The picture or scene; crossfades when another is picked.
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              child: Stack(key: ValueKey(backdrop.id), fit: StackFit.expand, children: [
                // Still while reels scroll (a scene repaints only its own slow motion).
                BackdropView(
                  backdrop: backdrop,
                  look: look,
                  animate: settings.animatedBackground,
                  paperColor: paperTheme.background,
                ),
                // The calibrated shade: stays put while reels move.
                if (readingTheme.scrim != null)
                  IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: readingTheme.scrim))),
              ]),
            ),
          ),
          Positioned.fill(child: body),
          // A look at a saved reel: the way back, always in sight.
          if (widget.peek)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 14,
              left: 8,
              child: _PeekBack(label: widget.peekLabel, color: readingTheme.text, shadows: readingTheme.textShadows),
            ),
        ]),
    );
  }

  Widget _buildReader(BookContent book, BookMeta? meta, AppSettings s, ReadingTheme t, BookType type, Lexicon lexicon,
      List<Backdrop> backdrops, Backdrop backdrop, ReadingTheme paper) {
    final notebook = ref.watch(notebookProvider);
    final habit = ref.watch(habitProvider);
    final today = habit.today(DateTime.now());
    final goal = s.goal;
    final padding = MediaQuery.paddingOf(context);
    final chromeColor = t.text;
    // The rail and the music sit above the tab bar while it shows, and glide
    // down into its room as it hides.
    final lift = widget.embedded && _chrome ? KitNavBar.reservedHeight - 10 : 0.0;
    final glide = Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 320);
    final current = _feed.isEmpty ? null : _feed[_page.clamp(0, _feed.length - 1)];
    final goalMet = today.meets(goal);

    // A pager rebuilt from scratch (after a spinner, say) starts on the reel the reader is on.
    if (_pager == null || (!_pager!.hasClients && _pager!.initialPage != _page)) _newPager(_page);
    // Any touch while the controls show keeps them up a little longer.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (_chrome) _setChrome(true);
      },
      child: Stack(children: [
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          // The page view's own scrolling (not a reel's text scrolling inside it).
          if (n.depth != 0) return false;
          if (n is ScrollStartNotification) {
            _scrolling = true;
          } else if (n is ScrollEndNotification) {
            _scrolling = false;
            _settled(book, meta);
          }
          return false;
        },
        child: PageView.builder(
          key: ValueKey(_pagerGeneration),
          controller: _pager,
          scrollDirection: Axis.vertical,
          physics: _selecting ? const NeverScrollableScrollPhysics() : const _ReelPagePhysics(),
          itemCount: _feed.length,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, i) => _buildItem(book, meta, s, t, type, lexicon, notebook, _feed[i], i == _page, padding),
        ),
      ),
      // Today's goal as one thin line that fills as you read: always there,
      // never in the way. While a reel is being turned into audio to read
      // aloud, a progress bar takes its place.
      Positioned(
        top: padding.top + 6,
        left: 16,
        right: 16,
        child: SpeechProgress(
          waiting: _readAloud.waiting,
          // With the controls up, the chapter's name is there: the rail's
          // Listen button says it instead.
          showLabel: !_chrome,
          color: railTone(chromeColor, Kit.activityTone(dark: t.isDark)),
          track: chromeColor.withValues(alpha: 0.22),
          ink: chromeColor,
          shadows: t.textShadows,
          // Blue as it fills, green once met (mixed with the text colour, so
          // it shows on any picture).
          child: _GoalLine(
            counted: today.verifiedCards,
            progress: today.progress(goal),
            color: railTone(chromeColor, goalMet ? Kit.growthTone(dark: t.isDark) : Kit.activityTone(dark: t.isDark)),
            track: chromeColor.withValues(alpha: 0.22),
          ),
        ),
      ),
      // With the controls, at the top: the pictures to read on.
      if (backdrops.isNotEmpty)
        Positioned(
          top: padding.top + 14 + (widget.peek ? _PeekBack.height + 4 : 0),
          left: 0,
          right: 0,
          child: FadeChrome(
            visible: _chrome,
            slide: const Offset(0, -0.25),
            child: BackdropStrip(
              backdrops: backdrops,
              selected: backdrop,
              ink: chromeColor,
              paperColor: paper.background,
              onPick: _setBackdrop,
              onAdd: _addPictures,
              onRemove: _removePicture,
            ),
          ),
        ),
      // With the controls, at the bottom (where a reel's account line would
      // be), beside the rail: the book, the chapter you're in, the music.
      AnimatedPositioned(
        duration: glide,
        curve: Curves.easeOutCubic,
        left: s.leftHanded ? 72 : 16,
        right: s.leftHanded ? 16 : 72,
        bottom: padding.bottom + 22 + lift,
        child: FadeChrome(
          visible: _chrome,
          slide: const Offset(0, 0.5),
          child: _NowBar(
            book: meta,
            chapter: current == null ? book.title : chapterName(book.chapters[current.chapterIndex].title),
            color: chromeColor,
            shadows: t.textShadows,
          ),
        ),
      ),
      if (!s.gestureTutorialSeen && _feed.isNotEmpty)
        Positioned.fill(
          child: _GestureGuide(
            onDone: () => ref.read(settingsProvider.notifier).update((x) => x.copyWith(gestureTutorialSeen: true)),
          ),
        ),
    ]),
    );
  }

  Widget _buildItem(BookContent book, BookMeta? meta, AppSettings s, ReadingTheme t, BookType type, Lexicon lexicon,
      NotebookState notebook, FeedItem item, bool active, EdgeInsets padding) {
    final card = _card(book, meta, s, t, type, lexicon, notebook, item, active, padding);
    if (item.kind == CardKind.text) return card;
    // Chapter, recap, quiz and other cards: the same empty-space gestures.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => _setChrome(!_chrome),
      onLongPress: () => _options(book, s, t),
      child: card,
    );
  }

  Widget _card(BookContent book, BookMeta? meta, AppSettings s, ReadingTheme t, BookType type, Lexicon lexicon,
      NotebookState notebook, FeedItem item, bool active, EdgeInsets padding) {
    final today = ref.read(habitProvider).today(DateTime.now());
    switch (item.kind) {
      case CardKind.text:
        final card = item.card!;
        return PostCard(
          key: ValueKey('${item.anchorSid}-${item.lines?.from}-${item.spotlight}-${s.cardLength.name}'),
          card: card,
          sentences: [for (final sid in item.layoutSids) if (_sentences[sid] != null) _sentences[sid]!],
          lines: item.lines,
          spotlight: item.spotlight,
          type: type,
          settings: s,
          theme: t,
          lexicon: lexicon,
          active: active,
          animateIn: !identical(item, _steady),
          // Likes and saves belong to the reel on screen (the card, or one part of it).
          liked: notebook.liked.contains('${widget.bookId}|${item.anchorSid}'),
          saved: notebook.isSaved(widget.bookId, item.anchorSid!),
          listening: _tts,
          preparing: _tts && _preparing,
          highlightsIn: (sid) => notebook.highlightsIn(widget.bookId, sid),
          onCreateHighlight: (sentence) => ref
              .read(notebookProvider.notifier)
              .addHighlight(bookId: widget.bookId, bookTitle: book.title, sid: sentence.id, text: sentence.text),
          onSaveHighlight: (h, absorbed) {
            ref.read(notebookProvider.notifier).saveHighlight(h, absorbed: absorbed);
            if (_meta?.isPublicDomain ?? false) _sessions.quote(widget.bookId, h.text);
          },
          onRemoveHighlight: (id) {
            final notebook = ref.read(notebookProvider.notifier);
            final removed = notebook.removeHighlight(id);
            if (removed == null) return;
            showUndoToast(_ui, tr('Highlight removed'), icon: Icons.format_color_reset_rounded, onUndo: () => notebook.restoreHighlight(removed.$1, removed.$2));
          },
          onNoteHighlight: _editNote,
          onSelecting: _setSelecting,
          streak: ref.read(habitProvider.notifier).displayStreak(),
          goalLabel: s.goal.unit == GoalUnit.cards
              ? '${today.verifiedCards}/${s.goal.dailyTarget}'
              : '${today.minutes.floor()}/${s.goal.dailyTarget}m',
          goalDone: today.meets(s.goal),
          onStreak: () => showStreakSheet(_ui),
          onGoal: () => showGoalSheet(_ui),
          onOptions: () => _options(book, s, t),
          onTapEmpty: () => _setChrome(!_chrome),
          // In the Reading tab the tab bar shows with the controls: keep the rail above it.
          railLift: widget.embedded && _chrome ? KitNavBar.reservedHeight - 10 : 0.0,
          onLongPressEmpty: () => _options(book, s, t),
          onTapWord: (word, sentence) {
            final meaning = card.hardWords
                .where((h) => h.word.toLowerCase() == word.toLowerCase() && h.meaning != null)
                .map((h) => h.meaning)
                .firstOrNull;
            final local = ref.read(onDeviceAiProvider.notifier);
            showWordSheet(_ui,
                word: word,
                sentence: sentence.text,
                bookTitle: book.title,
                lexicon: lexicon,
                contextMeaning: meaning,
                // Free with the on-device model: asked now, ahead of background work.
                onDeviceMeaning: local.usable
                    ? () => local.run<String?>(
                          (llm) => const LocalWriter().meaning(llm, word: word, sentence: sentence.text),
                          urgent: true,
                        )
                    : null);
          },
          onLike: () => _toggleLike(book, item),
          onSave: () => _toggleSave(book, item),
          onShare: () => _share(book, meta, item),
          onNote: () => _writeThought(book, item),
          onListen: _toggleTts,
          onOverscroll: (dir) {
            if (dir > 0) {
              _pager?.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
            } else {
              _pager?.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
            }
          },
        );
      case CardKind.chapterTitle:
        final c = book.chapters[item.chapterIndex];
        return ChapterTitleCardView(
          title: c.title,
          chapterNumber: item.chapterIndex + 1,
          cards: item.cardsInChapter ?? 0,
          minutes: (c.wordCount / ref.read(habitProvider).wpm).ceil(),
          teaser: item.teaser,
          cutNote: _cutNote(item.chapterIndex, s),
          settings: s,
          theme: t,
          type: type,
        );
      case CardKind.recap:
        return RecapCardView(bullets: item.recapBullets!, settings: s, theme: t, type: type);
      case CardKind.recall:
        return RecallCardView(
          settings: s,
          theme: t,
          type: type,
          question: item.recall,
          revealSentences: [for (final sid in item.recallSids ?? const <String>[]) _sentences[sid]?.sentence.text ?? ''],
          onAnswered: (_) => Haptics.select(),
        );
      case CardKind.reflect:
        return ReflectCardView(
          settings: s,
          theme: t,
          type: type,
          onSave: (text) => ref.read(notebookProvider.notifier).addReflection(
                bookTitle: book.title,
                chapterTitle: book.chapters[item.chapterIndex].title,
                text: text,
              ),
        );
      case CardKind.milestone:
        final finished = meta?.finishedAt != null;
        final share = finished ? 1.0 : _readShare();
        return MilestoneCardView(
          bookTitle: book.title,
          readShare: finished || share >= finishedShare ? null : share,
          settings: s,
          theme: t,
          type: type,
          room: meta == null || !(finished || share >= finishedShare) ? null : FinishedBookRoom(book: meta),
          onShare: () {
            final meta = _library.byId(widget.bookId);
            if (meta == null) return;
            final room = readingRoomOf(ref, listen: false, landed: meta, finishing: true);
            showShareSheet(
              _ui,
              bookShare(
                book: meta,
                sessions: ref.read(sessionLogProvider),
                streak: _habit.displayStreak(),
                booksFinished: math.max(room.finished, ref.read(habitProvider).booksFinished),
                room: room.picture,
              ),
            );
          },
          onDone: () => context.go('/library'),
          onReadSkipped: finished || share >= finishedShare ? null : _skippedFrom(book),
        );
    }
  }
}

/// Page physics with slight resistance so swipes feel deliberate.
class _ReelPagePhysics extends PageScrollPhysics {
  const _ReelPagePhysics({super.parent});

  @override
  _ReelPagePhysics applyTo(ScrollPhysics? ancestor) => _ReelPagePhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => const SpringDescription(mass: 1, stiffness: 140, damping: 22);

  @override
  double get dragStartDistanceMotionThreshold => 6;
}

/// While a reel is turned into audio to read aloud: a bar across the top
/// that slides along over the time it should take (it slows as it nears the
/// end rather than stopping, and fills once the audio starts), with a line
/// saying what's happening. Otherwise [child] (today's goal line).
class SpeechProgress extends StatefulWidget {
  const SpeechProgress({
    super.key,
    required this.waiting,
    required this.color,
    required this.track,
    required this.ink,
    required this.child,
    this.shadows,
    this.showLabel = true,
  });

  final ValueListenable<SpeechWait?> waiting;

  /// Say what's happening under the bar.
  final bool showLabel;
  final Color color;
  final Color track;
  final Color ink;
  final List<Shadow>? shadows;
  final Widget child;

  /// How far along the bar is [elapsed] into a wait [expected] to take this
  /// long: most of the way at the expected time, never quite at the end.
  static double progressAt(Duration elapsed, Duration expected) {
    final t = elapsed.inMicroseconds / math.max(1, expected.inMicroseconds);
    return 0.95 * (1 - math.exp(-2.2 * t));
  }

  @override
  State<SpeechProgress> createState() => _SpeechProgressState();
}

class _SpeechProgressState extends State<SpeechProgress> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  SpeechWait? _wait;
  double _value = 0;

  @override
  void initState() {
    super.initState();
    widget.waiting.addListener(_changed);
    _changed();
  }

  @override
  void didUpdateWidget(SpeechProgress old) {
    super.didUpdateWidget(old);
    if (!identical(old.waiting, widget.waiting)) {
      old.waiting.removeListener(_changed);
      widget.waiting.addListener(_changed);
      _changed();
    }
  }

  @override
  void dispose() {
    widget.waiting.removeListener(_changed);
    _ticker.dispose();
    super.dispose();
  }

  void _changed() {
    final wait = widget.waiting.value;
    if (wait == _wait) return;
    _ticker.stop();
    if (wait != null) _ticker.start();
    if (mounted) {
      setState(() {
        _wait = wait;
        _value = 0;
      });
    }
  }

  void _tick(Duration elapsed) {
    final wait = _wait;
    if (wait == null) return;
    setState(() => _value = SpeechProgress.progressAt(elapsed, wait.expected));
  }

  @override
  Widget build(BuildContext context) {
    final wait = _wait;
    return AnimatedSwitcher(
      duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 250),
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
      child: wait == null
          ? KeyedSubtree(key: const ValueKey('goal'), child: widget.child)
          : Semantics(
              key: const ValueKey('speech'),
              liveRegion: true,
              label: tr('Converting text to audio'),
              value: '${(_value * 100).round()}%',
              excludeSemantics: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                KitProgress(value: _value, height: 3, color: widget.color, track: widget.track),
                if (widget.showLabel) ...[
                  const SizedBox(height: 5),
                  Row(children: [
                    Icon(Icons.graphic_eq_rounded, size: 14, color: widget.ink, shadows: widget.shadows),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(tr('Converting text to audio…'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: widget.ink, fontSize: 12, fontWeight: FontWeight.w700, shadows: widget.shadows)),
                    ),
                  ]),
                ],
              ]),
            ),
    );
  }
}

/// Today's goal as one continuous line that fills as you read.
class _GoalLine extends StatelessWidget {
  const _GoalLine({required this.progress, required this.color, required this.track, this.counted = 0});

  final double progress;
  final Color color;
  final Color track;

  /// Cards counted today: the line swells for a moment as each one does,
  /// so what counts is felt, not just known.
  final int counted;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Today\'s goal {percent} percent', {'percent': (progress * 100).round()}),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(counted),
          tween: Tween(begin: counted == 0 ? 0 : 1, end: 0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, swell, _) => TweenAnimationBuilder<double>(
            tween: Tween(end: progress.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => SizedBox(
              height: 5,
              child: Align(child: KitProgress(value: v, height: 2.5 + 2.5 * swell, color: color, track: track)),
            ),
          ),
        ),
      );
}

/// With the controls showing, at the bottom: the book's cover; beside it the
/// chapter you're in and, below that, the music playing; then the music's
/// previous, play/pause and next, at the far end.
class _NowBar extends ConsumerWidget {
  const _NowBar({required this.book, required this.chapter, required this.color, required this.shadows});

  /// The book (its cover); null while it's still being found.
  final BookMeta? book;
  final String chapter;
  final Color color;
  final List<Shadow>? shadows;

  static const coverWidth = 34.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(musicProvider.select((m) => m.track));
    final meta = book;
    return Row(children: [
      if (meta != null) ...[
        // A thin line round it keeps a dark cover clear of a dark picture.
        DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: BookCover(book: meta, width: coverWidth, radius: 4),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(chapter,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14.5, shadows: shadows)),
          if (track != null) ...[
            const SizedBox(height: 2),
            // The track playing: a tap opens every track, to try another.
            KitPressable(
              onTap: () {
                Haptics.select();
                showMusicList(context);
              },
              semanticLabel: tr('Playing {track}. Choose a track', {'track': track.label}),
              excludeSemantics: true,
              pressedScale: 0.96,
              child: Padding(
              // A taller target than the line itself.
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.music_note_rounded, size: 14, color: color.withValues(alpha: 0.85), shadows: shadows),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(track.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 12.5, fontWeight: FontWeight.w600, shadows: shadows)),
                ),
                Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: color.withValues(alpha: 0.85), shadows: shadows),
              ]),
              ),
            ),
          ],
        ]),
      ),
      _MusicControls(color: color, shadows: shadows),
    ]);
  }
}

/// Previous, play/pause and next.
/// The way back from a look at a saved reel, saying what it is ("Saved").
class _PeekBack extends StatelessWidget {
  const _PeekBack({this.label, required this.color, this.shadows});

  static const height = 48.0;

  final String? label;
  final Color color;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return KitPressable(
      onTap: () {
        Haptics.select();
        Navigator.maybePop(context);
      },
      semanticLabel: tr('Back'),
      excludeSemantics: true,
      pressedScale: 0.94,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 8, right: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.arrow_back_rounded, size: 24, color: color, shadows: shadows),
            if (label != null) ...[
              const SizedBox(width: 8),
              Text(label!, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w800, shadows: shadows)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _MusicControls extends ConsumerWidget {
  const _MusicControls({required this.color, required this.shadows});

  final Color color;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicProvider);
    final player = ref.read(musicProvider.notifier);
    final track = music.track;
    if (track == null) return const SizedBox.shrink();
    Widget button(IconData icon, String label, VoidCallback onTap, {double size = 24}) => KitIconButton(
          icon: icon,
          semanticLabel: label,
          onPressed: () {
            Haptics.select();
            onTap();
          },
          glass: false,
          color: color,
          shadows: shadows,
          iconSize: size,
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      button(Icons.skip_previous_rounded, tr('Previous track'), player.previous),
      button(music.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, music.playing ? tr('Pause music') : tr('Play music'), player.toggle, size: 28),
      button(Icons.skip_next_rounded, tr('Next track'), player.next),
    ]);
  }
}

/// One-time overlay that teaches the gestures (can be reopened from ⋯).
class _GestureGuide extends StatelessWidget {
  const _GestureGuide({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (Icons.swipe_up_outlined, tr('Swipe up'), tr('Next reel')),
      (Icons.translate, tr('Tap a word'), tr('Its meaning')),
      (Icons.touch_app_outlined, tr('Tap empty space'), tr('Show the music, pictures and tabs for a few seconds')),
      (Icons.border_color_rounded, tr('Long-press a word'), tr('Highlight it, then drag the handles')),
      (Icons.more_horiz_rounded, tr('Long-press empty space'), tr('Contents, page mode, gestures and settings')),
      (Icons.favorite, tr('Double-tap'), tr('Like')),
      (Icons.swipe_rounded, tr('Swipe left or right'), tr('The next or previous tab')),
    ];
    return GestureDetector(
      onTap: onDone,
      child: Container(
        color: const Color(0xCC0B0F14),
        padding: const EdgeInsets.all(32),
        child: SafeArea(
          // Scrolls on short screens (landscape, large text).
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Read like you scroll'),
                style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 24),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  KitBubble(icon: r.$1, color: Colors.white, size: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${r.$2}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: r.$3, style: const TextStyle(color: Colors.white70)),
                    ]), style: const TextStyle(color: Colors.white, fontSize: 17)),
                  ),
                ]),
              ),
            const SizedBox(height: 28),
            KitButton(label: tr('Got it'), onPressed: onDone),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A book opening: its title, and what's happening (opening the file, then
/// cutting it into cards, which takes a moment the first time).
class _Opening extends StatelessWidget {
  const _Opening({required this.title, required this.cutting, required this.color});

  final String? title;
  final bool cutting;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final line = cutting
        ? tr('Cutting it into cards…')
        : title == null
            ? tr('Opening the book…')
            : tr('Opening “{title}”…', {'title': title!});
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const KitSpinner(),
          const SizedBox(height: 18),
          Text(line, textAlign: TextAlign.center, style: kit.strong.copyWith(color: color.withValues(alpha: 0.85))),
          if (cutting) ...[
            const SizedBox(height: 6),
            Text(tr('Only the first time: it opens at once after this.'), textAlign: TextAlign.center, style: kit.caption.copyWith(color: color.withValues(alpha: 0.65))),
          ],
        ]),
      ),
    );
  }
}

/// A book that won't open: said in words, with every way on.
class _OpenFailed extends StatelessWidget {
  const _OpenFailed({required this.title, required this.color, required this.onRetry, required this.onLibrary, required this.onRemove, required this.onReport});

  final String? title;
  final Color color;
  final VoidCallback onRetry;
  final VoidCallback onLibrary;
  final VoidCallback? onRemove;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('📕', textAlign: TextAlign.center, style: TextStyle(fontSize: 48)),
            const SizedBox(height: 14),
            Text(title == null ? tr('This book won’t open') : tr('“{title}” won’t open', {'title': title!}),
                textAlign: TextAlign.center, style: kit.heading.copyWith(color: color)),
            const SizedBox(height: 8),
            Text(tr('Its file may be damaged or missing. Try again; if it still won’t open, remove it and import it once more.'),
                textAlign: TextAlign.center, style: kit.body.copyWith(color: color.withValues(alpha: 0.8))),
            const SizedBox(height: 22),
            KitButton(label: tr('Try again'), icon: Icons.refresh_rounded, expand: true, onPressed: onRetry),
            const SizedBox(height: 10),
            KitButton.secondary(label: tr('Back to library'), expand: true, onPressed: onLibrary),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (onRemove != null) KitButton.ghost(label: tr('Remove it'), compact: true, onPressed: onRemove),
              KitButton.ghost(label: tr('Tell us about it'), compact: true, onPressed: onReport),
            ]),
          ]),
        ),
      ),
    );
  }
}
