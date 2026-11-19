import 'package:flutter/material.dart';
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

Future<void> _enterTree(WidgetTester tester) async {
  await tester.tap(find.text('认知树'));
  await tester.pumpAndSettle();
}

/// 在认知树主页建一个文件夹并点进去，空目录引导直接「以后再说」
Future<void> _openFolder(WidgetTester tester, String name) async {
  await _enterTree(tester);
  await tester.tap(find.text('新建'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('新建文件夹'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pump();
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();

  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
  if (find.text('以后再说').evaluate().isNotEmpty) {
    await tester.tap(find.text('以后再说'));
    await tester.pumpAndSettle();
  }
}

/// 新建文件后会直接进编辑页；这里退回列表，后面还要在列表上操作。
Future<void> _backFromEditor(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).last).pop();
  await tester.pumpAndSettle();
}

Future<void> _createFile(WidgetTester tester, String name) async {
  await tester.tap(find.text('新建').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('新建文件').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pump();
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();
  await _backFromEditor(tester);
}

void main() {
  testWidgets('文件夹页在脑图模式下也能新建文件', (tester) async {
    await _bootstrap(tester);
    await _openFolder(tester, 'Docs1');

    await tester.tap(find.byTooltip('脑图模式'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('目录模式'), findsOneWidget);

    // 脑图态下「新建」按钮还在
    expect(find.text('新建'), findsWidgets);
    await _createFile(tester, 'N2');

    expect(find.text('N2'), findsWidgets);
    expect(find.byTooltip('目录模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长按一行往下拖，写入顺序跟着变', (tester) async {
    await _bootstrap(tester);
    await _openFolder(tester, 'Docs2');
    await _createFile(tester, 'A');
    await _createFile(tester, 'B');
    await _createFile(tester, 'C');

    double topOf(String title) => tester.getTopLeft(find.text(title)).dy;
    expect(topOf('A') < topOf('B'), isTrue);
    expect(topOf('B') < topOf('C'), isTrue);

    // 长按 A 起来，再往下拖过一行
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    // A 换到了 B 后面
    expect(topOf('B') < topOf('A'), isTrue);
    expect(topOf('A') < topOf('C'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长按不拖动仍然弹出重命名/删除', (tester) async {
    await _bootstrap(tester);
    await _openFolder(tester, 'Docs3');
    await _createFile(tester, 'A');

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
