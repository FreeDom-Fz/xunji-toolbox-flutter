import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/countdown/data/countdown_export.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/countdown/models/countdown_models.dart';

Future<void> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  CountdownStore.instance.resetForTest();
  await CountdownStore.instance.load();
}

CountdownEvent _event(String id, DateTime target, {CountdownMode mode = CountdownMode.countdown}) {
  return CountdownEvent(id: id, title: '条目 $id', target: target, mode: mode, createdAt: DateTime(2026, 1, 1));
}

/// 「今天 + days 天」。日期不能写死某个月：跑测试那天一旦越过那个月，
/// 倒计时就成了过去式，载入时被自动归档，断言全部落空。
DateTime _in(int days) => DateTime.now().add(Duration(days: days));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(freshStore);

  group('默认数据', () {
    test('五个默认分类，事件为空', () {
      final CountdownStore s = CountdownStore.instance;
      expect(s.categories.map((CountdownCategory c) => c.name).toList(), <String>['生日', '节日', '工作', '生活', '学习']);
      expect(s.activeEvents, isEmpty);
      expect(s.categoryOf('birthday').name, '生日');
      expect(s.categoryOf('不存在').name, '生活');
    });
  });

  group('增删改与持久化', () {
    test('新增后能读回，新建排在最前', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)));
      await s.upsert(_event('b', _in(2)));
      expect(s.activeEvents.first.id, 'b');
      s.resetForTest();
      await s.load();
      expect(s.activeEvents.map((CountdownEvent e) => e.id).toList(), <String>['b', 'a']);
    });

    test('删除会同时把数据落盘', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)));
      await s.remove('a');
      s.resetForTest();
      await s.load();
      expect(s.activeEvents, isEmpty);
    });

    test('归档与恢复', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)));
      await s.setArchived('a', true);
      expect(s.activeEvents, isEmpty);
      expect(s.archivedEvents.length, 1);
      await s.setArchived('a', false);
      expect(s.activeEvents.length, 1);
    });

    test('手动排序按传入顺序重排 sortIndex', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)));
      await s.upsert(_event('b', _in(2)));
      await s.upsert(_event('c', _in(3)));
      await s.reorder(<String>['c', 'a', 'b']);
      expect(s.activeEvents.map((CountdownEvent e) => e.id).toList(), <String>['c', 'a', 'b']);
    });
  });

  group('自动归档', () {
    test('过期且不重复的倒计时在载入时归档，纪念日不动', () async {
      final DateTime now = DateTime.now();
      final Map<String, Object> payload = <String, Object>{
        'categories': <Object>[],
        'events': <Object>[
          _event('past', now.subtract(const Duration(days: 3))).toJson(),
          _event('future', now.add(const Duration(days: 3))).toJson(),
          _event('anniversary', now.subtract(const Duration(days: 300)), mode: CountdownMode.countUp).toJson(),
        ],
      };
      SharedPreferences.setMockInitialValues(<String, Object>{CountdownStore.storageKey: jsonEncode(payload)});
      final CountdownStore s = CountdownStore.instance;
      s.resetForTest();
      await s.load();
      expect(s.archivedEvents.map((CountdownEvent e) => e.id).toList(), <String>['past']);
      expect(s.activeEvents.map((CountdownEvent e) => e.id).toList(), containsAll(<String>['future', 'anniversary']));
    });

    test('建的时候就选了过去日期的倒计时不归档，避免恢复后又被收走', () async {
      final DateTime now = DateTime.now();
      final DateTime past = now.subtract(const Duration(days: 31));
      // createdAt 晚于目标日期：说明是「日期已经过去之后才建的」，属于填错，不属于自然过期
      final CountdownEvent mismatch = CountdownEvent(id: 'mismatch', title: '我的生日', target: past, createdAt: now);
      SharedPreferences.setMockInitialValues(<String, Object>{
        CountdownStore.storageKey: jsonEncode(<String, Object>{
          'categories': <Object>[],
          'events': <Object>[mismatch.toJson()],
        }),
      });
      final CountdownStore s = CountdownStore.instance;
      s.resetForTest();
      await s.load();
      expect(s.archivedEvents, isEmpty);
      expect(s.activeEvents.single.id, 'mismatch');
    });
  });

  group('导出', () {
    test('CSV 带 BOM 与表头，字段按引号转义', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)).copyWith(title: '妈妈"生日"', note: '买花'));
      final String csv = CountdownExport.buildCsv(s);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv.contains('"标题"'), isTrue);
      expect(csv.contains('"妈妈""生日"""'), isTrue);
      expect(csv.contains('"买花"'), isTrue);
    });

    test('JSON 备份能重新解析', () async {
      final CountdownStore s = CountdownStore.instance;
      await s.upsert(_event('a', _in(1)));
      final Object? decoded = jsonDecode(s.buildBackupJson());
      expect(decoded, isA<Map<String, Object?>>());
      expect((decoded as Map<String, Object?>)['version'], 1);
      expect((decoded['events'] as List<Object?>).length, 1);
    });
  });
}
