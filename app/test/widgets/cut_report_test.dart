import 'package:book_reel/core/segmentation/rule_segmenter.dart';
import 'package:book_reel/data/cut_reports.dart';
import 'package:book_reel/features/reader/cut_report_sheet.dart';
import 'package:book_reel/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// "This cut feels wrong" asks what's off, and a reel too long or too short
/// can change the card length there and then (PREMIUM_AUDIT #1).
void main() {
  Future<(CutProblem?, int)?> ask(WidgetTester tester, CardLength length, {String? chip, required String button}) async {
    (CutProblem?, int)? result;
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Kit.appLight),
      home: Builder(builder: (context) => Scaffold(body: Center(child: KitButton(label: 'Report', onPressed: () async {
        result = await showCutReportSheet(context, length: length);
      })))),
    ));
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    for (final p in CutProblem.values) {
      expect(find.text(p.label), findsOneWidget);
    }
    if (chip != null) {
      await tester.tap(find.text(chip));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('no reason needed; a reason can come with it', (tester) async {
    expect(await ask(tester, CardLength.standard, button: 'Send report'), (null, 0));
    expect(await ask(tester, CardLength.standard, chip: 'Cut mid-thought', button: 'Send report'), (CutProblem.midThought, 0));
  });

  testWidgets('too long: send it, and shorter cards from here on; too short: longer', (tester) async {
    expect(await ask(tester, CardLength.standard, chip: 'Too long', button: 'Send, and use shorter cards'), (CutProblem.tooLong, -1));
    expect(await ask(tester, CardLength.standard, chip: 'Too short', button: 'Send, and use longer cards'), (CutProblem.tooShort, 1));
  });

  testWidgets('no shorter than the shortest', (tester) async {
    expect(await ask(tester, CardLength.snack, chip: 'Too long', button: 'Send report'), (CutProblem.tooLong, 0));
    expect(find.text('Send, and use shorter cards'), findsNothing);
  });
}
