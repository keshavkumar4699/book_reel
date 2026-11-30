import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/habit/habit_engine.dart';
import 'habit.dart';
import 'settings.dart';
import 'store_provider.dart';

/// The days the app has been opened on. The premium screen waits until a
/// reader has had [premiumAfterDays] days of the app to themselves.
class UsageState {
  const UsageState({this.days = 0, this.lastDay});

  /// Distinct days the app was opened on (today, once recorded).
  final int days;

  /// The last of them, as a date key.
  final String? lastDay;

  /// Days of use before [now]'s day.
  int daysBefore(DateTime now) => lastDay == dateKey(now) ? days - 1 : days;
}

class UsageNotifier extends Notifier<UsageState> {
  @override
  UsageState build() {
    final j = ref.read(storeProvider).doc('usage');
    if (j != null) return UsageState(days: (j['days'] as int?) ?? 0, lastDay: j['lastDay'] as String?);
    // Before days of use were kept, the days with reading stand in for them.
    final read = ref.read(habitProvider).stats.keys.toList()..sort();
    return UsageState(days: read.length, lastDay: read.lastOrNull);
  }

  /// The app is in use on [now]'s day.
  void recordOpen(DateTime now) {
    final today = dateKey(now);
    if (state.lastDay == today) return;
    state = UsageState(days: state.days + 1, lastDay: today);
    ref.read(storeProvider).saveDoc('usage', {'days': state.days, 'lastDay': today});
  }
}

final usageProvider = NotifierProvider<UsageNotifier, UsageState>(UsageNotifier.new);

/// Days of use before the premium screen opens the app.
const premiumAfterDays = 2;

/// Whether the app opens on the premium screen: the Free plan, set up, and
/// [premiumAfterDays] days of use behind it.
bool premiumDue({required UsageState usage, required AppSettings settings, required DateTime now}) =>
    !settings.tier.paid && settings.onboardingDone && usage.daysBefore(now) >= premiumAfterDays;
