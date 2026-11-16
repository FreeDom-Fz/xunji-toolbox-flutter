import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/countdown/models/countdown_models.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/review/review_models.dart';
import 'package:studyapp/review/review_service.dart';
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

  test('归档和未来目标不计入年视图，今天的目标当天计入', () async {
    final CountdownStore store = CountdownStore.instance;
    await store.upsert(
      CountdownEvent(
        id: 'scope_past',
        title: '已经到过的日子',
        target: DateTime(2026, 10, 1),
        hasTime: false,
      ),
    );
    await store.upsert(
      CountdownEvent(
        id: 'scope_archived',
        title: '已归档',
        target: DateTime(2026, 10, 1),
        hasTime: false,
        archived: true,
      ),
    );
    await store.upsert(
      CountdownEvent(
        id: 'scope_future',
        title: '还没到',
        target: DateTime(2026, 12, 25),
        hasTime: false,
      ),
    );
    await store.upsert(
      CountdownEvent(
        id: 'scope_today',
        title: '今天',
        target: DateTime(2026, 11, 16),
        hasTime: true,
        remindHour: 20,
        remindMinute: 0,
      ),
    );

    final YearReview year = ReviewService.year(
      2026,
      now: DateTime(2026, 11, 16, 10),
    );
    expect(year.records, 2);
    expect(year.activeDays, 2);
    expect(year.months[9].days[0].records, 1, reason: '10 月 1 日计入');
    expect(year.months[10].days[15].records, 1, reason: '今天计入，即使时间还没到');
    expect(year.months[11].days[24].records, 0, reason: '12 月 25 日还没到，不计入');
  });
}
