import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'api_client.dart';
import 'settings_provider.dart';

/// A limit of the paid plans, shown one way everywhere (PREMIUM_AUDIT §2.1):
/// how much is used, of how much, and when it renews.
class Allowance {
  const Allowance({required this.used, required this.limit, required this.renews});

  final int used;
  final int limit;

  /// When it starts again (the server's day or month, in UTC).
  final DateTime renews;

  bool get exhausted => limit > 0 && used >= limit;
  int get left => (limit - used).clamp(0, limit);
  double get fraction => limit <= 0 ? 0 : (used / limit).clamp(0.0, 1.0);

  /// "1 Dec", in the app's language.
  String get renewsLabel => localDate('d MMM').format(renews.toLocal());
}

/// Characters of speech in a minute of listening (about 15 a second).
const speechCharsPerMinute = 900;

/// This month's AI books (the paid plans), or null where there's no server,
/// on the Free plan, or offline.
final aiAllowanceProvider = FutureProvider<Allowance?>((ref) async {
  final api = ref.watch(apiProvider);
  final tier = ref.watch(settingsProvider.select((s) => s.tier));
  if (!api.enabled || !tier.paid) return null;
  try {
    final j = await api.aiUsage(tier: tier.name);
    final period = '${j['period'] ?? ''}';
    final p = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(period);
    final now = DateTime.now().toUtc();
    final (y, m) = p == null ? (now.year, now.month) : (int.parse(p.group(1)!), int.parse(p.group(2)!));
    return Allowance(
      used: (j['books_used'] as num?)?.toInt() ?? 0,
      limit: (j['books_limit'] as num?)?.toInt() ?? 0,
      renews: DateTime.utc(y, m + 1),
    );
  } catch (_) {
    return null;
  }
});

/// Today's natural voice in minutes, or null where there's no server voice.
final speechAllowanceProvider = FutureProvider<Allowance?>((ref) async {
  final api = ref.watch(apiProvider);
  final tier = ref.watch(settingsProvider.select((s) => s.tier));
  if (!api.enabled) return null;
  try {
    final j = await api.speechUsage(tier: tier.name);
    if (j['available'] != true) return null;
    final day = DateTime.tryParse('${j['day']}') ?? DateTime.now().toUtc();
    return Allowance(
      used: (((j['chars_used'] as num?)?.toInt() ?? 0) / speechCharsPerMinute).ceil(),
      limit: (((j['chars_limit'] as num?)?.toInt() ?? 0) / speechCharsPerMinute).floor(),
      renews: DateTime.utc(day.year, day.month, day.day + 1),
    );
  } catch (_) {
    return null;
  }
});
