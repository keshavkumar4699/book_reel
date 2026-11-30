import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/habit/habit_engine.dart';
import '../../data/habit.dart';
import '../../data/settings.dart';
import '../../data/settings_provider.dart';
import '../../services/notifications.dart';
import '../../services/system_links.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../../l10n/l10n.dart';

/// Asked after the first few cards, when motivation is highest
/// (UX_DESIGN.md §5.9): daily goal + habit anchor ("After I ___, I'll read").
Future<void> showGoalSetup(BuildContext context) => showKitSheet<void>(
      context,
      title: tr('Nice start! Set a small daily goal'),
      subtitle: tr('Small goals are easier to keep. You can change this anytime.'),
      dismissible: false,
      builder: (_) => const _GoalSetup(),
    );

/// Today's goal: type, size, reminder and habit anchor. Opened from the
/// reader's flag pill, the Journal ring and Settings.
Future<void> showGoalSheet(BuildContext context) => showKitSheet<void>(
      context,
      title: tr('Daily goal'),
      builder: (_) => const _GoalEditor(),
    );

/// The streak in detail: this week, best run, freezes. Opened from the
/// reader's flame pill and Journal.
Future<void> showStreakSheet(BuildContext context) => showKitSheet<void>(
      context,
      title: tr('Your streak'),
      builder: (_) => const _StreakDetails(),
    );

/// Reminders need notifications: asks for them, and if the phone refuses,
/// turns reminders back off and says so, with the way to its settings
/// (instead of a switch that's on and a reminder that never comes).
Future<bool> _allowReminders(BuildContext context, WidgetRef ref) async {
  if (await ReminderService.instance.requestPermission() != false) return true;
  ref.read(settingsProvider.notifier).update((x) => x.copyWith(reminderEnabled: false));
  if (context.mounted) {
    showKitToast(context, tr('Reminders need notifications'), icon: Icons.notifications_off_rounded, actionLabel: tr('Open settings'), onAction: () {
      SystemLinks.openNotificationSettings();
    });
  }
  return false;
}

Future<void> _reschedule(AppSettings s) => ReminderService.instance.scheduleDaily(
      enabled: s.reminderEnabled,
      hour: s.reminderHour,
      minute: s.reminderMinute,
      body: ReminderService.reminderBody(habitAnchor: s.habitAnchor, dailyGoal: s.dailyGoal),
    );

String _formatTime(BuildContext context, int hour, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: hour, minute: minute),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));

class _GoalSetup extends ConsumerStatefulWidget {
  const _GoalSetup();

  @override
  ConsumerState<_GoalSetup> createState() => _GoalSetupState();
}

class _GoalSetupState extends ConsumerState<_GoalSetup> {
  int _goal = 20;
  String _anchor = '';
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);

  /// Kept in English in the settings; shown (and in the reminder) translated.
  static const _anchors = ['After my morning tea', 'On my commute', 'After lunch', 'Before bed'];

  Future<void> _finish({required bool reminders}) async {
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          dailyGoal: _goal,
          habitAnchor: _anchor,
          reminderEnabled: reminders,
          reminderHour: _time.hour,
          reminderMinute: _time.minute,
          goalSetupDone: true,
        ));
    if (reminders) {
      await _allowReminders(context, ref);
      await _reschedule(ref.read(settingsProvider));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final quiet = ReminderService.isQuietHour(_time.hour);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      KitSegmented<int>(values: const [10, 20, 40], selected: _goal, label: (v) => trn(v, '{n} card', '{n} cards'), onChanged: (v) => setState(() => _goal = v)),
      const SizedBox(height: 6),
      Text(tr('≈ {from}–{to} minutes a day', {'from': (_goal * 0.15).round(), 'to': (_goal * 0.3).round()}), style: kit.caption),
      const SizedBox(height: 22),
      Text(tr('When will you read?'), style: kit.heading),
      const SizedBox(height: 2),
      Text(tr('Linking reading to something you already do makes it stick.'), style: kit.caption),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final a in _anchors) KitChip(label: tr(a), selected: _anchor == a, onTap: () => setState(() => _anchor = _anchor == a ? '' : a)),
        KitChip(
          label: _anchors.contains(_anchor) || _anchor.isEmpty ? tr('Something else…') : tr('After I {habit}', {'habit': _anchor}),
          icon: Icons.edit_rounded,
          selected: _anchor.isNotEmpty && !_anchors.contains(_anchor),
          onTap: () async {
            final v = await showKitPrompt(context, title: tr('After I…'), hint: tr('have my morning tea'), initial: _anchors.contains(_anchor) ? '' : _anchor);
            if (v != null) setState(() => _anchor = v);
          },
        ),
      ]),
      const SizedBox(height: 18),
      KitPanel(
        padding: EdgeInsets.zero,
        child: KitRow(
          icon: Icons.notifications_rounded,
          title: tr('One gentle reminder a day'),
          subtitle: quiet ? tr('That’s during quiet hours (10 pm–8 am). Pick another time.') : tr('At {time}', {'time': _time.format(context)}),
          value: tr('Change'),
          onTap: () async {
            final t = await showKitTimePicker(context, initial: _time, title: tr('Reminder time'), subtitle: tr('Never during quiet hours (10 pm–8 am)'));
            if (t != null) setState(() => _time = t);
          },
        ),
      ),
      const SizedBox(height: 18),
      KitButton(label: tr('Set goal & remind me'), expand: true, onPressed: quiet ? null : () => _finish(reminders: true)),
      const SizedBox(height: 4),
      KitButton.ghost(label: tr('No reminders'), expand: true, onPressed: () => _finish(reminders: false)),
    ]);
  }
}

class _GoalEditor extends ConsumerWidget {
  const _GoalEditor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kit = Kit.of(context);
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final today = ref.watch(habitProvider).today(DateTime.now());
    final goal = s.goal;
    final cards = s.goalUnit == GoalUnit.cards;
    final done = cards ? '${today.verifiedCards}' : '${today.minutes.floor()}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // Blue on its way, green once met (as the Journal's ring).
      Row(children: [
        Expanded(
          child: Text(today.meets(goal)
              ? tr('Done for today ✓')
              : (cards
                  ? tr('{done} of {goal} cards today', {'done': done, 'goal': goal.dailyTarget})
                  : tr('{done} of {goal} min today', {'done': done, 'goal': goal.dailyTarget})),
              style: kit.strong.copyWith(color: today.meets(goal) ? kit.growth : null)),
        ),
        Text('${(today.progress(goal) * 100).round()}%', style: kit.strong.copyWith(color: today.meets(goal) ? kit.growth : kit.activity)),
      ]),
      const SizedBox(height: 8),
      KitProgress(
        value: today.progress(goal),
        height: 8,
        color: today.meets(goal) ? kit.growth : kit.activity,
        track: today.meets(goal) ? kit.growthSoft : kit.activitySoft,
      ),
      const SizedBox(height: 20),
      KitSegmented<GoalMode>(
        values: GoalMode.values,
        selected: s.goalMode,
        label: (m) => m == GoalMode.daily ? tr('Daily streak') : tr('Days per week'),
        onChanged: (m) => n.update((x) => x.copyWith(goalMode: m)),
      ),
      const SizedBox(height: 16),
      Text(tr('Each day'), style: kit.label),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final g in const [10, 20, 40, 60])
          KitChip(label: cards ? trn(g, '{n} card', '{n} cards') : tr('{n} min', {'n': g}), selected: s.dailyGoal == g, onTap: () => n.update((x) => x.copyWith(dailyGoal: g))),
        KitChip(
          label: cards ? tr('Count minutes') : tr('Count cards'),
          icon: Icons.swap_horiz_rounded,
          onTap: () => n.update((x) => x.copyWith(goalUnit: cards ? GoalUnit.minutes : GoalUnit.cards)),
        ),
      ]),
      if (s.goalMode == GoalMode.weekly) ...[
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text(tr('Days a week'), style: kit.label)),
          Text('${s.weeklyDays}', style: kit.strong),
        ]),
        KitSlider(
          value: s.weeklyDays.toDouble(),
          min: 2,
          max: 7,
          divisions: 5,
          semanticLabel: tr('Days a week'),
          format: (v) => trn(v.round(), '{n} day', '{n} days'),
          onChanged: (v) => n.update((x) => x.copyWith(weeklyDays: v.round())),
        ),
      ],
      const SizedBox(height: 18),
      KitGroup(divided: true, children: [
        MergeSemantics(
          child: KitRow(
            icon: Icons.notifications_rounded,
            title: tr('Daily reminder'),
            subtitle: s.reminderEnabled ? tr('Never during quiet hours (10 pm–8 am)') : tr('Off'),
            chevron: false,
            trailing: KitSwitch(
              value: s.reminderEnabled,
              onChanged: (v) async {
                n.update((x) => x.copyWith(reminderEnabled: v));
                if (v && context.mounted) await _allowReminders(context, ref);
                await _reschedule(ref.read(settingsProvider));
              },
            ),
          ),
        ),
        if (s.reminderEnabled)
          KitRow(
            icon: Icons.schedule_rounded,
            title: tr('Reminder time'),
            value: _formatTime(context, s.reminderHour, s.reminderMinute),
            onTap: () async {
              final t = await showKitTimePicker(context,
                  initial: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
                  title: tr('Reminder time'),
                  subtitle: tr('Never during quiet hours (10 pm–8 am)'));
              if (t == null || !context.mounted) return;
              if (ReminderService.isQuietHour(t.hour)) {
                showKitToast(context, tr('That’s during quiet hours (10 pm–8 am). Pick another time.'), emoji: '🌙');
                return;
              }
              n.update((x) => x.copyWith(reminderHour: t.hour, reminderMinute: t.minute));
              await _reschedule(ref.read(settingsProvider));
            },
          ),
        KitRow(
          icon: Icons.link_rounded,
          title: tr('Habit anchor'),
          value: s.habitAnchor.isEmpty ? tr('Not set') : s.habitAnchor,
          onTap: () async {
            final v = await showKitPrompt(context, title: tr('After I…'), hint: tr('have my morning tea'), initial: s.habitAnchor);
            if (v == null) return;
            n.update((x) => x.copyWith(habitAnchor: v));
            await _reschedule(ref.read(settingsProvider));
          },
        ),
      ]),
    ]);
  }
}

class _StreakDetails extends ConsumerWidget {
  const _StreakDetails();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kit = Kit.of(context);
    final habit = ref.watch(habitProvider);
    final notifier = ref.read(habitProvider.notifier);
    final s = ref.watch(settingsProvider);
    final goal = s.goal;
    final weekly = goal.mode == GoalMode.weekly;
    final streak = notifier.displayStreak();
    final freezes = notifier.freezesLeft();
    final now = DateTime.now();
    // Monday-first week, like the leagues.
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    // One letter a day, in the app's language.
    final narrow = localDate('EEEEE');
    final names = [for (var d = 0; d < 7; d++) narrow.format(DateTime(2024, 1, 1 + d))];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Icon(Icons.local_fire_department_rounded, size: 46, color: streak > 0 ? ember : kit.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(weekly ? trn(streak, '{n} week', '{n} weeks') : trn(streak, '{n} day', '{n} days'), style: kit.display),
            Text(weekly
                ? tr('{done} of {days} days done this week', {'done': notifier.activeDaysThisWeek(), 'days': goal.weeklyDays})
                : tr('Best: {n} days', {'n': habit.streak.best}),
                style: kit.caption),
          ]),
        ),
      ]),
      const SizedBox(height: 18),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var d = 0; d < 7; d++)
          Builder(builder: (context) {
            final day = DateTime(monday.year, monday.month, monday.day + d);
            final stat = habit.stats[dateKey(day)];
            final met = stat != null && stat.meets(goal);
            final isToday = d == now.weekday - 1;
            final future = day.isAfter(now);
            return Semantics(
              label: '${names[d]}: ${met ? tr('goal met') : future ? tr('to come') : tr('not yet')}',
              child: Column(children: [
                // A day the goal was met is green, as on the Profile's
                // calendar; today, still to do, is ringed in blue.
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: met ? kit.growth : kit.field,
                    border: Border.all(
                      color: met ? kit.growth : (isToday ? kit.activity : kit.stroke),
                      width: isToday ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: met
                      ? Icon(Icons.check_rounded, size: 20, color: kit.inverse)
                      : Text('${day.day}', style: kit.caption.copyWith(color: future ? kit.inkSoft.withValues(alpha: 0.5) : kit.ink)),
                ),
                const SizedBox(height: 4),
                Text(names[d], style: kit.label.copyWith(letterSpacing: 0)),
              ]),
            );
          }),
      ]),
      const SizedBox(height: 18),
      // A streak that ended while you were away: repaired (a paid plan, once
      // a month), or what Lite would do.
      if (notifier.brokenStreak() case final broken?) ...[
        const SizedBox(height: 4),
        if (notifier.canRepairStreak())
          KitButton(
            label: tr('Repair your {n}-day streak', {'n': broken}),
            icon: Icons.healing_rounded,
            expand: true,
            onPressed: () {
              final kept = notifier.repairStreak();
              if (kept != null) showKitToast(context, tr('Streak repaired: {n} days. Today’s goal keeps it going.', {'n': kept}), emoji: '🔥');
            },
          )
        else if (!s.tier.paid)
          KitRow(
            icon: Icons.healing_rounded,
            title: tr('Your {n}-day streak ended', {'n': broken}),
            subtitle: tr('With Lite, you can repair a broken streak once a month.'),
            onTap: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              GoRouter.of(navigator.context).push('/premium');
            },
          ),
        const SizedBox(height: 8),
      ],
      KitGroup(divided: true, children: [
        KitRow(
          icon: Icons.ac_unit_rounded,
          title: trn(freezes, '{n} streak freeze left', '{n} streak freezes left'),
          subtitle: tr('A freeze covers a missed day. Your plan gives {n} a week.', {'n': s.tier.freezes}),
        ),
        KitRow(
          icon: Icons.flag_rounded,
          title: tr('Daily goal'),
          value: goal.unit == GoalUnit.cards ? trn(goal.dailyTarget, '{n} card', '{n} cards') : tr('{n} min', {'n': goal.dailyTarget}),
          onTap: () {
            // Open the goal sheet from the navigator, not from this closing sheet.
            final navigator = Navigator.of(context);
            navigator.pop();
            showGoalSheet(navigator.context);
          },
        ),
      ]),
    ]);
  }
}
