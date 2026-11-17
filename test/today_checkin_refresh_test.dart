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

    expect(find.byKey(const ValueKey<String>('today_empty')), findsOneWidget);
    expect(find.text('晨读'), findsNothing);

    await checkins.toggleDay(habit!.id, now);
    await tester.pump();

    // 打卡后概览出现（1 条 · 1 天有记录），流水里能看到这条打卡。
    expect(
      find.byKey(const ValueKey<String>('today_summary_records')),
      findsOneWidget,
    );
    expect(find.text('晨读'), findsWidgets);
    expect(find.textContaining('打卡 · 当天'), findsOneWidget);
  });
}
