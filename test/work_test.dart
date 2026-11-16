import 'dart:convert';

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
  int normal = 480,
  int overtime = 0,
  int normalRate = 1600,
  int overtimeRate = 2400,
  int? start,
  int? end,
  String note = '',
}) => WorkShift(
  id: id,
  day: day ?? DateTime(2026, 11, 13),
  normalMinutes: normal,
  overtimeMinutes: overtime,
  normalHourlyCents: normalRate,
  overtimeHourlyCents: overtimeRate,
  startMinute: start,
  endMinute: end,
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
    test('8 小时正常 + 2 小时加班，两段各乘各的时薪', () {
      final WorkShift s = shift(normal: 480, overtime: 120, normalRate: 1600, overtimeRate: 2200);
      expect(WorkEngine.minutesOf(s), 600);
      expect(WorkEngine.payCents(s), 12800 + 4400);
      expect(WorkEngine.workloadText(s.normalMinutes, s.overtimeMinutes), '正常 8 小时 + 加班 2 小时');
    });

    test('两段分别按分取整再相加，不先合并再乘', () {
      final WorkShift s = shift(normal: 1, overtime: 1, normalRate: 1600, overtimeRate: 1600);
      // 1 分钟各 26.66 分，分别取整是 26 + 26；合并成 2 分钟会得到 53。
      expect(WorkEngine.payCents(s), 52);
    });

    test('按月汇总只算当月，正常与加班工资分开累加', () {
      final List<WorkShift> all = <WorkShift>[
        shift(id: 'a', normal: 480, overtime: 120, normalRate: 1600, overtimeRate: 2200),
        shift(id: 'b', normal: 0, overtime: 240, normalRate: 1600, overtimeRate: 2400),
        shift(id: 'c', day: DateTime(2026, 10, 31)),
      ];
      final WorkMonthSummary s = WorkEngine.summarize(all, DateTime(2026, 11));
      expect(s.shiftCount, 2);
      expect(s.workMinutes, 840);
      expect(s.overtimeMinutes, 360);
      expect(s.payCents, 17200 + 9600);
    });

    test('旧格式迁移：正常/加班二选一按原百分比折算成加班时薪', () {
      final WorkSettings settings = WorkSettings.fromJson(<String, Object?>{'hr': 2000, 'ot': 200});
      expect(settings.normalHourlyCents, 2000);
      expect(settings.overtimeHourlyCents, 4000);
      final WorkShift normal = WorkShift.fromJson(<String, Object?>{
        'id': 'a',
        'd': '2026-11-13',
        'st': 480,
        'en': 1080,
        'br': 60,
        'hr': 2000,
        'k': 'normal',
      }, defaultOvertimeHourlyCents: 4000)!;
      expect(normal.normalMinutes, 540);
      expect(normal.overtimeMinutes, 0);
      final WorkShift overtime = WorkShift.fromJson(<String, Object?>{
        'id': 'b',
        'd': '2026-11-13',
        'st': 1080,
        'en': 360,
        'br': 0,
        'hr': 2000,
        'k': 'overtime',
      }, defaultOvertimeHourlyCents: 4000)!;
      expect(overtime.normalMinutes, 0);
      expect(overtime.overtimeMinutes, 720);
      expect(WorkEngine.payCents(overtime), 48000);
    });

    test('同一天多个班次并组，没有起止时刻的排在有时刻的后面', () {
      final List<WorkDayGroup> groups = WorkEngine.groupByDay(<WorkShift>[
        shift(id: 'a', day: DateTime(2026, 11, 13)),
        shift(id: 'b', day: DateTime(2026, 11, 12), start: 480, end: 1080),
        shift(id: 'c', day: DateTime(2026, 11, 13), start: 1080, end: 1260, normal: 180),
      ]);
      expect(groups.length, 2);
      expect(groups.first.day.day, 13);
      expect(groups.first.shifts.first.id, 'c');
      expect(groups.first.shifts.last.startMinute, isNull);
    });
  });

  group('工时数据仓', () {
    test('新增班次带出默认时薪，落盘后重新 load 还在', () async {
      await store.updateSettings(const WorkSettings(normalHourlyCents: 1800, overtimeHourlyCents: 2600, payDay: 15));
      await store.addShift(day: DateTime(2026, 11, 13), normalMinutes: 480, overtimeMinutes: 120);
      await store.load(force: true);
      expect(store.shifts.length, 1);
      expect(store.shifts.first.normalHourlyCents, 1800);
      expect(store.shifts.first.overtimeHourlyCents, 2600);
      expect(store.settings.payDay, 15);
      expect(store.summaryOf(DateTime(2026, 11)).payCents, 14400 + 5200);
    });

    test('改班次与删班次都立刻重算', () async {
      final String id = await store.addShift(day: DateTime(2026, 11, 13), normalMinutes: 480);
      final WorkShift s = store.shiftById(id)!;
      await store.updateShift(s.copyWith(overtimeMinutes: 120, overtimeHourlyCents: 2400));
      expect(store.summaryOf(DateTime(2026, 11)).payCents, 12800 + 4800);
      await store.deleteShift(id);
      expect(store.summaryOf(DateTime(2026, 11)).isEmpty, isTrue);
    });

    test('旧 JSON 加载时把全局百分比折算成默认加班时薪', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'work_data_v1': jsonEncode(<String, Object?>{
          'v': 1,
          'settings': <String, Object?>{'hr': 2000, 'ot': 200, 'pd': 5},
          'shifts': <Map<String, Object?>>[
            <String, Object?>{'id': 'a', 'd': '2026-11-13', 'st': 480, 'en': 1080, 'br': 60, 'hr': 2000, 'k': 'normal'},
          ],
        }),
      });
      await store.load(force: true);
      expect(store.settings.overtimeHourlyCents, 4000);
      expect(store.shifts.first.normalMinutes, 540);
      expect(store.shifts.first.overtimeHourlyCents, 4000);
      expect(store.settings.payDay, 5);
    });

    test('备份带走班次与设置，恢复后字段一致', () async {
      await store.updateSettings(const WorkSettings(normalHourlyCents: 2100, overtimeHourlyCents: 3000, payDay: 5));
      await store.addShift(day: DateTime(2026, 11, 4), normalMinutes: 480, overtimeMinutes: 60);
      final String back = store.backupJson();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.shifts, isEmpty);
      await store.restoreFromJson(back);
      expect(store.shifts.first.normalMinutes, 480);
      expect(store.shifts.first.overtimeMinutes, 60);
      expect(store.shifts.first.overtimeHourlyCents, 3000);
      expect(store.settings.normalHourlyCents, 2100);
    });
  });

  group('工时界面', () {
    testWidgets('默认 8 小时正常、0 小时加班，按 16/24 算 128 元', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('work_normal_hours')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('work_overtime_hours')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('work_save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('¥128.00'), findsWidgets);
      expect(store.shifts.length, 1);
      expect(store.shifts.first.normalMinutes, 480);
      expect(store.shifts.first.overtimeMinutes, 0);
    });

    testWidgets('一条班次填 8 小时正常 + 2 小时加班，16/22 算 172 元', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('work_normal_hours')), '8');
      await tester.enterText(find.byKey(const ValueKey<String>('work_overtime_hours')), '2');
      await tester.enterText(find.byKey(const ValueKey<String>('work_normal_rate')), '16');
      await tester.enterText(find.byKey(const ValueKey<String>('work_overtime_rate')), '22');
      await tester.tap(find.byKey(const ValueKey<String>('work_save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('¥172.00'), findsWidgets);
      expect(store.shifts.first.normalMinutes, 480);
      expect(store.shifts.first.overtimeMinutes, 120);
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
      await tester.tap(find.byKey(const ValueKey<String>('work_ledger_date_today')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('记一笔'));
      await tester.pumpAndSettle();
      final LedgerEntry entry = ledger.entries.last;
      expect(entry.type, EntryType.income);
      expect(entry.categoryId, 'cat_salary');
      expect(entry.tags.contains('工时工资'), isTrue);
    });

    testWidgets('设置面板改正常时薪、加班时薪与发薪日', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WorkPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('work_settings')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('work_set_normal_hourly')), '20');
      await tester.enterText(find.byKey(const ValueKey<String>('work_set_overtime_hourly')), '28');
      await tester.tap(find.byKey(const ValueKey<String>('work_set_payday_25')));
      await tester.tap(find.byKey(const ValueKey<String>('work_set_save')));
      await tester.pumpAndSettle();
      expect(store.settings.normalHourlyCents, 2000);
      expect(store.settings.overtimeHourlyCents, 2800);
      expect(store.settings.payDay, 25);
    });
  });
}
