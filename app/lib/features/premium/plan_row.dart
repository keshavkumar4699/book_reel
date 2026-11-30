import 'package:flutter/material.dart';

import '../../data/settings.dart';
import '../../l10n/l10n.dart';
import '../../ui/kit.dart';

/// What a plan adds, in one line.
String planBlurb(Tier t) => switch (t) {
      Tier.free => tr('Cards cut on your phone. Every scene, sound and streak.'),
      Tier.lite => tr('Claude Haiku reads your books: AI emphasis, Auto scenes and book fonts.'),
      Tier.plus => tr('Claude Sonnet: sharper cuts, recaps and quick checks.'),
      Tier.pro => tr('Claude Opus: the deepest reading of dense and difficult books.'),
      Tier.scholar => tr('Claude Fable: our most capable model, for the books that matter most.'),
    };

/// A plan's US price, for builds without Play's local prices.
String usPrice(Tier t) => '\$${t.usdPerMonth.toStringAsFixed(2)}';

/// A price as Cloro says it everywhere (PREMIUM_AUDIT §2.6): "$3.99 a month",
/// "$39.99 a year".
String planPrice(String price, {bool yearly = false}) =>
    yearly ? tr('{price} a year', {'price': price}) : tr('{price} a month', {'price': price});

/// A free trial, then what it costs: "Free for 7 days, then $3.99 a month".
String planTrial(String trial, String price, {bool yearly = false}) => yearly
    ? tr('Free for {trial}, then {price} a year', {'trial': trial, 'price': price})
    : tr('Free for {trial}, then {price} a month', {'trial': trial, 'price': price});

/// One plan, the same wherever plans are listed (PREMIUM_AUDIT §2.6): its
/// name and price, what it adds, Play's free trial when there is one, and
/// what a tap does.
class PlanRow extends StatelessWidget {
  const PlanRow({
    super.key,
    required this.tier,
    this.price,
    this.yearly = false,
    this.trial,
    this.current = false,
    this.action,
    this.onTap,
  });

  final Tier tier;

  /// Play's local price, or [usPrice] without Play; none for Free, or while
  /// Play's prices load.
  final String? price;
  final bool yearly;

  /// Play's free trial, e.g. "7 days" (not shown on the plan you're on).
  final String? trial;

  /// The plan you're on: ticked, with no action.
  final bool current;

  /// "Subscribe" or "Switch".
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final price = this.price;
    final trial = this.trial;
    return KitRow(
      title: !tier.paid
          ? tr('Free')
          : price == null
              ? tier.label
              : tr('{plan} · {price}', {'plan': tier.label, 'price': planPrice(price, yearly: yearly)}),
      subtitle: [
        planBlurb(tier),
        if (trial != null && price != null && !current) '${planTrial(trial, price, yearly: yearly)}.',
      ].join(' '),
      selected: current,
      chevron: false,
      trailing: current || action == null ? null : Text(action!, style: kit.strong.copyWith(decoration: TextDecoration.underline)),
      onTap: current ? null : onTap,
    );
  }
}
