import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/mistake/data/mistake_export.dart';
import 'package:studyapp/mistake/data/mistake_store.dart';
import 'package:studyapp/mistake/models/mistake_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MistakeItem sampleItem() {
    return MistakeItem(
      id: 'm1',
      title: '函数,定义"域"',
      subject: '数学',
      chapter: '第一章',
      tags: <String>['月考', '易错'],
      cause: MistakeCause.concept,
      question: '求 f(x)=1/x 的定义域',
      promptImage: 'prompt_1.jpg',
      answerImage: 'answer_1.jpg',
      answerText: 'x≠0',
      note: '先看分母',
      createdAt: DateTime(2026, 11, 12, 9, 5),
      updatedAt: DateTime(2026, 11, 13, 10, 30),
      wrongCount: 2,
      stage: ReviewStage.second,
      nextReviewAt: DateTime(2026, 11, 20, 9),
      lastReviewAt: DateTime(2026, 11, 13, 9),
    );
  }

  Future<MistakeStore> loadedStore() async {
    final MistakeItem sample = sampleItem();
    SharedPreferences.setMockInitialValues(<String, Object>{
      MistakeStore.storageKey: jsonEncode(<String, Object>{
        'items': <Object>[sample.toJson()],
        'reviewLog': <Object>[ReviewLog(itemId: 'm1', at: DateTime(2026, 11, 13, 9), known: true).toJson()],
      }),
    });
    final MistakeStore store = MistakeStore.instance;
    await store.load(force: true);
    return store;
  }

  test('错题 CSV 带 BOM、固定列序、引号转义，图片只写文件名', () async {
    final MistakeStore store = await loadedStore();

    final String csv = MistakeExport.buildCsv(store);
    expect(csv.startsWith('\uFEFF'), isTrue, reason: 'Excel / WPS 双击不乱码靠 BOM');
    final List<String> lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
    expect(lines.length, 2);
    for (final String column in <String>['标题', '错因', '阶段', '下次复习', '题干图', '答案图', '编号']) {
      expect(lines.first, contains('"$column"'));
    }
    expect(lines[1], contains('"函数,定义""域"""'));
    expect(lines[1], contains('"概念不清"'));
    expect(lines[1], contains('"一周后"'));
    expect(lines[1], contains('"2026-11-20 09:00"'));
    expect(lines[1], contains('"prompt_1.jpg"'));
    expect(lines[1], contains('"answer_1.jpg"'));
    expect(lines[1], contains('"m1"'));
  });

  test('错题 JSON 保留全部字段与重做日志', () async {
    final MistakeStore store = await loadedStore();

    final Object? decoded = jsonDecode(MistakeExport.buildJson(store));
    expect(decoded, isA<Map<String, Object?>>());
    final Map<String, Object?> payload = decoded as Map<String, Object?>;
    expect(payload['format'], 'xunjin-mistake-export');
    expect(payload['v'], 1);
    expect(payload['count'], 1);
    final List<Object?> items = payload['items'] as List<Object?>;
    expect(items.length, 1);
    final Map<String, Object?> one = items.single as Map<String, Object?>;
    expect(one['id'], 'm1');
    expect(one['promptImage'], 'prompt_1.jpg');
    expect(one['answerImage'], 'answer_1.jpg');
    expect(one['cause'], 'concept');
    expect(one['stage'], 'second');
    final List<Object?> logs = payload['reviewLog'] as List<Object?>;
    expect(logs.length, 1);
    expect((logs.single as Map<String, Object?>)['known'], true);
  });
}
