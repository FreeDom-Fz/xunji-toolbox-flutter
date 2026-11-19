import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';

Future<void> _bootstrap(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  await TreeRepository.instance.init();
  await tester.pumpWidget(const XunjiApp());
  await tester.pumpAndSettle();
}

Future<void> _create(WidgetTester tester, String kind, String name) async {
  await tester.tap(find.text('新建').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(kind));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pump();
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();
  // 新建文件会直接进编辑页，退回列表才能接着长按。
  if (kind == '新建文件') {
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('便签长按弹层在「删除」下面有「分享文件」，文件夹没有', (tester) async {
    // 拦截分享通道，记录传出去的文本
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.example.studyapp/share'), (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.example.studyapp/share'),
        null,
      ),
    );

    await _bootstrap(tester);
    await tester.tap(find.text('认知树'));
    await tester.pumpAndSettle();

    // 同一个树里建一个文件夹和一个便签
    await _create(tester, '新建文件夹', 'ShareFolder');
    await _create(tester, '新建文件', 'ShareNote');

    // 文件夹：只有重命名 / 删除
    await tester.longPress(find.text('ShareFolder').first);
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('分享文件'), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // 便签：删除下面多一行分享文件
    await tester.longPress(find.text('ShareNote').first);
    await tester.pumpAndSettle();
    expect(find.text('分享文件'), findsOneWidget);
    await tester.tap(find.text('分享文件'));
    await tester.pumpAndSettle();

    expect(calls, hasLength(1));
    expect(calls.single.method, 'shareText');
    expect(calls.single.arguments, <String, String>{'title': 'ShareNote', 'text': 'ShareNote'});
    expect(tester.takeException(), isNull);
  });
}
