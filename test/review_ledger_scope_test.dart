import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/review/review_models.dart';
import 'package:studyapp/review/review_service.dart';
import 'package:studyapp/search/search_models.dart';
import 'package:studyapp/search/search_service.dart';
import 'package:studyapp/work/data/work_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await CheckInStore.instance.load(force: true);
    await MemoStore.instance.load();
    await LedgerStore.instance.load(force: true);
    await FocusStore.instance.load(force: true);
    await WorkStore.instance.load(force: true);
    await FitStore.instance.load(force: true);
    await CountdownStore.instance.load();
  });

  test('今日流水与年度汇总都包含全部账本', () async {
    final LedgerStore ledger = LedgerStore.instance;
    final LedgerBook firstBook = ledger.activeBook!;
    final String firstAccountId = ledger.accounts.first.id;

    await ledger.addEntry(
      type: EntryType.expense,
      amountCents: 1000,
      accountId: firstAccountId,
      bookId: firstBook.id,
      time: DateTime(2026, 11, 14, 9),
      note: '早饭',
    );

    final LedgerBook secondBook = await ledger.addBook('副账本');
    final String secondAccountId = ledger.accounts.first.id;
    await ledger.addEntry(
      type: EntryType.expense,
      amountCents: 2000,
      accountId: secondAccountId,
      bookId: secondBook.id,
      time: DateTime(2026, 11, 14, 12),
      note: '午饭',
    );

    final TodaySnapshot snap = SearchService.today(day: DateTime(2026, 11, 14));
    expect(snap.expenseCents, 3000);
    expect(
      snap.entries.where((TodayEntry e) => e.module == SearchModule.ledger),
      hasLength(2),
    );
    expect(
      snap.entries.any((TodayEntry e) => e.meta.contains('副账本')),
      isTrue,
      reason: '多账本时流水要标出账本名',
    );

    final YearReview year = ReviewService.year(
      2026,
      now: DateTime(2026, 11, 16),
    );
    expect(year.records, 2);
    expect(year.activeDays, 1);
    expect(year.expenseCents, 3000);
  });
}
