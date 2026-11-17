import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/pages/about_page.dart';
import 'package:studyapp/pages/cognition_tree_page.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/pages/mine_page.dart';
import 'package:studyapp/review/year_review_page.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/theme/seed_store.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/app_tab_bar.dart';

Future<void> openMine(WidgetTester tester) async {
  await tester.tap(find.text('我的'));
  await tester.pumpAndSettle();
}

Color mineSurface(WidgetTester tester) {
  final box = tester
      .widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(MinePage),
          matching: find.byType(ColoredBox),
        ),
      )
      .first;
  return box.color;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
    SeedStore.instance.seed.value = SeedStore.options.first.color;
  });

  testWidgets('我的页排布：名片正面、翻面是今年摘要、外观三档、色板、关于，没有假通知开关', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    // 标题只在页面里一次；底栏那个「我的」是 tab，不算
    expect(
      find.descendant(of: find.byType(MinePage), matching: find.text('我的')),
      findsOneWidget,
    );

    // 默认是正面：名片。背面内容此时不该存在（不是被盖住，是没构建）
    expect(find.text('寻烬工具箱'), findsOneWidget);
    expect(find.text('自用试用版'), findsOneWidget);
    expect(find.text('一天一条，长成自己的个人认知树'), findsOneWidget);
    expect(find.textContaining('应用版本：1.1.4'), findsOneWidget);
    expect(find.text('点一下翻到今年'), findsNothing);
    expect(find.text('年度回顾'), findsNothing);
    expect(find.text('有记录'), findsNothing);

    // 翻面前后卡的高度必须一模一样：翻转只发生在 3D 旋转里，卡不长高
    final Finder card = find.byKey(const ValueKey<String>('mine_card'));
    final double frontHeight = tester.getSize(card).height;

    // 点一下翻到背面：今年的数字与入口
    await tester.tap(find.text('寻烬工具箱'));
    await tester.pumpAndSettle();
    expect(tester.getSize(card).height, frontHeight);
    expect(find.text('${DateTime.now().year} 年'), findsOneWidget);
    expect(find.text('年度回顾'), findsOneWidget);
    expect(find.text('有记录'), findsOneWidget);
    expect(find.text('打卡'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(MinePage), matching: find.text('记录')),
      findsOneWidget,
    );
    // 测试环境没有记录数据，背面底部给的是「从今天开始记一条」
    expect(find.text('今年还没有记录，从今天开始记一条'), findsOneWidget);
    // 统计口径那句已按用户要求删掉，别再回来
    expect(find.textContaining('按本机记录统计'), findsNothing);
    expect(find.text('寻烬工具箱'), findsNothing);

    // 再点一下转回正面
    await tester.tap(find.text('${DateTime.now().year} 年'));
    await tester.pumpAndSettle();
    expect(tester.getSize(card).height, frontHeight);
    expect(find.text('寻烬工具箱'), findsOneWidget);
    expect(find.text('年度回顾'), findsNothing);

    expect(find.text('外观与主题'), findsOneWidget);
    expect(find.text('系统默认'), findsOneWidget);
    expect(find.text('浅色'), findsOneWidget);
    expect(find.text('深色'), findsOneWidget);
    for (final option in SeedStore.options) {
      expect(find.text(option.name), findsOneWidget);
    }

    expect(find.text('数据与迁移'), findsOneWidget);
    expect(find.text('备份与迁移'), findsOneWidget);
    expect(find.text('导出数据'), findsOneWidget);

    // 关于在首屏之外，ListView 懒构建，得先滚到它的最后一行
    final Finder list = find
        .descendant(
          of: find.byType(MinePage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text('源码地址待补'), 220, scrollable: list);
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('关于我们'), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('项目开源'), findsOneWidget);
    expect(find.text('更新检查稍后接入'), findsOneWidget);

    // 老的三行纯文本已经撤掉
    expect(find.text('版本'), findsNothing);
    expect(find.text('只存在这台手机，没有云同步'), findsNothing);

    // 假开关已经撤掉：没有同步功能，就不该在界面上摆一个开关
    expect(find.text('通知提醒'), findsNothing);
    expect(find.text('后台同步'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('应用这套配色'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('翻到背面后「年度回顾」能进年视图', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    // 入口在背面，先把卡翻过来
    await tester.tap(find.text('寻烬工具箱'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('年度回顾'));
    await tester.pumpAndSettle();

    expect(find.byType(YearReviewPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('「关于我们」能进关于页，页内两块与联系方式齐全', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    final Finder list = find
        .descendant(
          of: find.byType(MinePage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(find.text('关于我们'), 220, scrollable: list);
    await tester.tap(find.text('关于我们'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutPage), findsOneWidget);
    // 顶栏标题与「关于」块里的名称同字，只在 AboutPage 内算一处
    expect(
      find.descendant(of: find.byType(AboutPage), matching: find.text('关于我们')),
      findsOneWidget,
    );
    expect(find.text('寻烬工具箱'), findsOneWidget);

    // 关于块：协议与隐私只摆名字、备案号占位，都不做跳转
    expect(find.text('用户协议'), findsOneWidget);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('暂未备案'), findsOneWidget);

    // 支持与社区
    expect(find.text('官网'), findsOneWidget);
    expect(find.text('39.106.159.23:82'), findsOneWidget);
    expect(find.text('发送邮件'), findsOneWidget);
    expect(find.text('xunjin_studio@126.com'), findsOneWidget);
    expect(find.text('QQ 群'), findsOneWidget);
    expect(find.text('1134205050'), findsOneWidget);

    // 页脚在屏外，滚到底再断言
    await tester.scrollUntilVisible(
      find.text('Copyright © 2026 寻烬工具箱'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(AboutPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Copyright © 2026 寻烬工具箱'), findsOneWidget);

    // 顶栏返回回到「我的」
    await tester.tap(find.byKey(const ValueKey<String>('module_back')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切「深色」：档位写进 ThemeStore，整页底色换成深色 token', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(ThemeStore.instance.mode.value, ThemeMode.dark);
    final expected = AppPalette.fromSeed(
      SeedStore.instance.seed.value,
      Brightness.dark,
      mono: SeedStore.instance.isMono,
    ).surface;
    expect(mineSurface(tester), expected, reason: '整页底色要跟着换成深色表面色');
    expect(tester.takeException(), isNull);
  });

  testWidgets('点一颗新种子：立即生效并持久化，不出现应用按钮', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    final beforeCard = ColorScheme.fromSeed(
      seedColor: SeedStore.instance.seed.value,
      brightness: Brightness.light,
    ).surfaceContainer;

    final blue = SeedStore.options.firstWhere((o) => o.name == '蓝色');
    await tester.tap(find.text(blue.name));
    await tester.pumpAndSettle();

    expect(SeedStore.instance.seed.value.toARGB32(), blue.color.toARGB32());

    // 点击即保存，不需要再点「应用这套配色」
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('theme_seed'), blue.color.toARGB32());
    expect(find.text('应用这套配色'), findsNothing);

    // 选中态要跟着走：蓝色标签用 primary，黑白退回次要文字色
    Color labelColor(String name) {
      final animated = tester.widget<AnimatedDefaultTextStyle>(
        find
            .ancestor(
              of: find.text(name),
              matching: find.byType(AnimatedDefaultTextStyle),
            )
            .first,
      );
      return animated.style.color!;
    }

    final scheme = ColorScheme.fromSeed(
      seedColor: blue.color,
      brightness: Brightness.light,
    );
    final bluePalette = AppPalette.fromSeed(blue.color, Brightness.light);
    expect(labelColor(blue.name), bluePalette.brandBlue);
    expect(labelColor(SeedStore.options.first.name), scheme.onSurfaceVariant);

    final afterCard = bluePalette.surfaceContainer;
    expect(afterCard, isNot(beforeCard));

    // 卡片实际用的就是新种子的 surfaceContainer，说明这层 token 真的铺到了组件上
    final cards = tester.widgetList<Container>(find.byType(Container)).where((
      c,
    ) {
      final decoration = c.decoration;
      return decoration is BoxDecoration &&
          decoration.borderRadius == BorderRadius.circular(18);
    }).toList();
    expect(cards, isNotEmpty);
    final firstCard = cards.first.decoration! as BoxDecoration;
    expect(firstCard.color, afterCard);
    expect(tester.takeException(), isNull);
  });

  testWidgets('换种子色整站跟着换：主页主题、底栏、认知树一起走', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final SeedOption mono = SeedStore.options.first;
    final Color green = SeedStore.options
        .firstWhere((SeedOption o) => o.name == '绿色')
        .color;

    // 起始：整站默认是黑白中性强调色
    expect(
      Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary,
      AppPalette.fromSeed(mono.color, Brightness.light, mono: true).brandBlue,
    );
    expect(
      tester.widget<AppTabBar>(find.byType(AppTabBar)).palette.brandBlue,
      AppPalette.fromSeed(mono.color, Brightness.light, mono: true).brandBlue,
    );

    // 到「我的」页点绿色
    await openMine(tester);
    await tester.tap(find.text('绿色'));
    await tester.pumpAndSettle();

    // 回到主页：主题、底栏、认知树入口卡的强调色都换成了绿种子
    await tester.tap(find.text('主页'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary,
      green,
    );
    expect(
      tester.widget<AppTabBar>(find.byType(AppTabBar)).palette.brandBlue,
      green,
    );

    // 认知树页也吃同一颗种子
    await tester.tap(find.text('认知树'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(CognitionTreePage)))
          .colorScheme
          .primary,
      green,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('「系统默认」真的跟随系统亮度', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    ThemeStore.instance.mode.value = ThemeMode.system;
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    final expected = AppPalette.fromSeed(
      SeedStore.instance.seed.value,
      Brightness.dark,
      mono: SeedStore.instance.isMono,
    ).surface;
    expect(mineSurface(tester), expected);

    // 系统切到浅色，页面自己跟着变，不需要再点一次
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    final expectedLight = AppPalette.fromSeed(
      SeedStore.instance.seed.value,
      Brightness.light,
      mono: SeedStore.instance.isMono,
    ).surface;
    expect(mineSurface(tester), expectedLight);
    expect(tester.takeException(), isNull);
  });

  testWidgets('黑白是第一颗并作为默认，浅深两档都是中性强调色', (tester) async {
    final SeedOption mono = SeedStore.options.first;
    expect(mono.name, '黑白');
    expect(mono.mono, isTrue);
    expect(SeedStore.instance.isMono, isTrue);

    final light = AppPalette.fromSeed(mono.color, Brightness.light, mono: true);
    final dark = AppPalette.fromSeed(mono.color, Brightness.dark, mono: true);
    expect(light.mono, isTrue);
    expect(dark.mono, isTrue);
    expect(light.brandBlue.computeLuminance(), lessThan(0.1));
    expect(dark.brandBlue.computeLuminance(), greaterThan(0.7));

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary,
      light.brandBlue,
    );
  });
}
