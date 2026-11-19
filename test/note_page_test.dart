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

Future<void> _create(WidgetTester tester, String kind, String name) async {
  await tester.tap(find.text('新建').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(kind).last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.pump();
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();
  // 新建文件会直接进编辑页，退回列表才能接着点开该条。
  if (kind == '新建文件') {
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('便签页：标题上方有所属文件夹 chip，标题下方是上次编辑时间与字数', (tester) async {
    await _bootstrap(tester);
    await tester.tap(find.text('认知树'));
    await tester.pumpAndSettle();

    await _create(tester, '新建文件夹', 'NoteFolder');
    await tester.tap(find.text('NoteFolder'));
    await tester.pumpAndSettle();
    if (find.text('以后再说').evaluate().isNotEmpty) {
      await tester.tap(find.text('以后再说'));
      await tester.pumpAndSettle();
    }
    await _create(tester, '新建文件', 'NoteOne');

    await tester.tap(find.text('NoteOne'));
    await tester.pumpAndSettle();

    // chip 显示所属文件夹名
    expect(find.text('NoteFolder'), findsOneWidget);
    // 元信息行：上次编辑 + 字数
    expect(find.textContaining('上次编辑'), findsOneWidget);
    expect(find.textContaining('0字'), findsOneWidget);

    // 进页面时列表已经往上顶了 chip 的高度，chip 藏在置顶栏后面看不到
    final scrollView = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView));
    final controller = scrollView.controller!;
    expect(controller.offset, greaterThan(30));
    expect(
      tester.getBottomLeft(find.text('NoteFolder')).dy,
      lessThan(tester.getBottomLeft(find.byTooltip('返回上一级')).dy + 56 + 2),
    );

    // 往下拖（手指向下）→ chip 从置顶栏后面露出来，滚到顶
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 160));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(tester.getTopLeft(find.text('NoteFolder')).dy, greaterThan(56));

    // 再往上滑 → chip 又缩回置顶栏后面
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(30));

    // 正文换成整篇富文本编辑器后不再是 TextField，打字回写与字数统计
    // 由 note_quill_test 的转换测试 + 端上走查覆盖，这里只校验元信息行
    expect(find.textContaining('0字'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
