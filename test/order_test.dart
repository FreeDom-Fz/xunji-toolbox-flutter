import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/pages/file_detail_page.dart';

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

Future<void> _create(WidgetTester tester, String kind, String name) async {
  await tester.tap(find.text('新建').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(kind).last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pump();
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();
  // 新建文件会直接进编辑页，退回列表才能接着建下一个；文件夹停在原地，不用退。
  if (kind == '新建文件') {
    Navigator.of(tester.element(find.byType(FileDetailPage))).pop();
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('同层新建：文件夹总排在文件前面，文件不会被夹在两个文件夹中间', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    // 故意交错建：文件 X → 文件夹 F → 文件夹 G
    await _create(tester, '新建文件', 'X');
    await _create(tester, '新建文件夹', 'F');
    await _create(tester, '新建文件夹', 'G');

    final repo = TreeRepository.instance;
    final nodes = repo.roots(repo.defaultTreeId);
    final types = nodes.map((node) => node.isFolder ? 'folder' : 'file').toList();
    expect(types, <String>['folder', 'folder', 'file']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('脑图里文件夹也画在文件上方', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    // 仓库是单例，上一个用例已经占用了 X / F 这两个名字，这里换一组
    await _create(tester, '新建文件', 'Xm');
    await _create(tester, '新建文件夹', 'Fm');

    await tester.tap(find.byTooltip('脑图模式'));
    await tester.pumpAndSettle();

    final folderY = tester.getCenter(find.text('Fm')).dy;
    final fileY = tester.getCenter(find.text('Xm')).dy;
    expect(folderY < fileY, isTrue);
    expect(tester.takeException(), isNull);
  });
}
