import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/settings.dart';
import '../../data/settings_provider.dart';
import '../../l10n/l10n.dart';
import '../../services/billing.dart';
import '../../ui/haptics.dart';
import '../../ui/kit.dart';
import '../settings/settings_screen.dart' show PlanPicker;

/// The logo's red-orange: the Premium screen's own colours (the rest of the
/// app keeps them for the flame, the liked heart and badges).
const _gradientForPremium = Kit.gradient;

/// What the plan adds, for the premium screen.
class PremiumFeature {
  const PremiumFeature(this.icon, this.title, this.detail);
  final IconData icon;
  final String title;
  final String detail;
}

/// Lite's features (the plan bought from the premium screen).
List<PremiumFeature> liteFeatures() => [
      PremiumFeature(Icons.auto_awesome_rounded, tr('Claude reads your books'),
          tr('Cards cut where each thought ends, and the line that matters drawn big and bold.')),
      PremiumFeature(Icons.landscape_rounded, tr('Scenes that follow the story'), tr('Auto scenes change with each chapter’s mood.')),
      PremiumFeature(Icons.font_download_rounded, tr('A typeface for every book'), tr('Each book gets a font chosen for its voice.')),
      PremiumFeature(Icons.ac_unit_rounded, tr('Two streak freezes a week'), tr('Miss a day now and then without losing your streak.')),
    ];

/// Cloro's premium screen (the Lite plan), in front of the app as it opens
/// on the Free plan once it has been used for a couple of days (see
/// `premiumDue`): what the plan adds, its price in Play's currency, and one
/// button to Google Play's purchase sheet. Always easy to close.
class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> with TickerProviderStateMixin {
  /// Everything comes in once, one line after another.
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  /// The logo's glow breathes, and a light passes over the button now and then.
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _idle.dispose();
    super.dispose();
  }

  /// Closed: the app as it was underneath. (Its own navigator: the app's
  /// root, over the tabs.)
  void _close() => Navigator.of(context).maybePop();

  /// One tap to Google Play's purchase sheet for Lite; without Play
  /// subscriptions in this build, the plans themselves.
  void _start() {
    final billing = ref.read(billingProvider);
    final offer = billing.offer(Tier.lite, yearly: false);
    Haptics.tap();
    if (billing.live && offer != null) {
      ref.read(billingProvider.notifier).buy(offer);
    } else {
      showKitSheet<void>(context, title: tr('Plan'), subtitle: tr('Each plan reads your books with a stronger model'), builder: (_) => const PlanPicker());
    }
  }

  /// A part of the page coming in: [at] (0–1) is when it starts.
  Widget _in(double at, Widget child) {
    final curve = CurvedAnimation(parent: _enter, curve: Interval(at, math.min(1, at + 0.45), curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(curve), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final billing = ref.watch(billingProvider);
    // Bought: the screen goes, with a word of welcome.
    ref.listen(settingsProvider.select((s) => s.tier), (before, now) {
      if (now.paid && !(before?.paid ?? false)) {
        Haptics.success();
        showKitToast(context, tr('Welcome to {plan}', {'plan': now.label}), emoji: '✨');
        _close();
      }
    });
    final offer = billing.offer(Tier.lite, yearly: false);
    final price = offer?.price ?? '\$${Tier.lite.usdPerMonth.toStringAsFixed(2)}';
    final features = liteFeatures();
    return Scaffold(
      backgroundColor: kit.base,
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            // What Lite adds, scrolling if the screen is short; the button stays in reach below.
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 16),
                children: [
                  _in(0, Center(child: _Glow(animation: _idle))),
                  const SizedBox(height: 20),
                  _in(0.05, Text(tr('Cloro Lite'), textAlign: TextAlign.center, style: kit.display.copyWith(fontSize: 34))),
                  const SizedBox(height: 8),
                  _in(
                    0.1,
                    Text(tr('Your books, read by AI. The best of Cloro, every day.'),
                        textAlign: TextAlign.center, style: kit.body.copyWith(color: kit.inkSoft, height: 1.4)),
                  ),
                  const SizedBox(height: 28),
                  for (final (i, f) in features.indexed) ...[
                    _in(0.18 + i * 0.08, _FeatureRow(feature: f)),
                    const SizedBox(height: 16),
                  ],
                  _in(
                    0.5,
                    Text(tr('And everything you have now: reels, listening, highlights, notes, stats and sharing.'),
                        textAlign: TextAlign.center, style: kit.caption),
                  ),
                  const SizedBox(height: 18),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    _Link(
                      label: tr('See all plans'),
                      onTap: () => showKitSheet<void>(context,
                          title: tr('Plan'), subtitle: tr('Each plan reads your books with a stronger model'), builder: (_) => const PlanPicker()),
                    ),
                    Text('  ·  ', style: kit.caption),
                    _Link(label: tr('Restore purchases'), onTap: billing.busy ? null : () => ref.read(billingProvider.notifier).restore()),
                  ]),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    _Link(label: tr('Terms of use'), small: true, onTap: () => context.push('/legal/terms')),
                    Text('  ·  ', style: kit.caption),
                    _Link(label: tr('Privacy policy'), small: true, onTap: () => context.push('/legal/privacy')),
                  ]),
                ],
              ),
            ),
            // The one button, always in reach.
            _in(
              0.55,
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (offer?.trial != null) ...[
                    Text(tr('Free for {trial}, then {price} a month', {'trial': offer!.trial, 'price': price}),
                        textAlign: TextAlign.center, style: kit.strong),
                    const SizedBox(height: 10),
                  ],
                  _StartButton(label: tr('Start Lite'), price: tr('{price} a month', {'price': price}), shine: _idle, busy: billing.busy, onPressed: _start),
                  if (billing.message != null) ...[
                    const SizedBox(height: 8),
                    Text(billing.message!, textAlign: TextAlign.center, style: kit.caption.copyWith(color: kit.ink)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    tr('Renews every month until you cancel in Google Play. Cancel any time.'),
                    textAlign: TextAlign.center,
                    style: kit.caption.copyWith(fontSize: 12),
                  ),
                  KitButton.ghost(label: tr('Not now'), compact: true, onPressed: _close),
                ]),
              ),
            ),
          ]),
          Positioned(
            top: 4,
            right: 8,
            child: KitIconButton(icon: Icons.close_rounded, semanticLabel: tr('Close'), glass: false, onPressed: _close),
          ),
        ]),
      ),
    );
  }
}

/// The logo with Cloro's red-orange Premium glow behind it, breathing.
class _Glow extends StatelessWidget {
  const _Glow({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final t = 0.5 - 0.5 * math.cos(animation.value * 2 * math.pi);
          return Container(
            width: 132,
            height: 132,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // The logo's own colours, as a soft halo (Premium only).
              gradient: RadialGradient(colors: [
                _gradientForPremium.colors.first.withValues(alpha: 0.20 + 0.10 * t),
                _gradientForPremium.colors.last.withValues(alpha: 0.08 + 0.06 * t),
                _gradientForPremium.colors.last.withValues(alpha: 0),
              ], stops: const [0, 0.55, 1]),
            ),
            child: Transform.scale(scale: 1 + 0.035 * t, child: child),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset('assets/images/logo_512.png', width: 84, height: 84, semanticLabel: 'Cloro'),
        ),
      );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.feature});
  final PremiumFeature feature;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: kit.field, shape: BoxShape.circle),
        child: Icon(feature.icon, size: 22, color: kit.ink),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(feature.title, style: kit.strong),
          const SizedBox(height: 2),
          Text(feature.detail, style: kit.caption.copyWith(height: 1.35)),
        ]),
      ),
    ]);
  }
}

/// The one big button: the logo's Premium gradient, a light passing over it.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.label, required this.price, required this.shine, required this.busy, required this.onPressed});
  final String label;
  final String price;
  final Animation<double> shine;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return KitPressable(
      onTap: busy ? null : onPressed,
      semanticLabel: '$label, $price',
      excludeSemantics: true,
      pressedScale: 0.97,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(children: [
          // The Premium gradient (the logo's colours).
          Container(
            height: 62,
            decoration: const BoxDecoration(gradient: _gradientForPremium),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(label, style: kit.strong.copyWith(color: Colors.white, fontSize: 17)),
                    Text(price, style: kit.caption.copyWith(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
                  ]),
          ),
          // A light sweeping across, once a cycle.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: shine,
                builder: (context, _) {
                  final x = -1.5 + 4.0 * shine.value;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.6, -1),
                        end: Alignment(x + 0.6, 1),
                        colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.small = false});
  final String label;
  final VoidCallback? onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return KitPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(label,
            style: kit.caption.copyWith(fontSize: small ? 12 : 13.5, color: kit.ink, decoration: TextDecoration.underline, decorationColor: kit.inkSoft)),
      ),
    );
  }
}
