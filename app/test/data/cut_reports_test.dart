import 'dart:io';

import 'package:book_reel/data/api_client.dart';
import 'package:book_reel/data/cut_reports.dart';
import 'package:book_reel/data/json_store.dart';
import 'package:book_reel/data/store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';

/// "This cut feels wrong" is recorded, not just thanked for (PREMIUM_AUDIT #1).
void main() {
  late Directory dir;
  late JsonStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cut_reports');
    store = await JsonStore.open(dir);
  });

  tearDown(() async {
    await store.flush();
    dir.deleteSync(recursive: true);
  });

  CutReport report({String text = '', CutProblem? problem = CutProblem.midThought}) => CutReport(
        bookId: 'bk',
        bookTitle: 'Walden',
        chapter: 2,
        startSid: 'c1.b4.s0',
        endSid: 'c1.b4.s3',
        source: 'rules',
        length: 'standard',
        at: DateTime(2026, 11, 30, 9),
        problem: problem,
        text: text,
      );

  test('kept on the phone, sent with the next sync, once', () async {
    final server = FakeServer();
    final c = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(BookReelApi(baseUrl: 'http://fake', deviceId: 'dev1', httpClient: server.client)),
    ]);
    addTearDown(c.dispose);
    final reports = c.read(cutReportsProvider.notifier);
    reports.add(report(text: 'Where I lived, and what I lived for.'));
    await reports.flush(); // the pass the report started: never twice
    await reports.flush();
    expect(server.feedback, hasLength(1));
    expect(server.feedback.single['kind'], 'cut');
    expect(server.feedback.single['message'], contains('cut mid-thought'));
    expect(server.feedback.single['message'], contains('c1.b4.s0 – c1.b4.s3'));
    expect(server.feedback.single['message'], contains('Where I lived'));
    expect(c.read(cutReportsProvider).single.sent, isTrue);

    // Read back after a restart.
    final again = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    addTearDown(again.dispose);
    expect(again.read(cutReportsProvider).single.problem, CutProblem.midThought);
    expect(again.read(cutReportsProvider).single.sent, isTrue);
  });

  test('without a server they wait, and go with feedback shared from the phone', () {
    final c = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(store),
      apiProvider.overrideWithValue(BookReelApi(baseUrl: '', deviceId: 'dev1')),
    ]);
    addTearDown(c.dispose);
    final reports = c.read(cutReportsProvider.notifier);
    for (var i = 0; i < CutReportsNotifier.kept + 5; i++) {
      reports.add(report(problem: i.isEven ? null : CutProblem.tooLong));
    }
    expect(c.read(cutReportsProvider), hasLength(CutReportsNotifier.kept), reason: 'the newest are kept');
    expect(reports.unsent, hasLength(CutReportsNotifier.kept));
    expect(reports.unsent.first.message, contains('Cut report:'));
    reports.markAllSent();
    expect(reports.unsent, isEmpty);
  });
}
