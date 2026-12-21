import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/i18n/app_language.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/pages/about_page.dart';
import 'package:studyapp/pages/cognition_tree_page.dart';
import 'package:studyapp/pages/display_font_page.dart';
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

  testWidgets('我的页排布：名片正面、翻面是今年摘要、个性化两条、关于，没有假通知开关', (tester) async {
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
    expect(find.text('慢慢深耕自己，时间自会给你答案'), findsOneWidget);
    expect(find.textContaining('应用版本'), findsNothing);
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

    expect(find.text('个性化'), findsOneWidget);
    expect(find.text('显示与字体'), findsOneWidget);
    expect(find.text('语言'), findsOneWidget);
    // 配色与档位都搬进了子页，本页不再直接露出
    expect(find.text('外观与主题'), findsNothing);
    expect(find.text('系统默认'), findsNothing);
    expect(find.text('黑白'), findsNothing);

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
    await tester.scrollUntilVisible(find.text('github.com/FreeDom-Fz/xunji-toolbox-flutter'), 220, scrollable: list);
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('关于我们'), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('项目开源'), findsOneWidget);
    // 两行都接了外链：更新指向 Releases，开源指向仓库
    expect(find.text('在 GitHub 查看最新版本'), findsOneWidget);
    expect(find.text('更新检查稍后接入'), findsNothing);

    // 仓库建好之后这一行接了真链接，「待补」的占位不该再出现
    expect(find.text('源码地址待补'), findsNothing);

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
    // 分组收紧后这一行可能只露一半，先把它完整拉进视口再点
    await tester.ensureVisible(find.text('关于我们'));
    await tester.pumpAndSettle();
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

  testWidgets('在「显示与字体」切「深色」：档位写进 ThemeStore，返回后整页底色换深色', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    await tester.tap(find.text('显示与字体'));
    await tester.pumpAndSettle();
    expect(find.byType(DisplayFontPage), findsOneWidget);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(ThemeStore.instance.mode.value, ThemeMode.dark);

    final expected = AppPalette.fromSeed(
      SeedStore.instance.seed.value,
      Brightness.dark,
      mono: SeedStore.instance.isMono,
    ).surface;
    expect(
      tester.widget<Scaffold>(find.descendant(
        of: find.byType(DisplayFontPage),
        matching: find.byType(Scaffold),
      )).backgroundColor,
      expected,
      reason: '子页底色要跟着换成深色表面色',
    );

    await tester.tap(find.byKey(const ValueKey<String>('module_back')));
    await tester.pumpAndSettle();
    expect(find.byType(DisplayFontPage), findsNothing);
    expect(mineSurface(tester), expected, reason: '整页底色要跟着换成深色表面色');
    expect(tester.takeException(), isNull);
  });

  testWidgets('配色只剩黑白一套：点卡即保存，勾在卡上，不出现应用按钮', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);
    await tester.tap(find.text('显示与字体'));
    await tester.pumpAndSettle();

    // 旧六套已下线，表里只剩黑白
    expect(SeedStore.options.length, 1);
    final SeedOption mono = SeedStore.options.first;
    expect(mono.name, '黑白');
    expect(mono.mono, isTrue);

    // 一张卡、三颗点：墨、灰白、白
    expect(find.text('黑白'), findsOneWidget);
    expect(previewDots(mono).length, 3);

    await tester.tap(find.text('黑白'));
    await tester.pumpAndSettle();

    expect(SeedStore.instance.isMono, isTrue);

    // 点击即保存，不需要再点「应用这套配色」
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('theme_seed'), mono.color.toARGB32());
    expect(find.text('应用这套配色'), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('配色表清空到一套后，主页、底栏、认知树仍共用同一套中性强调色', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final SeedOption mono = SeedStore.options.first;
    final AppPalette neutral = AppPalette.fromSeed(
      mono.color,
      Brightness.light,
      mono: true,
    );

    expect(
      Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary,
      neutral.brandBlue,
    );
    expect(
      tester.widget<AppTabBar>(find.byType(AppTabBar)).palette.brandBlue,
      neutral.brandBlue,
    );

    await tester.tap(find.text('认知树'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(CognitionTreePage)))
          .colorScheme
          .primary,
      neutral.brandBlue,
    );
    expect(
      SeedStore.options.where((SeedOption o) => o.name == '绿色'),
      isEmpty,
      reason: '下线配色不应再以任何形式回到表里',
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

  testWidgets('「语言」可选简体中文与英文，切换后整页文案跟着变', (tester) async {
    addTearDown(() => LanguageStore.instance.language.value = AppLanguage.zh);

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    await tester.tap(find.text('语言'));
    await tester.pumpAndSettle();

    // 两个选项，当前语言带勾
    expect(find.text('简体中文'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(LanguageStore.instance.language.value, AppLanguage.en);
    expect(find.text('Personalization'), findsOneWidget);
    expect(find.text('Display & Text'), findsOneWidget);
    expect(find.text('个性化'), findsNothing);

    // 切回简体中文，文案回到原样
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('简体中文'));
    await tester.pumpAndSettle();

    expect(LanguageStore.instance.language.value, AppLanguage.zh);
    expect(find.text('个性化'), findsOneWidget);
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
