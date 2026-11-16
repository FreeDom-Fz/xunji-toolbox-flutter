import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/checkin/engine/checkin_engine.dart';
import 'package:studyapp/checkin/models/checkin_models.dart';
import 'package:studyapp/checkin/pages/checkin_page.dart';
import 'package:studyapp/theme/app_theme.dart';

/// 打卡模块：连续天数口径、本地存储、备份恢复与一条页面主流程
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('连续天数', () {
    test('今天已打，从今天往回数', () {
      final Set<String> days = <String>{
        checkInDayKey(DateTime(2026, 11, 14)),
        checkInDayKey(DateTime(2026, 11, 15)),
        checkInDayKey(DateTime(2026, 11, 16)),
      };
      expect(CheckInEngine.currentStreak(days, DateTime(2026, 11, 16, 20)), 3);
    });

    test('今天没打但昨天打了，连续天数保留到今晚结束', () {
      final Set<String> days = <String>{checkInDayKey(DateTime(2026, 11, 14)), checkInDayKey(DateTime(2026, 11, 15))};
      expect(CheckInEngine.currentStreak(days, DateTime(2026, 11, 16, 8)), 2);
    });

    test('前天就断了，连续归零', () {
      final Set<String> days = <String>{checkInDayKey(DateTime(2026, 11, 13))};
      expect(CheckInEngine.currentStreak(days, DateTime(2026, 11, 16)), 0);
    });

    test('最长连续跨月与跨年都能正确累计', () {
      final Set<String> days = <String>{
        checkInDayKey(DateTime(2025, 12, 30)),
        checkInDayKey(DateTime(2025, 12, 31)),
        checkInDayKey(DateTime(2026, 1, 1)),
        checkInDayKey(DateTime(2026, 1, 3)),
      };
      expect(CheckInEngine.longestStreak(days), 3);
      expect(CheckInEngine.monthCount(days, 2026, 1), 2);
    });

    test('月历从周一开始，二月天数按闰年算', () {
      expect(CheckInEngine.leadingBlanks(DateTime(2026, 11)), 6);
      expect(CheckInEngine.daysInMonth(DateTime(2028, 2)), 29);
      expect(CheckInEngine.daysInMonth(DateTime(2026, 2)), 28);
    });
  });

  group('存储与备份', () {
    final CheckInStore store = CheckInStore.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
    });

    test('新建、打卡、取消打卡、再读一遍', () async {
      final CheckInHabit? habit = await store.addHabit(name: '背单词', icon: 'book');
      expect(habit, isNotNull);
      final String id = habit!.id;

      final DateTime day = DateTime(2026, 11, 16, 9);
      expect(await store.toggleDay(id, day, now: day), isTrue);
      expect(store.habits.single.checkedOn(day), isTrue);
      expect(await store.toggleDay(id, day, now: day), isFalse);
      expect(store.habits.single.checkedOn(day), isFalse);

      await store.toggleDay(id, day, now: day);
      await store.load(force: true);
      expect(store.habits.single.name, '背单词');
      expect(store.habits.single.checkedOn(day), isTrue);
    });

    test('未来日期不能打卡', () async {
      final CheckInHabit habit = (await store.addHabit(name: '跑步', icon: 'run'))!;
      final DateTime now = DateTime(2026, 11, 16);
      expect(await store.toggleDay(habit.id, DateTime(2026, 11, 17), now: now), isFalse);
      expect(store.habits.single.isEmpty, isTrue);
    });

    test('改名和删除', () async {
      final CheckInHabit habit = (await store.addHabit(name: '跑步', icon: 'run'))!;
      expect(await store.updateHabit(habit.id, name: '晨跑', icon: 'check'), isTrue);
      expect(store.habits.single.name, '晨跑');
      expect(await store.deleteHabit(habit.id), isTrue);
      expect(store.habits, isEmpty);
    });

    test('备份能整体恢复，坏数据会被拒绝', () async {
      final CheckInHabit habit = (await store.addHabit(name: '喝水', icon: 'water'))!;
      await store.toggleDay(habit.id, DateTime(2026, 11, 15), now: DateTime(2026, 11, 16));
      final String backup = store.backupJson();

      await store.deleteHabit(habit.id);
      expect(store.habits, isEmpty);
      await store.restoreFromJson(backup);
      expect(store.habits.single.name, '喝水');
      expect(store.habits.single.days.length, 1);

      await expectLater(store.restoreFromJson('[]'), throwsA(isA<FormatException>()));
      expect(store.habits.single.name, '喝水');
    });
  });

  group('页面', () {
    final CheckInStore store = CheckInStore.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
    });

    Widget app(Widget child) => MaterialApp(
      theme: buildAppTheme(AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light), Brightness.light),
      home: child,
    );

    testWidgets('新建打卡项后能打卡、进详情、补卡并删除', (WidgetTester tester) async {
      await tester.pumpWidget(app(const CheckInPage()));
      await tester.pumpAndSettle();
      expect(find.text('还没有打卡项'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('checkin_empty_add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('checkin_name')), '背单词');
      await tester.tap(find.byKey(const ValueKey<String>('checkin_save')));
      await tester.pumpAndSettle();

      expect(find.text('背单词'), findsOneWidget);
      expect(store.habits.length, 1);
      final String id = store.habits.single.id;
      final DateTime now = DateTime.now();

      await tester.tap(find.byKey(ValueKey<String>('checkin_toggle_$id')));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('全部完成'), findsOneWidget);
      expect(store.habits.single.checkedOn(now), isTrue);

      await tester.tap(find.byKey(ValueKey<String>('checkin_habit_$id')));
      await tester.pumpAndSettle();
      expect(find.text('连续'), findsOneWidget);
      expect(find.text('最长'), findsOneWidget);
      expect(find.text('累计'), findsOneWidget);

      final String todayKey = checkInDayKey(now);
      final Finder todayCell = find.byKey(ValueKey<String>('checkin_day_$todayKey'));
      await tester.ensureVisible(todayCell);
      await tester.pumpAndSettle();
      await tester.tap(todayCell);
      await tester.pumpAndSettle();
      expect(store.habits.single.checkedOn(now), isFalse);

      await tester.tap(find.byKey(const ValueKey<String>('checkin_delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(store.habits, isEmpty);
      expect(find.text('还没有打卡项'), findsOneWidget);
    });
  });
}
