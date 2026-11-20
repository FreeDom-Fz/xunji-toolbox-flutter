import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/tree_repository.dart';
import 'focus/focus_router.dart';
import 'focus/services/focus_native.dart';
import 'i18n/app_language.dart';
import 'i18n/tr.dart';
import 'ledger/data/ledger_store.dart';
import 'ledger/ledger_router.dart';
import 'ledger/services/ledger_native.dart';
import 'mistake/data/mistake_store.dart';
import 'mistake/mistake_router.dart';
import 'mistake/services/mistake_native.dart';
import 'mistake/services/mistake_reminder.dart';
import 'pages/main_page.dart';
import 'pages/quick_access_store.dart';
import 'theme/app_scroll_behavior.dart';
import 'theme/app_theme.dart';
import 'theme/seed_store.dart';
import 'theme/theme_store.dart';
import 'widgets/app_toast.dart';
import 'widgets/glass_surface.dart';

/// 全局导航键：桌面快捷方式（记收入 / 记支出 / 本月账单）要把对应页面直接压上来
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeStore.instance.load();
  await SeedStore.instance.load();
  await LanguageStore.instance.load();
  await QuickAccessStore.instance.load();
  await TreeRepository.instance.init();
  // 快捷方式与账本锁都要先知道账本状态，冷启动时读一次
  await LedgerStore.instance.load();
  // 错题本：首页、全局搜索、今日复盘、复习提醒都要用到题库
  await MistakeStore.instance.load();
  await MistakeReminder.sync(MistakeStore.instance);
  // 底栏玻璃着色器先编译好：放到首帧之后会先画一版模糊底栏再跳成玻璃
  await GlassShaderStore.warmUp();
  runApp(const XunjiApp());

  // 运行中再点快捷方式：MainActivity 的 onNewIntent 会从这里转发过来
  LedgerNative.listenShortcut((String shortcut) {
    LedgerRouter.openFromShortcut(appNavigatorKey.currentState, shortcut);
  });
  // 番茄到点提醒被点开：冷启动与运行中都直接落到专注页，不先回首页
  FocusNative.listenOpenFocus(() {
    FocusRouter.openFromRoot(appNavigatorKey);
  });
  // 错题复习提醒被点开：直达「重做」，不用先回首页再找入口
  MistakeNative.listenOpen(() {
    MistakeBookRouter.openReviewFromRoot(appNavigatorKey);
  });
  // 冷启动带进来的快捷方式：等首帧渲染完再压路由，避免导航器尚未就绪
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final String? shortcut = await LedgerNative.takePendingShortcut();
    if (shortcut != null) {
      LedgerRouter.openFromShortcut(appNavigatorKey.currentState, shortcut);
    }
    if (await FocusNative.takePendingOpen()) {
      await FocusRouter.openFromRoot(appNavigatorKey);
    }
    if (await MistakeNative.takePendingOpen()) {
      await MistakeBookRouter.openReviewFromRoot(appNavigatorKey);
    }
  });
}

/// 提示属于它出现的那一页，翻页就收掉，不做「跟着飘到新页面」。
/// 提示现在挂在 rootOverlay 上（AppToast），不归某个 Scaffold 管，
/// 所以出口换成 AppToast.hideCurrent()。
class SnackBarScopeObserver extends NavigatorObserver {
  void _clear() {
    AppToast.hideCurrent();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _clear();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _clear();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _clear();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _clear();
}

class XunjiApp extends StatelessWidget {
  const XunjiApp({super.key});
  @override
  Widget build(BuildContext context) {
    // 外观档位、种子色、语言任一变化，整棵树都要重新派生
    return AppLanguageScope(
      notifier: LanguageStore.instance.language,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          ThemeStore.instance.mode,
          SeedStore.instance.seed,
          LanguageStore.instance.language,
        ]),
        builder: (context, _) {
          final Color seed = SeedStore.instance.seed.value;
          final AppLanguage language = LanguageStore.instance.language.value;
          return MaterialApp(
            title: language == AppLanguage.en
                ? 'Xunji Toolbox'
                : '寻烬工具箱',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(
            AppPalette.fromSeed(seed, Brightness.light),
            Brightness.light,
          ),
          darkTheme: buildAppTheme(
            AppPalette.fromSeed(seed, Brightness.dark),
            Brightness.dark,
          ),
          themeMode: ThemeStore.instance.mode.value,
          // 选区工具条装不下时那个折叠按钮、系统弹层文案都取这套 delegate，
          // 跟着语言走：中文 zh_CN，英文 en_US
          locale: language.locale,
          supportedLocales: const <Locale>[
            Locale('zh', 'CN'),
            Locale('en', 'US'),
          ],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // 换肤本身由 MainPage 的圆形裁剪完成；这里禁用主题自带的渐变，
          // 保证提交那一刻配色是瞬间切换的，扩散铺满后不会再多一段 200ms 的补渐变
          themeAnimationDuration: Duration.zero,
          // 滚动全部走 iOS 的橡皮筋：滚到边界还能拽出一段再弹回。Android 默认
          // 是 Clamping，到头直接停住，第一次滑动就能感觉出不是 iOS
          scrollBehavior: const AppScrollBehavior(),
          navigatorKey: appNavigatorKey,
          navigatorObservers: <NavigatorObserver>[SnackBarScopeObserver()],
          home: const MainPage(),
          );
        },
      ),
    );
  }
}
