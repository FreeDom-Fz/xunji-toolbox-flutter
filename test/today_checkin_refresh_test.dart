import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/checkin/models/checkin_models.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/search/today_page.dart';
import 'package:studyapp/theme/app_theme.dart';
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
  });

  testWidgets('打卡变化后今日页的年卡和流水立即刷新', (WidgetTester tester) async {
    final CheckInStore checkins = CheckInStore.instance;
    final CheckInHabit? habit = await checkins.addHabit(
      name: '晨读',
      icon: 'book',
    );
    expect(habit, isNotNull);

    final DateTime now = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
          Brightness.light,
        ),
        home: Scaffold(body: TodayPage(day: now)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有记录，点开看看这一年'), findsOneWidget);
    expect(find.text('晨读'), findsNothing);

    await checkins.toggleDay(habit!.id, now);
    await tester.pump();

    expect(find.textContaining('已记录 1 天'), findsOneWidget);
    expect(find.text('晨读'), findsWidgets);
    expect(find.textContaining('打卡 · 当天'), findsOneWidget);
  });
}
