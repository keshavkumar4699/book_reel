import 'dart:io';

import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/settings.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:book_reel/features/premium/billing_notice.dart';
import 'package:book_reel/services/billing.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A purchase's worst moments, said with what to do (PREMIUM_AUDIT §3).
class _Fixed extends BillingController {
  _Fixed(this.fixed);
  final BillingState fixed;
  @override
  BillingState build() => fixed;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('billing_notice'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<void> show(WidgetTester tester, BillingState state) async {
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = ProviderContainer(overrides: [
        storeProvider.overrideWithValue(await JsonStore.open(dir)),
        billingProvider.overrideWith(() => _Fixed(state)),
      ]);
    });
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildAppTheme(Kit.appLight), home: const Scaffold(body: Center(child: BillingNotice()))),
    ));
    await tester.pump();
  }

  testWidgets('declined: nothing charged, and three ways on', (tester) async {
    await show(tester, const BillingState(problem: BillingProblem.declined));
    expect(find.text('The payment didn’t go through. Nothing was charged.'), findsOneWidget);
    for (final a in ['Check payment method', 'Try again', 'Contact us']) {
      expect(find.text(a), findsOneWidget, reason: a);
    }
  });

  testWidgets('pending: keep reading, it switches on by itself', (tester) async {
    await show(tester, const BillingState(problem: BillingProblem.pending));
    expect(find.textContaining('switches on by itself'), findsOneWidget);
    expect(find.byType(KitButton), findsNothing);
  });

  testWidgets('nothing to restore: said, with Google Play a tap away', (tester) async {
    await show(tester, const BillingState(problem: BillingProblem.nothingToRestore));
    expect(find.textContaining('No Cloro subscription on this Google account'), findsOneWidget);
    expect(find.text('Open Google Play'), findsOneWidget);
  });

  testWidgets('a plan that ended: kindly, with when, and Renew', (tester) async {
    await show(
      tester,
      BillingState(
        ended: Tier.lite,
        endedOn: DateTime(2026, 12, 3),
        offers: const [PlanOffer(tier: Tier.lite, yearly: false, price: r'$3.99')],
      ),
    );
    expect(find.textContaining('Your Lite plan ended on'), findsOneWidget);
    expect(find.textContaining('Your books and notes are all here.'), findsOneWidget);
    expect(find.text('Renew'), findsOneWidget);
  });

  testWidgets('nothing wrong, nothing shown', (tester) async {
    await show(tester, const BillingState());
    expect(find.byType(Text), findsNothing);
  });
}
