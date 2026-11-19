import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/app_tab_bar.dart';

/// 底栏高亮的边界：胶囊的弹簧会过冲，过冲只该让胶囊自己探出去，
/// 不能顺手把隔壁标签也点亮。
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  Future<AppPalette> boot(WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    return paletteOf(tester.element(find.byType(AppTabBar).first));
  }

  Color? iconColorOf(WidgetTester tester, String label) {
    final Finder finder = find.byKey(ValueKey<String>('tab_icon_$label'));
    if (finder.evaluate().isEmpty) return null;
    return tester.widget<Icon>(finder.first).color;
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AppTabBar),
        matching: find.text(label),
      ),
    );
  }

  testWidgets('点按相邻标签时，过冲不会把第三格点亮', (WidgetTester tester) async {
    final AppPalette palette = await boot(tester);

    // 起步停在「主页」，点「记录」：胶囊从第 1 格滑向第 2 格
    await tapTab(tester, '记录');

    // tapSpring（k300 / ζ0.62）过冲峰值在 π/ωd ≈ 231ms，
    // 这里推到 240ms，正好压在胶囊探得最远的那一帧上
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    // 「我的」始终不该亮：胶囊确实探进了它的区间，但高亮按目标位判定
    expect(iconColorOf(tester, '我的'), palette.textSecondary);
    // 同时「记录」已经是选中色，说明高亮本身是生效的，不是整体没工作
    expect(iconColorOf(tester, '记录'), palette.brandBlueDark);
  });

  testWidgets('反向点按同样不闪：我的 → 记录时主页不亮', (WidgetTester tester) async {
    final AppPalette palette = await boot(tester);

    await tapTab(tester, '我的');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    await tapTab(tester, '记录');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(iconColorOf(tester, '主页'), palette.textSecondary);
    expect(iconColorOf(tester, '记录'), palette.brandBlueDark);
  });

  testWidgets('胶囊跨过格边但还没压到图标时，那一格不亮', (WidgetTester tester) async {
    final AppPalette palette = await boot(tester);

    // 从「主页」图标的中心按住胶囊往右拖。分两步：先越过触摸 slop
    // 让拖动识别器接手，再走真正的位移，否则只有一次移动事件时
    // 识别器刚判定为 drag 就结束了，update 不会落下
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey<String>('tab_icon_主页'))),
    );
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(90, 0));
    await tester.pump();
    // 颜色是 160ms 的补间，必须推进到位再看，否则两种判定读到的都是未选中色
    await tester.pump(const Duration(milliseconds: 200));

    // 胶囊右缘已经越过第二格的边界约 96dp，但离「记录」图标还有 20dp：
    // 此时那一格不该亮，亮的仍是被压住的「主页」
    expect(iconColorOf(tester, '记录'), palette.textSecondary);
    expect(iconColorOf(tester, '主页'), palette.brandBlueDark);

    // 再推 60dp，胶囊真正压到图标上，这才该亮
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(iconColorOf(tester, '记录'), palette.brandBlueDark);

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
