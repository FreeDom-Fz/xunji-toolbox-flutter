import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/work/data/work_store.dart';
import 'package:studyapp/work/engine/work_engine.dart';
import 'package:studyapp/work/models/work_models.dart';
import 'package:studyapp/work/pages/work_page.dart';

WorkShift shift({
  String id = 's1',
  DateTime? day,
  int start = 8 * 60,
  int end = 18 * 60,
  int brk = 60,
  int hourly = 1600,
  ShiftKind kind = ShiftKind.normal,
  String note = '',
}) => WorkShift(
  id: id,
  day: day ?? DateTime(2026, 11, 13),
  startMinute: start,
  endMinute: end,
  breakMinutes: brk,
  hourlyCents: hourly,
  kind: kind,
  note: note,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final WorkStore store = WorkStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await store.load(force: true);
    await store.updateSettings(const WorkSettings());
  });

  group('工时引擎', () {
    test('白班扣掉午休：08:00–18:00 休 60 = 9 小时', () {
      expect(WorkEngine.minutesOf(shift()), 540);
      expect(WorkEngine.durationText(540), '9 小时');
    });

    test('跨零点：18:00–次日 06:00 = 12 小时', () {
      expect(WorkEngine.minutesOf(shift(start: 18 * 60, end: 6 * 60, brk: 0)), 720);
      expect(WorkEngine.crossesMidnight(shift(start: 18 * 60, end: 6 * 60)), isTrue);
      expect(WorkEngine.spanText(shift(start: 18 * 60, end: 6 * 60)), '18:00 – 次日 06:00');
    });

    test('上下班填成同一时刻算 0 分钟，不凭空多一天工资', () {
      expect(WorkEngine.minutesOf(shift(start: 600, end: 600, brk: 0)), 0);
      expect(WorkEngine.payCents(shift(start: 600, end: 600, brk: 0), overtimePercent: 150), 0);
    });

    test('休息比班次还长时按 0 算，不出现负数', () {
      expect(WorkEngine.minutesOf(shift(start: 480, end: 540, brk: 120)), 0);
    });

    test('工资 = 时长 × 时薪；加班再乘倍率', () {
      expect(WorkEngine.payCents(shift(), overtimePercent: 150), 14400);
      expect(WorkEngine.payCents(shift(kind: ShiftKind.overtime), overtimePercent: 150), 21600);
      expect(WorkEngine.payCents(shift(kind: ShiftKind.overtime), overtimePercent: 200), 28800);
    });

    test('按月汇总只算当月，并按各自时薪累加', () {
      final List<WorkShift> all = <WorkShift>[
        shift(id: 'a'),
        shift(id: 'b', hourly: 2000),
        shift(id: 'c', day: DateTime(2026, 10, 31)),
      ];
      final WorkMonthSummary s = WorkEngine.summarize(all, DateTime(2026, 11), overtimePercent: 150);
      expect(s.shiftCount, 2);
      expect(s.workMinutes, 1080);
      expect(s.payCents, 14400 + 18000);
      expect(s.averageHourlyCents, (32400 * 60) ~/ 1080);
    });

    test('同一天多个班次并成一组，日期最近的在上', () {
      final List<WorkDayGroup> groups = WorkEngine.groupByDay(<WorkShift>[
        shift(id: 'a', day: DateTime(2026, 11, 12)),
        shift(id: 'b', day: DateTime(2026, 11, 13), start: 18 * 60, end: 21 * 60, brk: 0),
        shift(id: 'c', day: DateTime(2026, 11, 13)),
      ]);
      expect(groups.length, 2);
      expect(groups.first.day.day, 13);
      expect(groups.first.shifts.length, 2);
      expect(groups.first.shifts.first.startMinute, 8 * 60, reason: '组内按上班时间升序');
      expect(groups.first.minutes, 540 + 180);
    });

    test('时长文案：整小时省掉分钟，不足一小时只写分钟', () {
      expect(WorkEngine.durationText(0), '0 分钟');
      expect(WorkEngine.durationText(45), '45 分钟');
      expect(WorkEngine.durationText(480), '8 小时');
      expect(WorkEngine.durationText(510), '8 小时 30 分');
    });
  });

  group('工时数据仓', () {
    test('新增班次带出默认时薪，落盘后重新 load 还在', () async {
      await store.updateSettings(const WorkSettings(hourlyCents: 1800, overtimePercent: 200, payDay: 15));
      await store.addShift(day: DateTime(2026, 11, 13), startMinute: 8 * 60, endMinute: 18 * 60, breakMinutes: 60);
      await store.load(force: true);
      expect(store.shifts.length, 1);
      expect(store.shifts.first.hourlyCents, 1800);
      expect(store.settings.payDay, 15);
      expect(store.summaryOf(DateTime(2026, 11)).payCents, 16200);
    });

    test('改班次与删班次都立刻重算', () async {
      final String id = await store.addShift(
        day: DateTime(2026, 11, 13),
        startMinute: 8 * 60,
        endMinute: 18 * 60,
        breakMinutes: 60,
      );
      final WorkShift s = store.shiftById(id)!;
      await store.updateShift(s.copyWith(hourlyCents: 2000, kind: ShiftKind.overtime));
      expect(store.summaryOf(DateTime(2026, 11)).payCents, 27000, reason: '18000 × 150%');
      await store.deleteShift(id);
      expect(store.summaryOf(DateTime(2026, 11)).isEmpty, isTrue);
    });

    test('清空某个月只清这个月', () async {
      await store.addShift(day: DateTime(2026, 10, 31), startMinute: 8 * 60, endMinute: 18 * 60);
      await store.addShift(day: DateTime(2026, 11, 2), startMinute: 8 * 60, endMinute: 18 * 60);
      await store.clearMonth(DateTime(2026, 11));
      expect(store.shifts.length, 1);
      expect(store.shifts.first.day.month, 10);
    });

    test('备份带走班次与设置，恢复后一致', () async {
      await store.updateSettings(const WorkSettings(hourlyCents: 2100, overtimePercent: 125, payDay: 5));
      await store.addShift(
        day: DateTime(2026, 11, 4),
        startMinute: 18 * 60,
        endMinute: 6 * 60,
        breakMinutes: 30,
        kind: ShiftKind.overtime,
      );
      final String back = store.backupJson();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.shifts, isEmpty);
      await store.restoreFromJson(back);
      expect(store.shifts.length, 1);
      expect(store.settings.overtimePercent, 125);
      expect(store.shifts.first.kind, ShiftKind.overtime);
    });
  });

  group('工时界面', () {
    testWidgets('记一个班：默认 08:00–18:00 休 60，工资 144 元', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('work_add')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('work_add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('work_hourly')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('work_save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('¥144.00'), findsWidgets);
      expect(store.shifts.length, 1);
    });

    testWidgets('记到账本：能挑账户和日期，选「今天」就记在今天', (WidgetTester tester) async {
      final LedgerStore ledger = LedgerStore.instance;
      await ledger.load(force: true);
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_to_ledger')));
      await tester.pumpAndSettle();
      expect(find.text('记到哪个账户'), findsOneWidget);
      expect(find.text('记在哪一天'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('work_ledger_acc_acc_bank')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('work_ledger_date_today')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('记一笔'));
      await tester.pumpAndSettle();
      final LedgerEntry entry = ledger.entries.last;
      expect(entry.type, EntryType.income);
      expect(entry.accountId, 'acc_bank');
      expect(entry.categoryId, 'cat_salary');
      expect(entry.tags.contains('工时工资'), isTrue);
      final DateTime now = DateTime.now();
      expect(entry.time.year, now.year);
      expect(entry.time.month, now.month);
      expect(entry.time.day, now.day);
      expect(find.textContaining('已记到账本'), findsWidgets);
    });

    testWidgets('设置面板改发薪日与加班倍率会落进 store', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_set_ot_200')));
      await tester.tap(find.byKey(const ValueKey<String>('work_set_payday_25')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_set_save')));
      await tester.pumpAndSettle();
      expect(store.settings.overtimePercent, 200);
      expect(store.settings.payDay, 25);
    });
  });
}
