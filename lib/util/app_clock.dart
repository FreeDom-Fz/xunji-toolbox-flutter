/// 全局「现在」。
///
/// 为什么绕一层：统计页、记账页、记录页的大量断言都建立在「今天落在哪个月」
/// 上面——区间默认值、近 N 个月的起止、同环比写「较 X 月」、记账页只列当月。
/// 这些用例原本把日期写成 2026 年 11 月，跑测试那天一旦过了 11 月就集体变红，
/// 和被改的代码毫无关系。
///
/// 所以业务代码一律问 [appNow]，测试在 setUp 里把 [debugNowOverride] 钉死，
/// 断言就能永远对得上夹具。生产环境这个钩子恒为 null，行为与 DateTime.now() 一致。
library;

/// 测试专用：非 null 时 [appNow] 返回它的值。只在 test/ 里赋值。
DateTime Function()? debugNowOverride;

/// 当前时间。业务代码取代 `DateTime.now()`，测试外等价。
DateTime appNow() => debugNowOverride?.call() ?? DateTime.now();

/// 今天（时分秒清零）。
DateTime appToday() {
  final now = appNow();
  return DateTime(now.year, now.month, now.day);
}
