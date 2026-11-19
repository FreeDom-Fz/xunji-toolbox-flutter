import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/theme_button.dart';

/// 首页「最近记录 → 全部」在换肤时闪：逐帧钉住它的位置与文字颜色。
///
/// 两次回归都出在这一个按钮上，之前只有底栏有逐帧断言，它没有。
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  const Key allKey = Key('home_recent_all');

  /// 「全部」两个字实际渲染用的颜色（Text 没写 color，靠 TextButton 继承，
  /// 所以只能从排完版的 RichText 里读）。
  Color? allTextColor(WidgetTester tester) {
    final RichText rich = tester.widget<RichText>(
      find.descendant(of: find.byKey(allKey).first, matching: find.byType(RichText)).first,
    );
    return rich.text.style?.color;
  }

  testWidgets('换肤全程「全部」不位移、颜色只按新旧配色两档走', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final AppPalette light = paletteOf(tester.element(find.byKey(allKey).first));
    final Rect startRect = tester.getRect(find.byKey(allKey).first);
    final Color? startColor = allTextColor(tester);
    expect(startColor, light.textSecondary, reason: '起始帧应该是浅色档的次要文字色');

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();

    final List<String> samples = <String>[];
    for (int i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      final Rect rect = tester.getRect(find.byKey(allKey).first);
      final Color? color = allTextColor(tester);
      samples.add('t=${(i + 1) * 60}ms rect=${rect.left.toStringAsFixed(1)}..'
          '${rect.right.toStringAsFixed(1)} color=${color?.toARGB32()}');
      expect(rect, startRect, reason: '换肤期间「全部」的框不能动：${samples.last}');
    }

    await tester.pumpAndSettle();
    final AppPalette dark = paletteOf(tester.element(find.byKey(allKey).first));
    expect(dark.textSecondary, isNot(light.textSecondary));
    expect(allTextColor(tester), dark.textSecondary);
    expect(tester.getRect(find.byKey(allKey).first), startRect);

    // 允许的颜色集合只有新旧两档，出现第三种就是闪
    final Set<int> allowed = <int>{
      light.textSecondary.toARGB32(),
      dark.textSecondary.toARGB32(),
    };
    for (final String line in samples) {
      final int color = int.parse(line.split('color=').last);
      expect(allowed.contains(color), isTrue, reason: '换肤中途出现了第三档颜色：$line');
    }
  });
}
