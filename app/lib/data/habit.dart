import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/habit/habit_engine.dart';
import 'ai_client.dart' show bookreelApi;
import 'api_client.dart';
import 'settings_provider.dart';
import 'store_provider.dart';

class HabitState {
  const HabitState({
    this.stats = const {},
    this.streak = const StreakState(),
    this.wpm = defaultWpm,
    this.booksFinished = 0,
    this.celebratedMilestone = 0,
    this.counted = const [],
    this.repairedMonth,
  });

  final Map<String, DailyStat> stats;
  final StreakState streak;
  final double wpm;
  final int booksFinished;
  final int celebratedMilestone;

  /// The cards counted as read most recently (book and first sentence), the
  /// newest last: a card counts once, however often it's seen again (the
  /// reel a book reopens on, a look back, a reel left and come back to).
  final List<String> counted;

  /// How many counted cards are remembered.
  static const countedKept = 600;

  /// The month (yyyy-mm) a broken streak was last repaired (Lite and up:
  /// once a month).
  final String? repairedMonth;

  DailyStat today(DateTime now) => stats[dateKey(now)] ?? const DailyStat();

  int get totalVerifiedCards => stats.values.fold(0, (s, d) => s + d.verifiedCards);
  double get totalMinutes => stats.values.fold(0.0, (s, d) => s + d.minutes);
  int get totalWords => stats.values.fold(0, (s, d) => s + d.words);

  HabitState copyWith({
    Map<String, DailyStat>? stats,
    StreakState? streak,
    double? wpm,
    int? booksFinished,
    int? celebratedMilestone,
    List<String>? counted,
    String? repairedMonth,
  }) =>
      HabitState(
        stats: stats ?? this.stats,
        streak: streak ?? this.streak,
        wpm: wpm ?? this.wpm,
        booksFinished: booksFinished ?? this.booksFinished,
        celebratedMilestone: celebratedMilestone ?? this.celebratedMilestone,
        counted: counted ?? this.counted,
        repairedMonth: repairedMonth ?? this.repairedMonth,
      );

  Map<String, dynamic> toJson() => {
        'stats': stats.map((k, v) => MapEntry(k, v.toJson())),
        'streak': streak.toJson(),
        'wpm': wpm,
        'booksFinished': booksFinished,
        'celebrated': celebratedMilestone,
        'counted': counted,
        if (repairedMonth != null) 'repaired': repairedMonth,
      };

  factory HabitState.fromJson(Map<String, dynamic> j) => HabitState(
        stats: ((j['stats'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, DailyStat.fromJson(v as Map<String, dynamic>))),
        streak: j['streak'] == null ? const StreakState() : StreakState.fromJson(j['streak'] as Map<String, dynamic>),
        // A speed learnt before the careful-reading ceiling came in is brought under it.
        wpm: ((j['wpm'] as num?) ?? defaultWpm).toDouble().clamp(minWpm, maxWpm).toDouble(),
        booksFinished: (j['booksFinished'] as int?) ?? 0,
        celebratedMilestone: (j['celebrated'] as int?) ?? 0,
        counted: [for (final c in (j['counted'] as List?) ?? const []) c as String],
        repairedMonth: j['repaired'] as String?,
      );
}

class CardRecord {
  const CardRecord({
    required this.verified,
    required this.goalJustMet,
    required this.streak,
    this.milestone,
    this.minutes = 0,
    this.again = false,
    this.freezesUsed = 0,
    this.restartedFrom,
  });

  /// Missed days a streak freeze covered as today's goal was met.
  final int freezesUsed;

  /// The streak that ended (too many days missed), when today's goal starts a new one.
  final int? restartedFrom;

  /// Really read: it counts toward everything. A skimmed card counts toward nothing.
  final bool verified;

  /// Counted already (seen again): it counts toward nothing.
  final bool again;

  /// Reading minutes credited (0 when skimmed).
  final double minutes;

  /// True only on the card that crosses today's goal.
  final bool goalJustMet;
  final int streak;

  /// Set when this goal completion reaches a new streak milestone.
  final int? milestone;
}

class HabitNotifier extends Notifier<HabitState> {
  /// Injectable clock for tests.
  DateTime Function() clock = DateTime.now;

  @override
  HabitState build() {
    final store = ref.read(storeProvider);
    // A build without a server can never send its reading events: drop any
    // queued by earlier versions, which saved them all again on every card.
    if (bookreelApi.isEmpty && ((store.doc('outbox')?['events'] as List?)?.isNotEmpty ?? false)) {
      store.saveDoc('outbox', {'events': <Object>[]});
    }
    final json = store.doc('habit');
    return json == null ? const HabitState() : HabitState.fromJson(json);
  }

  void _set(HabitState next) {
    state = next;
    ref.read(storeProvider).saveDoc('habit', next.toJson());
  }

  StreakEngine get _engine => StreakEngine(ref.read(settingsProvider).goal);

  /// Records time spent on a text card and updates goal/streak. With a
  /// [bookId] and [cardRef] the raw event is also queued for upload when
  /// online features are on, so the server can verify it for leagues (see
  /// SyncService).
  CardRecord recordCard({required int words, required int dwellMs, String? bookId, String? cardRef}) {
    final now = clock();
    // A card counts once: seen again, it adds nothing (and isn't sent again).
    if (cardRef != null && state.counted.contains(cardRef)) {
      return CardRecord(verified: false, goalJustMet: false, streak: state.streak.current, again: true);
    }
    if (bookId != null && cardRef != null && ref.read(apiProvider).enabled) _enqueue(bookId, cardRef, words, dwellMs, now);
    final goal = ref.read(settingsProvider).goal;
    final result = evaluateDwell(words: words, dwellMs: dwellMs, wpm: state.wpm);
    final key = dateKey(now);
    final before = state.today(now);
    final after = before.add(verified: result.verified, minutes: result.minutes, words: words);
    final justMet = !before.meets(goal) && after.meets(goal);
    var streak = state.streak;
    int? milestone;
    var celebrated = state.celebratedMilestone;
    var freezesUsed = 0;
    int? restartedFrom;
    if (justMet) {
      final was = streak;
      streak = _engine.recordGoalMet(streak, now);
      freezesUsed = streak.frozenDates.where((d) => !was.frozenDates.contains(d)).length;
      if (was.current > 1 && streak.current == 1 && was.lastGoalDate != dateKey(now)) restartedFrom = was.current;
      final reached = streakMilestones.where((m) => m <= streak.current && m > celebrated).lastOrNull;
      if (reached != null) {
        milestone = reached;
        celebrated = reached;
      }
      if (streak.current < celebrated) celebrated = 0; // streak restarted
    }
    final counted = cardRef != null && result.verified
        ? [...state.counted, cardRef].skip(math.max(0, state.counted.length + 1 - HabitState.countedKept)).toList()
        : state.counted;
    _set(state.copyWith(
      stats: {...state.stats, key: after},
      streak: streak,
      wpm: result.updatedWpm,
      celebratedMilestone: celebrated,
      counted: counted,
    ));
    return CardRecord(
      verified: result.verified,
      goalJustMet: justMet,
      streak: streak.current,
      milestone: milestone,
      minutes: result.minutes,
      freezesUsed: freezesUsed,
      restartedFrom: restartedFrom,
    );
  }

  static const _outboxMax = 1500;

  void _enqueue(String bookId, String cardRef, int words, int dwellMs, DateTime at) {
    final store = ref.read(storeProvider);
    final events = [...((store.doc('outbox')?['events'] as List?) ?? const [])];
    events.add({
      'book_id': bookId.length > 80 ? bookId.substring(0, 80) : bookId,
      'card_ref': cardRef,
      'words': words.clamp(0, 2000),
      'dwell_ms': dwellMs.clamp(0, 3600000),
      'ts': at.toUtc().toIso8601String(),
    });
    // Keep the queue bounded (it's saved whole on every card) if the phone
    // stays offline for a long time; the server credits recent reading anyway.
    store.saveDoc('outbox', {'events': events.length > _outboxMax ? events.sublist(events.length - _outboxMax) : events});
  }

  void bookFinished() => _set(state.copyWith(booksFinished: state.booksFinished + 1));

  int displayStreak() {
    final s = ref.read(settingsProvider);
    if (s.goalMode == GoalMode.weekly) return _engine.weeklyStreak(state.stats, clock());
    return _engine.displayStreak(state.streak, clock());
  }

  int freezesLeft() => _engine.refill(state.streak, clock()).freezesLeft;

  /// A streak that ended for want of freezes, not yet restarted: its length
  /// (null if there's none, or in weekly mode).
  int? brokenStreak() {
    if (ref.read(settingsProvider).goalMode == GoalMode.weekly) return null;
    final s = state.streak;
    if (s.current < 2 || s.lastGoalDate == null || displayStreak() > 0) return null;
    return s.current;
  }

  /// Days missed since the last goal met (before today).
  int _missed() {
    final last = state.streak.lastGoalDate;
    return last == null ? 0 : daysBetween(last, dateKey(clock())) - 1;
  }

  /// A broken streak can be repaired, on a paid plan, once a month, when no
  /// more than a week was missed.
  bool canRepairStreak() {
    if (!ref.read(settingsProvider).tier.paid || brokenStreak() == null) return false;
    final missed = _missed();
    return missed >= 1 && missed <= 7 && state.repairedMonth != dateKey(clock()).substring(0, 7);
  }

  /// Repairs a broken streak: the missed days count as frozen, so today's
  /// goal goes on from it. Returns the streak kept, or null.
  int? repairStreak() {
    if (!canRepairStreak()) return null;
    final s = state.streak;
    final now = clock();
    final last = parseDateKey(s.lastGoalDate!);
    final missed = _missed();
    final frozen = [
      ...s.frozenDates,
      for (var d = 1; d <= missed; d++) dateKey(DateTime(last.year, last.month, last.day + d)),
    ];
    _set(state.copyWith(
      streak: s.copyWith(
        lastGoalDate: dateKey(DateTime(now.year, now.month, now.day - 1)),
        frozenDates: frozen.length > 60 ? frozen.sublist(frozen.length - 60) : frozen,
      ),
      repairedMonth: dateKey(now).substring(0, 7),
    ));
    return s.current;
  }

  /// Active days in the current ISO week (for weekly mode).
  int activeDaysThisWeek() {
    final goal = ref.read(settingsProvider).goal;
    final start = parseDateKey(weekKey(clock()));
    var n = 0;
    for (var d = 0; d < 7; d++) {
      final stat = state.stats[dateKey(DateTime(start.year, start.month, start.day + d))];
      if (stat != null && stat.meets(goal)) n++;
    }
    return n;
  }
}

final habitProvider = NotifierProvider<HabitNotifier, HabitState>(HabitNotifier.new);
