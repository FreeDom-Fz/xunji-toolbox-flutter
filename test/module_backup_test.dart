import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/focus/models/focus_models.dart';
import 'package:studyapp/widgets/module_backup.dart';
import 'package:studyapp/work/data/work_store.dart';
import 'package:studyapp/work/engine/work_engine.dart';
import 'package:studyapp/work/models/work_models.dart';

/// 三个新模块的备份文件外壳：导出时加抬头，恢复时按 kind 校验，
/// 再交给各自的 store.restoreFromJson 吃（store 自己只管数据段）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('备份外壳', () {
    const String workJson = '{"v":1,"shifts":[],"settings":{}}';

    test('导出时包一层 app / kind / module / exportedAt，data 仍是原结构', () {
      final String out = ModuleBackup.encode(kind: 'work', label: '工时与工资', moduleJson: workJson);
      final Map<String, dynamic> j = jsonDecode(out) as Map<String, dynamic>;
      expect(j['app'], '寻烬工具箱');
      expect(j['kind'], 'work-backup');
      expect(j['module'], '工时与工资');
      expect(j['version'], 1);
      expect(j['exportedAt'], isNotEmpty);
      expect(j['data'], isA<Map<dynamic, dynamic>>());
      expect((j['data'] as Map<dynamic, dynamic>)['settings'], isNotNull);
    });

    test('同模块恢复：取出 data 段，是 store 能直接吃的 JSON', () {
      final String out = ModuleBackup.encode(kind: 'work', label: '工时与工资', moduleJson: workJson);
      final String back = ModuleBackup.decode(kind: 'work', label: '工时与工资', raw: out);
      expect(jsonDecode(back), jsonDecode(workJson));
    });

    test('跨模块恢复会被挡住，并说清归属', () {
      final String focusOut = ModuleBackup.encode(
        kind: 'focus',
        label: '学习专注',
        moduleJson: '{"v":1,"sessions":[],"settings":{}}',
      );
      expect(
        () => ModuleBackup.decode(kind: 'work', label: '工时与工资', raw: focusOut),
        throwsA(isA<FormatException>().having((FormatException e) => e.message, 'message', contains('学习专注'))),
      );
    });

    test('兼容有人直接把 store JSON 存成文件', () {
      expect(ModuleBackup.decode(kind: 'work', label: '工时与工资', raw: workJson), workJson);
      expect(() => ModuleBackup.decode(kind: 'focus', label: '学习专注', raw: workJson), throwsA(isA<FormatException>()));
    });

    test('不是 JSON 对象时报结构错误，不是崩在 jsonDecode 外面', () {
      expect(() => ModuleBackup.decode(kind: 'work', label: '工时与工资', raw: '[1,2]'), throwsA(isA<FormatException>()));
    });
  });

  group('三个模块的导出 → 恢复往返', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('工时：导出外壳再恢复，班次与设置都回来', () async {
      final WorkStore store = WorkStore.instance;
      await store.load(force: true);
      await store.updateSettings(const WorkSettings(normalHourlyCents: 2100, overtimeHourlyCents: 4200, payDay: 5));
      await store.addShift(
        day: DateTime(2026, 11, 12),
        normalMinutes: 0,
        overtimeMinutes: 180,
        normalHourlyCents: 2100,
        overtimeHourlyCents: 4200,
      );
      final String file = ModuleBackup.encode(kind: 'work', label: '工时与工资', moduleJson: store.backupJson());
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.shifts, isEmpty);
      final String back = ModuleBackup.decode(kind: 'work', label: '工时与工资', raw: file);
      await store.restoreFromJson(back);
      expect(store.shifts.length, 1);
      expect(store.settings.payDay, 5);
      expect(store.settings.overtimeHourlyCents, 4200);
      expect(store.shifts.first.overtimeMinutes, 180);
      expect(WorkEngine.payCents(store.shifts.first), 12600);
    });

    test('专注：导出外壳再恢复，记录与设置都回来', () async {
      final FocusStore store = FocusStore.instance;
      await store.load(force: true);
      await store.addSession(startedAt: DateTime(2026, 11, 13, 9, 30), minutes: 25, subject: FocusSubject.math);
      final String file = ModuleBackup.encode(kind: 'focus', label: '学习专注', moduleJson: store.backupJson());
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.sessions, isEmpty);
      await store.restoreFromJson(ModuleBackup.decode(kind: 'focus', label: '学习专注', raw: file));
      expect(store.sessions.length, 1);
      expect(store.sessions.first.minutes, 25);
      expect(store.sessions.first.subject, FocusSubject.math);
    });

    test('体重与训练：导出外壳再恢复，两类记录都回来', () async {
      final FitStore store = FitStore.instance;
      await store.load(force: true);
      await store.addWeight(day: DateTime(2026, 11, 13), tenthKg: 605);
      await store.addWorkout(day: DateTime(2026, 11, 13), name: '深蹲', sets: 5, reps: 5, weightTenthKg: 600);
      final String file = ModuleBackup.encode(kind: 'fit', label: '体重与训练', moduleJson: store.backupJson());
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.weights, isEmpty);
      expect(store.workouts, isEmpty);
      await store.restoreFromJson(ModuleBackup.decode(kind: 'fit', label: '体重与训练', raw: file));
      expect(store.weights.length, 1);
      expect(store.workouts.length, 1);
      expect(store.workouts.first.sets, 5);
    });
  });
}
