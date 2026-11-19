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
}
