import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../data/api_client.dart';
import '../data/settings.dart';
import '../data/settings_provider.dart';
import '../l10n/l10n.dart';

/// Google Play subscription products (each with "monthly" and "yearly" base
/// plans), matching server/src/billing/play.ts.
const planProductIds = {
  Tier.lite: 'bookreel_lite',
  Tier.plus: 'bookreel_plus',
  Tier.pro: 'bookreel_pro',
  Tier.scholar: 'bookreel_scholar',
};

Tier? tierForProduct(String productId) => planProductIds.entries.where((e) => e.value == productId).firstOrNull?.key;

/// One way to buy a plan, at the price Play shows in the buyer's country.
class PlanOffer {
  const PlanOffer({required this.tier, required this.yearly, required this.price, this.trial, this.handle});
  final Tier tier;
  final bool yearly;

  /// Localised, e.g. "₹149" or "$3.99".
  final String price;

  /// A free trial on this offer, e.g. "7 days".
  final String? trial;

  /// The store's own product object.
  final Object? handle;
}

enum PurchaseState { pending, owned, error, canceled }

class StorePurchase {
  const StorePurchase({required this.productId, required this.token, required this.state, this.error, this.handle});
  final String productId;

  /// Play's purchase token, verified by the server.
  final String token;
  final PurchaseState state;
  final String? error;
  final Object? handle;
}

/// The store, behind a seam so the purchase flow can be tested.
abstract class StoreGateway {
  Future<bool> available();
  Future<List<PlanOffer>> offers();
  Stream<List<StorePurchase>> get purchases;
  Future<void> buy(PlanOffer offer, {StorePurchase? replacing});
  Future<void> finish(StorePurchase purchase);
  Future<void> restore();
}

/// Google Play through the official in_app_purchase plugin.
class PlayStoreGateway implements StoreGateway {
  final InAppPurchase _iap = InAppPurchase.instance;

  @override
  Future<bool> available() => _iap.isAvailable();

  static String? _period(String iso) {
    final m = RegExp(r'^P(\d+)([DWMY])$').firstMatch(iso);
    if (m == null) return null;
    final n = int.parse(m.group(1)!);
    return switch (m.group(2)) {
      'D' => trn(n, '{n} day', '{n} days'),
      'W' => trn(n, '{n} week', '{n} weeks'),
      'M' => trn(n, '{n} month', '{n} months'),
      _ => trn(n, '{n} year', '{n} years'),
    };
  }

  @override
  Future<List<PlanOffer>> offers() async {
    final res = await _iap.queryProductDetails(planProductIds.values.toSet());
    final best = <String, PlanOffer>{};
    for (final pd in res.productDetails) {
      if (pd is! GooglePlayProductDetails) continue;
      final index = pd.subscriptionIndex;
      final details = pd.productDetails.subscriptionOfferDetails;
      final tier = tierForProduct(pd.id);
      if (index == null || details == null || index >= details.length || tier == null) continue;
      final o = details[index];
      final free = o.pricingPhases.where((p) => p.priceAmountMicros == 0).firstOrNull;
      final regular = o.pricingPhases.isEmpty ? null : o.pricingPhases.last;
      final offer = PlanOffer(
        tier: tier,
        yearly: o.basePlanId.contains('year'),
        price: regular?.formattedPrice ?? pd.price,
        trial: free == null ? null : _period(free.billingPeriod),
        handle: pd,
      );
      // Play lists only the offers this buyer may take; prefer one with a trial.
      final key = '${pd.id}|${o.basePlanId}';
      if (!best.containsKey(key) || (offer.trial != null && best[key]!.trial == null)) best[key] = offer;
    }
    return best.values.toList();
  }

  @override
  Stream<List<StorePurchase>> get purchases => _iap.purchaseStream.map((list) => [
        for (final p in list)
          StorePurchase(
            productId: p.productID,
            token: p.verificationData.serverVerificationData,
            state: switch (p.status) {
              PurchaseStatus.pending => PurchaseState.pending,
              PurchaseStatus.purchased || PurchaseStatus.restored => PurchaseState.owned,
              PurchaseStatus.error => PurchaseState.error,
              PurchaseStatus.canceled => PurchaseState.canceled,
            },
            error: p.error?.message,
            handle: p,
          ),
      ]);

  @override
  Future<void> buy(PlanOffer offer, {StorePurchase? replacing}) async {
    final old = replacing?.handle;
    await _iap.buyNonConsumable(
      purchaseParam: GooglePlayPurchaseParam(
        productDetails: offer.handle! as ProductDetails,
        // Switching plans: Play prorates the time left on the old one.
        changeSubscriptionParam: old is GooglePlayPurchaseDetails
            ? ChangeSubscriptionParam(oldPurchaseDetails: old, replacementMode: ReplacementMode.withTimeProration)
            : null,
      ),
    );
  }

  @override
  Future<void> finish(StorePurchase purchase) async {
    final h = purchase.handle;
    if (h is PurchaseDetails && h.pendingCompletePurchase) await _iap.completePurchase(h);
  }

  @override
  Future<void> restore() => _iap.restorePurchases();
}

/// What happened to a purchase, so it can be said with what to do next
/// (PREMIUM_AUDIT §3): a payment the bank holds, one declined, one Play took
/// that the server couldn't confirm yet, no connection, Play that wouldn't
/// open, a restore that found nothing.
enum BillingProblem { pending, declined, unconfirmed, offline, playUnavailable, nothingToRestore }

@immutable
class BillingState {
  const BillingState({
    this.live = false,
    this.offers = const [],
    this.busy = false,
    this.problem,
    this.expiresAt,
    this.lastOffer,
    this.ended,
    this.endedOn,
  });

  /// Plans can be bought here (store reachable, server verifies, products set up).
  final bool live;
  final List<PlanOffer> offers;
  final bool busy;
  final BillingProblem? problem;

  /// When the current plan renews or ends.
  final DateTime? expiresAt;

  /// The plan last asked for (to try again).
  final PlanOffer? lastOffer;

  /// A plan that ended (went back to Free), and when.
  final Tier? ended;
  final DateTime? endedOn;

  /// The problem in words.
  String? get message => switch (problem) {
        BillingProblem.pending => tr('Some payments take a few minutes. Keep reading: your plan switches on by itself, and we’ll tell you.'),
        BillingProblem.declined => tr('The payment didn’t go through. Nothing was charged.'),
        BillingProblem.unconfirmed => tr('Google Play took the payment, but we couldn’t confirm it yet. It’s safe: tap Restore in a little while.'),
        BillingProblem.offline => tr('You’re offline: your plan switches on as soon as you’re back online.'),
        BillingProblem.playUnavailable => tr('Couldn’t open Google Play. Try again in a moment.'),
        BillingProblem.nothingToRestore => tr('No Cloro subscription on this Google account. Signed in to Google Play with another one?'),
        null => null,
      };

  PlanOffer? offer(Tier tier, {required bool yearly}) => offers.where((o) => o.tier == tier && o.yearly == yearly).firstOrNull;

  BillingState copyWith({
    bool? live,
    List<PlanOffer>? offers,
    bool? busy,
    BillingProblem? problem,
    bool clearProblem = false,
    DateTime? expiresAt,
    PlanOffer? lastOffer,
    Tier? ended,
    DateTime? endedOn,
  }) =>
      BillingState(
        live: live ?? this.live,
        offers: offers ?? this.offers,
        busy: busy ?? this.busy,
        problem: clearProblem ? null : (problem ?? this.problem),
        expiresAt: expiresAt ?? this.expiresAt,
        lastOffer: lastOffer ?? this.lastOffer,
        ended: ended ?? this.ended,
        endedOn: endedOn ?? this.endedOn,
      );
}

/// Subscriptions (DESIGN.md §6, IMPLEMENTATION_PLAN.md Phase 8): buys plans in
/// Play, has the server verify every purchase, and takes the plan from the
/// server's answer, so a plan follows the account and ends with the
/// subscription.
class BillingController extends Notifier<BillingState> {
  /// Tests replace the store.
  static StoreGateway Function() gatewayFactory = PlayStoreGateway.new;

  StoreGateway? _store;
  StreamSubscription<List<StorePurchase>>? _sub;
  StorePurchase? _active;

  @override
  BillingState build() {
    ref.onDispose(() => _sub?.cancel());
    scheduleMicrotask(_init);
    return const BillingState();
  }

  Future<void> _init() async {
    final api = ref.read(apiProvider);
    if (!api.enabled) return; // purchases can't be verified without the server
    await refreshEntitlement();
    try {
      final store = _store = gatewayFactory();
      if (!await store.available()) return;
      _sub = store.purchases.listen(_onPurchases);
      final offers = await store.offers();
      state = state.copyWith(live: offers.isNotEmpty, offers: offers);
    } catch (e) {
      debugPrint('Billing unavailable: $e');
    }
  }

  /// Takes the plan the server has on record (when billing is enforced).
  Future<void> refreshEntitlement() async {
    try {
      final e = await ref.read(apiProvider).entitlement();
      _apply(e);
    } catch (_) {
      // Offline: keep the plan we have.
    }
  }

  void _apply(Map<String, dynamic> e) {
    final tier = Tier.values.where((t) => t.name == e['tier']).firstOrNull ?? Tier.free;
    final expires = e['expires_at'] == null ? null : DateTime.tryParse(e['expires_at'] as String);
    final before = ref.read(settingsProvider).tier;
    if (e['enforced'] == true || tier != Tier.free) {
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(tier: tier));
    }
    // A plan that ended: said, kindly, with a way to renew (not a silent drop to Free).
    if (e['enforced'] == true && before.paid && tier == Tier.free) {
      state = state.copyWith(expiresAt: expires, ended: before, endedOn: (expires ?? state.expiresAt ?? DateTime.now()).toLocal());
      return;
    }
    state = state.copyWith(expiresAt: expires);
  }

  bool _restoredAny = false;

  Future<void> _onPurchases(List<StorePurchase> list) async {
    for (final p in list) {
      switch (p.state) {
        case PurchaseState.pending:
          // Nothing to wait for on this screen: it switches on by itself.
          state = state.copyWith(busy: false, problem: BillingProblem.pending);
        case PurchaseState.canceled:
          state = state.copyWith(busy: false, clearProblem: true);
        case PurchaseState.error:
          if (p.error != null) debugPrint('Purchase failed: ${p.error}');
          state = state.copyWith(busy: false, problem: BillingProblem.declined);
        case PurchaseState.owned:
          _restoredAny = true;
          try {
            _apply(await ref.read(apiProvider).verifyPurchase(productId: p.productId, purchaseToken: p.token));
            _active = p;
            state = state.copyWith(busy: false, clearProblem: true);
          } on ApiException catch (e) {
            debugPrint('Purchase not confirmed: ${e.status}');
            state = state.copyWith(busy: false, problem: BillingProblem.unconfirmed);
            continue;
          } catch (_) {
            state = state.copyWith(busy: false, problem: BillingProblem.offline);
            continue;
          }
          // Acknowledge only what the server confirmed: an unacknowledged
          // purchase is redelivered, and Play refunds it after 3 days.
          await _store?.finish(p);
      }
    }
  }

  Future<void> buy(PlanOffer offer) async {
    final store = _store;
    if (store == null) return;
    state = state.copyWith(busy: true, clearProblem: true, lastOffer: offer);
    try {
      await store.buy(offer, replacing: _active);
    } catch (e) {
      debugPrint('Google Play would not open: $e');
      state = state.copyWith(busy: false, problem: BillingProblem.playUnavailable);
    }
  }

  /// Asks Play for this account's purchases. Finding none says so (a tap
  /// that seems to do nothing is the worst answer).
  Future<void> restore() async {
    state = state.copyWith(clearProblem: true);
    _restoredAny = false;
    await _store?.restore();
    await refreshEntitlement();
    // Play answers through the purchase stream: a moment for it to.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!_restoredAny && !ref.read(settingsProvider).tier.paid && state.problem == null) {
      state = state.copyWith(problem: BillingProblem.nothingToRestore);
    }
  }

  /// Tries the plan last asked for again.
  Future<void> retry() async {
    final offer = state.lastOffer;
    if (offer != null) await buy(offer);
  }
}

final billingProvider = NotifierProvider<BillingController, BillingState>(BillingController.new);
