import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:go_router/go_router.dart';

import '../../core/habit/habit_engine.dart';
import '../../core/models/book.dart';
import '../../data/habit.dart';
import '../../data/library.dart';
import '../../data/settings_provider.dart';
import '../../l10n/l10n.dart';
import '../../ui/kit.dart';
import '../../ui/scenes.dart';
import '../../ui/widgets.dart';
import '../share/progress_shares.dart';
import '../share/share_sheet.dart';

/// The reading room (docs/GROWTH_PLAN.md, A1): a girl at her desk whose room
/// shows your reading. It's the Journal's first sight; its picture is
/// painted by [ReadingRoomPainter].

/// The plant's stage for a [streak]: a sprout, then more leaves at 1, 3, 7
/// and 14, and in flower from 30.
int plantStageFor(int streak) => switch (streak) {
      <= 0 => 0,
      < 3 => 1,
      < 7 => 2,
      < 14 => 3,
      < 30 => 4,
      _ => RoomState.lastPlantStage,
    };

/// The reading room today: its picture, and the facts she speaks from.
@immutable
class ReadingRoom {
  const ReadingRoom({
    required this.picture,
    this.streak = 0,
    this.best = 0,
    this.finished = 0,
    this.away,
    this.left = 0,
    this.minutes = false,
    this.bookTitle,
  });

  final RoomState picture;
  final int streak;
  final int best;

  /// Books finished (all on her shelf).
  final int finished;

  /// Days since you last read (0: today), or null if you haven't yet.
  final int? away;

  /// What's left of today's goal: cards, or minutes when [minutes].
  final int left;
  final bool minutes;

  /// The book you're reading.
  final String? bookTitle;

  /// A heading and a line under it, as she'd say them.
  (String, String) get caption {
    if (away == null) return (tr('Your reading room'), tr('Read a few cards to light her lamp'));
    if (picture.welcomeBack) {
      return (
        tr('Welcome back!'),
        streak > 0
            ? tr('Her plant is thirsty: today’s goal waters it')
            : best > 0
                ? trn(best, 'A fresh start and a new sprout. Your best stays {n} day', 'A fresh start and a new sprout. Your best stays {n} days')
                : tr('She kept your place. A few cards light her lamp'),
      );
    }
    return switch (picture.mood) {
      RoomMood.celebrating => (tr('Today’s goal, done ✨'), tr('Her lamp stays lit for the rest of the day')),
      RoomMood.reading => (
          minutes
              ? trn(left, '{n} more minute for today’s goal', '{n} more minutes for today’s goal')
              : trn(left, '{n} more card for today’s goal', '{n} more cards for today’s goal'),
          tr('Her lamp grows brighter as you read'),
        ),
      RoomMood.waiting => (
          bookTitle == null ? tr('She’s waiting for you') : tr('She’s kept your place in {title}', {'title': bookTitle!}),
          streak > 0 ? tr('Read today to keep her plant growing') : tr('A few cards light her lamp'),
        ),
    };
  }

  /// For a screen reader: the room in words.
  String get description {
    final (heading, line) = caption;
    return '${tr('Your reading room')}. $heading. $line';
  }
}

/// Spines for books finished and since removed from the library.
const _goneSpines = [Color(0xFF8A7F72), Color(0xFF6F7F86), Color(0xFF8E7A6B)];

/// The room from your reading on [now]:
/// * her shelf: the books you've finished, oldest first (a [landed] book is
///   put last: it's the one landing there);
/// * her plant: grown as far as the [streak] (shown as on the Journal), and
///   thirsty after two days away while a streak holds;
/// * her lamp: lit once a card's been read today, brighter towards the goal;
/// * her: reading today, celebrating the goal (or a [finishing] book),
///   waiting, or asleep at the desk after two days away (waking as you come).
ReadingRoom roomFor({
  required HabitState habit,
  required List<BookMeta> books,
  required GoalConfig goal,
  required int streak,
  required DateTime now,
  BookMeta? current,
  BookMeta? landed,
  bool finishing = false,
  Color Function(BookMeta book)? colorOf,
}) {
  Color colour(BookMeta b) => colorOf?.call(b) ?? BookCover.colorFor(b.title);
  final finished = [for (final b in books) if (b.finishedAt != null && b.id != landed?.id) b]
    ..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!));
  final kept = finished.length + (landed == null ? 0 : 1);
  final count = math.max(habit.booksFinished, kept);
  final shelf = [
    for (var i = 0; i < count - kept; i++) _goneSpines[i % _goneSpines.length],
    for (final b in finished) colour(b),
    if (landed != null) colour(landed),
  ];

  final todayKey = dateKey(now);
  String? last;
  for (final MapEntry(:key, :value) in habit.stats.entries) {
    if (value.verifiedCards > 0 && key.compareTo(todayKey) <= 0 && (last == null || key.compareTo(last) > 0)) last = key;
  }
  final away = last == null ? null : daysBetween(last, todayKey);
  final today = habit.today(now);
  final readToday = away == 0;
  final met = today.meets(goal);
  final welcomeBack = !finishing && away != null && away >= 2;
  final mood = finishing || (readToday && met)
      ? RoomMood.celebrating
      : readToday
          ? RoomMood.reading
          : RoomMood.waiting;
  final lamp = finishing || (readToday && met)
      ? 1.0
      : readToday
          ? 0.45 + 0.55 * today.progress(goal)
          : 0.0;
  final left = goal.unit == GoalUnit.cards ? goal.dailyTarget - today.verifiedCards : (goal.dailyTarget - today.minutes).ceil();
  final book = landed ?? current;
  return ReadingRoom(
    picture: RoomState(
      shelf: shelf,
      plant: plantStageFor(streak),
      drooping: welcomeBack && streak > 0,
      lamp: lamp,
      mood: mood,
      sky: roomSkyAt(now),
      book: book == null ? null : colour(book),
      welcomeBack: welcomeBack,
    ),
    streak: streak,
    best: habit.streak.best,
    finished: count,
    away: away,
    left: math.max(0, left),
    minutes: goal.unit == GoalUnit.minutes,
    bookTitle: current?.title,
  );
}

/// The room from what's on the phone now; with [listen], [ref] rebuilds as
/// it changes (in a build), otherwise it's read once (in a callback).
ReadingRoom readingRoomOf(WidgetRef ref, {bool listen = true, BookMeta? landed, bool finishing = false, DateTime? now}) {
  T get<T>(ProviderListenable<T> p) => listen ? ref.watch(p) : ref.read(p);
  final habit = get(habitProvider);
  final books = get(libraryProvider);
  final settings = get(settingsProvider);
  Color colorOf(BookMeta b) {
    final path = b.coverPath;
    final fallback = BookCover.colorFor(b.title);
    if (path == null || !fileExists(path)) return fallback;
    return get(coverColorProvider(path)).value ?? fallback;
  }

  return roomFor(
    habit: habit,
    books: books,
    goal: settings.goal,
    streak: ref.read(habitProvider.notifier).displayStreak(),
    now: now ?? DateTime.now(),
    current: ref.read(libraryProvider.notifier).current,
    landed: landed,
    finishing: finishing,
    colorOf: colorOf,
  );
}

/// A cover's colour, for its spine on her shelf: the average of the image,
/// kept from going so pale or dark it would vanish. Null if it can't be read.
final coverColorProvider = FutureProvider.family<Color?, String>((ref, path) => averageCoverColor(path));

Future<Color?> averageCoverColor(String path) async {
  try {
    final codec = await ui.instantiateImageCodec(await File(path).readAsBytes(), targetWidth: 6, targetHeight: 9);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;
    var r = 0, g = 0, b = 0, n = 0;
    for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
      if (data.getUint8(i + 3) < 128) continue;
      r += data.getUint8(i);
      g += data.getUint8(i + 1);
      b += data.getUint8(i + 2);
      n++;
    }
    if (n == 0) return null;
    final hsl = HSLColor.fromColor(Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n));
    return hsl.withLightness(hsl.lightness.clamp(0.24, 0.6)).withSaturation(math.min(1.0, hsl.saturation * 1.15)).toColor();
  } catch (_) {
    return null;
  }
}

/// The room, painted: it comes alive once as it's first shown (her lamp
/// coming on; waking at her desk after you've been away, once a day; a
/// [landing] book sliding onto her shelf), then holds still. Still from the
/// start when [animate] is off or the phone asks for reduced motion.
class ReadingRoomView extends StatefulWidget {
  const ReadingRoomView({super.key, required this.room, this.animate = true, this.landing = false});

  final RoomState room;
  final bool animate;

  /// The newest book on her shelf slides into place.
  final bool landing;

  /// The day she last woke as you came back: once a day is enough.
  static String? _wokeOn;

  /// Lets her wake again today (for tests).
  @visibleForTesting
  static void forgetWaking() => _wokeOn = null;

  @override
  State<ReadingRoomView> createState() => _ReadingRoomViewState();
}

class _ReadingRoomViewState extends State<ReadingRoomView> with SingleTickerProviderStateMixin {
  late final bool _wakes = widget.animate && widget.room.welcomeBack && ReadingRoomView._wokeOn != dateKey(DateTime.now());
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _wakes ? 2600 : (widget.landing ? 1800 : 1400)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.animate || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
    if (_wakes) ReadingRoomView._wokeOn = dateKey(DateTime.now());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _part(double from, double to, [Curve curve = Curves.easeInOutCubic]) =>
      curve.transform(((_c.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: ReadingRoomPainter.aspect,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              painter: ReadingRoomPainter(
                widget.room,
                wake: _wakes ? _part(0.35, 0.9) : 1,
                light: _part(0.1, 0.6, Curves.easeOutCubic),
                landing: widget.landing ? _part(0.12, 0.7, Curves.easeOutCubic) : 1,
              ),
            ),
          ),
        ),
      );
}

/// The Journal's first sight: the room, and a line from her. Tap for what
/// it all means.
class ReadingRoomCard extends ConsumerWidget {
  const ReadingRoomCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kit = Kit.of(context);
    final room = readingRoomOf(ref);
    final (heading, line) = room.caption;
    return KitPressable(
      onTap: () => showReadingRoomSheet(context),
      semanticLabel: room.description,
      excludeSemantics: true,
      pressedScale: 0.98,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(borderRadius: BorderRadius.circular(20), child: ReadingRoomView(room: room.picture)),
        const SizedBox(height: 12),
        Text(heading, style: kit.heading),
        const SizedBox(height: 2),
        Text(line, style: kit.caption),
      ]),
    );
  }
}

/// What the room shows and why, with ways to share it and to read on.
Future<void> showReadingRoomSheet(BuildContext context) => showKitSheet<void>(
      context,
      title: tr('Your reading room'),
      subtitle: tr('It shows your reading'),
      builder: (_) => const _RoomSheet(),
    );

class _RoomSheet extends ConsumerWidget {
  const _RoomSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = readingRoomOf(ref);
    final p = room.picture;
    final current = ref.read(libraryProvider.notifier).current;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ExcludeSemantics(child: ClipRRect(borderRadius: BorderRadius.circular(18), child: ReadingRoomView(room: p, animate: false))),
      const SizedBox(height: 8),
      KitRow(
        icon: Icons.lightbulb_rounded,
        hue: KitHue.time,
        title: tr('Her lamp'),
        subtitle: p.lamp <= 0
            ? tr('Off until you read today: your first card lights it')
            : p.mood == RoomMood.celebrating
                ? tr('As bright as it gets: today’s goal is done')
                : tr('Lit, and brighter as you near today’s goal'),
      ),
      KitRow(
        icon: Icons.local_florist_rounded,
        hue: KitHue.growth,
        title: tr('Her plant'),
        subtitle: p.drooping
            ? tr('Thirsty while you’re away: today’s goal perks it up. It never dies')
            : p.plant >= RoomState.lastPlantStage
                ? tr('In flower: a streak of 30 days or more')
                : tr('It grows with your streak: new leaves at 3, 7 and 14 days, flowers at 30'),
      ),
      KitRow(
        icon: Icons.menu_book_rounded,
        hue: KitHue.books,
        title: tr('Her shelf'),
        subtitle: room.finished == 0
            ? tr('Each book you finish goes on her shelf, in its cover’s colour')
            : trn(room.finished, '{n} book you’ve finished', '{n} books you’ve finished'),
      ),
      KitRow(
        icon: Icons.bedtime_rounded,
        hue: KitHue.people,
        title: tr('While you’re away'),
        subtitle: tr('After two days away she falls asleep at her desk, and wakes when you come back'),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: KitButton.secondary(
            label: tr('Share your room'),
            leading: const ShareArrowIcon(),
            expand: true,
            onPressed: () => shareReadingRoom(context, ref),
          ),
        ),
        if (current != null) ...[
          const SizedBox(width: 10),
          Expanded(
            child: KitButton(
              label: tr('Keep reading'),
              icon: Icons.play_arrow_rounded,
              expand: true,
              onPressed: () {
                Navigator.of(context).pop();
                GoRouter.of(context).go('/read/${current.id}');
              },
            ),
          ),
        ],
      ]),
    ]);
  }
}

/// Your week in the reading room, to share: the room, then the week's
/// time, pages, cards and streak.
ProgressShare roomShare({
  required ReadingRoom room,
  required HabitState habit,
  required BookMeta? reading,
  required DateTime now,
  bool weekly = false,
}) {
  final week = journalShare(
    period: SharePeriod.week,
    habit: habit,
    streak: room.streak,
    weekly: weekly,
    reading: reading,
    booksFinished: room.finished,
    now: now,
  );
  return ProgressShare(
    emoji: '🪴',
    headline: tr('My week in the reading room'),
    subtitle: week.subtitle,
    lines: week.lines,
    stats: week.stats,
    room: room.picture,
  );
}

/// Opens the share sheet with your week in the reading room.
void shareReadingRoom(BuildContext context, WidgetRef ref) {
  final now = DateTime.now();
  showShareSheet(
    context,
    roomShare(
      room: readingRoomOf(ref, listen: false, now: now),
      habit: ref.read(habitProvider),
      reading: ref.read(libraryProvider.notifier).current,
      now: now,
      weekly: ref.read(settingsProvider).goal.mode == GoalMode.weekly,
    ),
    title: tr('Share your room'),
  );
}

/// A finished book landing on her shelf, as she celebrates (on the card at
/// the end of a book).
class FinishedBookRoom extends ConsumerWidget {
  const FinishedBookRoom({super.key, required this.book});

  final BookMeta book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = readingRoomOf(ref, landed: book, finishing: true);
    return Semantics(
      label: tr('{title} is on her shelf now', {'title': book.title}),
      child: ExcludeSemantics(
        child: ClipRRect(borderRadius: BorderRadius.circular(20), child: ReadingRoomView(room: room.picture, landing: true)),
      ),
    );
  }
}
