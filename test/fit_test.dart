import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/fit/engine/fit_engine.dart';
import 'package:studyapp/fit/models/fit_models.dart';
import 'package:studyapp/fit/pages/fit_page.dart';

WeightRecord weight({String id = 'w1', DateTime? day, int kg = 605}) =>
    WeightRecord(id: id, day: day ?? DateTime(2026, 11, 14), tenthKg: kg);

WorkoutRecord workout({
  String id = 't1',
  DateTime? day,
  String name = '深蹲',
  int sets = 5,
  int reps = 5,
  int weightTenthKg = 600,
  int minutes = 30,
  String note = '',
}) => WorkoutRecord(
  id: id,
  day: day ?? DateTime(2026, 11, 14),
  name: name,
  sets: sets,
  reps: reps,
  weightTenthKg: weightTenthKg,
  minutes: minutes,
  note: note,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final FitStore store = FitStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await store.load(force: true);
    await store.updateSettings(const FitSettings());
  });

  group('体重与训练算法', () {
    test('体重文案带一位小数，整数不写 .0', () {
      expect(FitEngine.kgText(605), '60.5');
      expect(FitEngine.kgText(600), '60');
      expect(FitEngine.kgText(1), '0.1');
    });

    test('变化文案：掉秤 / 涨秤 / 没变', () {
      expect(FitEngine.deltaText(620, 605), '-1.5 kg');
      expect(FitEngine.deltaText(600, 604), '+0.4 kg');
      expect(FitEngine.deltaText(600, 600), '没变');
    });

    test('同一天多次称重只留最后一次（后录入的算数）', () {
      final List<WeightRecord> byDay = FitEngine.byDayDesc(<WeightRecord>[
        weight(id: 'a', day: DateTime(2026, 11, 13), kg: 610),
        weight(id: 'b', day: DateTime(2026, 11, 14), kg: 608),
        weight(id: 'c', day: DateTime(2026, 11, 14), kg: 605),
      ]);
      expect(byDay.length, 2);
      expect(byDay.first.day.day, 14);
      expect(byDay.first.tenthKg, 605);
    });

    test('平均体重按最近 N 条算（四舍五入到 0.1 公斤）', () {
      final List<WeightRecord> byDay = <WeightRecord>[
        weight(id: 'a', kg: 605),
        weight(id: 'b', day: DateTime(2026, 11, 13), kg: 611),
        weight(id: 'c', day: DateTime(2026, 11, 12), kg: 610),
      ];
      expect(FitEngine.averageOf(byDay, 2), 608);
      expect(FitEngine.averageOf(byDay, 3), 608);
      expect(FitEngine.averageOf(<WeightRecord>[], 3), 0);
    });

    test('趋势序列按日期升序，没称重的天直接跳过', () {
      final List<(DateTime, int)> s = FitEngine.series(
        <WeightRecord>[
          weight(id: 'a', day: DateTime(2026, 11, 14), kg: 605),
          weight(id: 'b', day: DateTime(2026, 11, 8), kg: 610),
        ],
        DateTime(2026, 11, 14),
        7,
      );
      expect(s.length, 2);
      expect(s.first.$1.day, 8);
      expect(s.last.$1.day, 14);
    });

    test('训练容量 = 组数 × 次数 × 重量；自重为 0', () {
      expect(workout().volumeTenthKg, 15000);
      expect(workout(weightTenthKg: 0).volumeTenthKg, 0);
    });

    test('本周统计：次数 / 组数 / 容量 / 时长，周日属于上一周', () {
      final List<WorkoutRecord> all = <WorkoutRecord>[
        workout(id: 'a', day: DateTime(2026, 11, 9)),
        workout(id: 'b', day: DateTime(2026, 11, 14), sets: 3, reps: 10, weightTenthKg: 400, minutes: 20),
        workout(id: 'c', day: DateTime(2026, 11, 8)),
      ];
      final List<WorkoutRecord> week = FitEngine.workoutsOfWeek(all, DateTime(2026, 11, 14));
      expect(week.length, 2);
      expect(FitEngine.totalSets(week), 8);
      expect(FitEngine.totalVolumeTenthKg(week), 15000 + 12000);
      expect(FitEngine.totalMinutes(week), 50);
    });

    test('按日分组：日期降序，组内保留录入顺序', () {
      final List<(DateTime, List<WorkoutRecord>)> g = FitEngine.groupByDay(<WorkoutRecord>[
        workout(id: 'a', day: DateTime(2026, 11, 12), name: '卧推'),
        workout(id: 'b', day: DateTime(2026, 11, 14), name: '深蹲'),
        workout(id: 'c', day: DateTime(2026, 11, 14), name: '硬拉'),
      ]);
      expect(g.length, 2);
      expect(g.first.$1.day, 14);
      expect(g.first.$2.map((WorkoutRecord w) => w.name).toList(), <String>['深蹲', '硬拉']);
    });

    test('星期文案对得上', () {
      expect(FitEngine.weekdayLabel(DateTime(2026, 11, 14)), '周六');
      expect(FitEngine.weekdayLabel(DateTime(2026, 11, 15)), '周日');
    });
  });

  group('体重训练数据仓', () {
    test('体重落盘，重启后还在', () async {
      await store.addWeight(day: DateTime(2026, 11, 14), tenthKg: 600);
      await store.load(force: true);
      expect(store.weights.length, 1);
      expect(store.weights.first.tenthKg, 600);
    });

    test('训练落盘并保留字段', () async {
      await store.addWorkout(
        day: DateTime(2026, 11, 14),
        name: '卧推',
        sets: 4,
        reps: 8,
        weightTenthKg: 500,
        minutes: 25,
        note: '状态一般',
      );
      await store.load(force: true);
      expect(store.workouts.length, 1);
      expect(store.workouts.first.name, '卧推');
      expect(store.workouts.first.volumeTenthKg, 16000);
      expect(store.workouts.first.note, '状态一般');
    });

    test('删除只删一条', () async {
      final String a = await store.addWeight(day: DateTime(2026, 11, 13), tenthKg: 610);
      await store.addWeight(day: DateTime(2026, 11, 14), tenthKg: 605);
      await store.deleteWeight(a);
      expect(store.weights.length, 1);
      expect(store.weights.first.tenthKg, 605);
    });

    test('备份恢复带走两类记录与设置', () async {
      await store.updateSettings(const FitSettings(goalTenthKg: 580, heightCm: 178));
      await store.addWeight(day: DateTime(2026, 11, 14), tenthKg: 605);
      await store.addWorkout(day: DateTime(2026, 11, 14), name: '深蹲', sets: 5, reps: 5, weightTenthKg: 600);
      final String back = store.backupJson();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.weights, isEmpty);
      await store.restoreFromJson(back);
      expect(store.weights.length, 1);
      expect(store.workouts.length, 1);
      expect(store.settings.goalTenthKg, 580);
    });
  });

  group('体重训练界面', () {
    testWidgets('记一条体重后当前体重变 60.5 kg', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FitPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('fit_weight_input')), '60.5');
      await tester.tap(find.byKey(const ValueKey<String>('fit_weight_save')));
      await tester.pumpAndSettle();
      expect(store.weights.length, 1);
      expect(store.weights.first.tenthKg, 605);
      expect(find.text('60.5'), findsWidgets);
    });

    testWidgets('体重填得不合法时不保存', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FitPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('fit_weight_input')), '5');
      await tester.tap(find.byKey(const ValueKey<String>('fit_weight_save')));
      await tester.pumpAndSettle();
      expect(store.weights, isEmpty);
      expect(find.textContaining('10–300'), findsOneWidget);
    });

    testWidgets('记一条训练：点常用动作 + 组数次数重量，容量跟着算', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FitPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_tab_workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_preset_深蹲')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('fit_workout_sets')), '5');
      await tester.enterText(find.byKey(const ValueKey<String>('fit_workout_reps')), '5');
      await tester.enterText(find.byKey(const ValueKey<String>('fit_workout_weight')), '60');
      await tester.tap(find.byKey(const ValueKey<String>('fit_workout_save')));
      await tester.pumpAndSettle();
      expect(store.workouts.length, 1);
      expect(store.workouts.first.name, '深蹲');
      expect(store.workouts.first.volumeTenthKg, 15000);
      expect(find.text('深蹲'), findsOneWidget);
      expect(find.textContaining('本周'), findsOneWidget);
    });

    testWidgets('组数和时长都空着不让存', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FitPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_tab_workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fit_add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey<String>('fit_workout_name')), '拉伸');
      await tester.tap(find.byKey(const ValueKey<String>('fit_workout_save')));
      await tester.pumpAndSettle();
      expect(store.workouts, isEmpty);
      expect(find.textContaining('至少填组数或时长'), findsOneWidget);
    });
  });
}
