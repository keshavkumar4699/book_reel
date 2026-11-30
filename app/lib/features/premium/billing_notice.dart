import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_provider.dart';
import '../../l10n/l10n.dart';
import '../../services/billing.dart';
import '../../services/system_links.dart';
import '../../ui/kit.dart';
import '../settings/feedback_sheet.dart';

/// What happened to a purchase, in words, with what to do next
/// (PREMIUM_AUDIT §3): a declined payment can check the payment method, try
/// again or reach us; nothing to restore can open Google Play. And a plan
/// that ended says so kindly, with Renew.
class BillingNotice extends ConsumerWidget {
  const BillingNotice({super.key, this.center = false});

  final bool center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kit = Kit.of(context);
    final billing = ref.watch(billingProvider);
    final store = ref.read(billingProvider.notifier);
    final tier = ref.watch(settingsProvider.select((s) => s.tier));
    final problem = billing.problem;
    final ended = !tier.paid ? billing.ended : null;
    if (problem == null && ended == null) return const SizedBox.shrink();
    Widget action(String label, VoidCallback onPressed) => KitButton.ghost(label: label, compact: true, onPressed: onPressed);
    final renew = ended == null ? null : billing.offer(ended, yearly: false);
    final actions = [
      if (problem == BillingProblem.declined) ...[
        action(tr('Check payment method'), () => SystemLinks.openUrl(SystemLinks.playPayments)),
        action(tr('Try again'), store.retry),
        action(tr('Contact us'), () => showFeedbackSheet(context, kind: FeedbackKind.problem, message: 'A payment didn’t go through.')),
      ],
      if (problem == BillingProblem.playUnavailable) action(tr('Try again'), store.retry),
      if (problem == BillingProblem.unconfirmed) action(tr('Restore purchases'), store.restore),
      if (problem == BillingProblem.nothingToRestore) action(tr('Open Google Play'), () => SystemLinks.openUrl(SystemLinks.playSubscriptions)),
      if (problem == null && renew != null) action(tr('Renew'), () => store.buy(renew)),
    ];
    final align = center ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (problem != null)
          Text(billing.message!, textAlign: align, style: kit.caption.copyWith(color: problem == BillingProblem.declined ? kit.danger : kit.ink))
        else if (ended != null)
          Text(
            tr('Your {plan} plan ended on {date}. Your books and notes are all here.', {
              'plan': ended.label,
              'date': MaterialLocalizations.of(context).formatMediumDate(billing.endedOn ?? DateTime.now()),
            }),
            textAlign: align,
            style: kit.caption.copyWith(color: kit.ink),
          ),
        if (actions.isNotEmpty) Wrap(alignment: center ? WrapAlignment.center : WrapAlignment.start, spacing: 4, children: actions),
      ]),
    );
  }
}
