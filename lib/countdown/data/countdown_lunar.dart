import 'package:lunar/lunar.dart';

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 法定节假日名称的英文写法；表里没有的名称原样返回
const Map<String, String> _holidayEn = <String, String>{
  '元旦': "New Year's Day",
  '除夕': "New Year's Eve",
  '春节': 'Spring Festival',
  '元宵节': 'Lantern Festival',
  '清明节': 'Qingming Festival',
  '劳动节': 'Labour Day',
  '端午节': 'Dragon Boat Festival',
  '中秋节': 'Mid-Autumn Festival',
  '国庆节': 'National Day',
};

/// 农历换算的唯一入口：项目里其它地方只通过这里碰 `lunar` 包
///
/// 口径：
/// - 农历月份在该包里用负数表示闰月（`-4` = 闰四月），这里对外统一给正数 +
///   单独的 `leap` 标记，避免负数散到页面上；
/// - 「每年农历」重复按**非闰月**的同月同日推算：闰月生日在平年落到同号平月，
///   闰年若该月有闰月也不强求闰月（与主流日历 App 一致，写进页面提示）；
/// - 农历小月只有 29 天，原本 30 的祭日在小月自动落到 29。
class LunarHelper {
  LunarHelper._();

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// 2026-11-13 这类公历日期 → 「农历十月初五」
  static String label(DateTime solar) {
    try {
      final Lunar lunar = Lunar.fromDate(solar);
      final int month = lunar.getMonth();
      if (_en) {
        return 'Lunar ${month < 0 ? 'leap ' : ''}${month.abs()}/${lunar.getDay()}';
      }
      final String prefix = month < 0 ? '闰' : '';
      return '农历$prefix${lunar.getMonthInChinese()}月${lunar.getDayInChinese()}';
    } catch (_) {
      return '';
    }
  }

  /// 公历 → 农历月 / 日（月恒为正，闰月由 leap 标出）
  static ({int month, int day, bool leap})? monthDay(DateTime solar) {
    try {
      final Lunar lunar = Lunar.fromDate(solar);
      final int month = lunar.getMonth();
      return (month: month.abs(), day: lunar.getDay(), leap: month < 0);
    } catch (_) {
      return null;
    }
  }

  /// 农历某年某月某日 → 公历日期；闰月按传入的 leap 走，日期不存在时回退到 29
  static DateTime? solarOf({required int year, required int month, required int day, bool leap = false}) {
    for (int d = day; d >= day - 1 && d >= 1; d--) {
      try {
        final Solar solar = Lunar.fromYmd(year, leap ? -month : month, d).getSolar();
        return DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// 从 [from] 起（含当天）的下一个「农历同月同日」，最多往后找 3 年
  static DateTime? nextOccurrence({required int month, required int day, DateTime? from}) {
    final DateTime start = from ?? DateTime.now();
    final DateTime today = DateTime(start.year, start.month, start.day);
    for (int i = 0; i <= 3; i++) {
      final DateTime? solar = solarOf(year: today.year + i, month: month, day: day);
      if (solar == null) continue;
      if (!solar.isBefore(today)) return solar;
    }
    return null;
  }

  /// 某公历日是否是法定节假日（含调休上班日判定）
  static Holiday? holiday(DateTime day) => HolidayUtil.getHolidayByYmd(day.year, day.month, day.day);

  /// 「春节」「国庆节」这类节日名（只有法定节假日能取到，其余返回空）
  static String holidayName(DateTime day) {
    final String name = holiday(day)?.getName() ?? '';
    if (!_en || name.isEmpty) return name;
    // 连休跨两个节日时名称用「、」拼起来，逐段翻
    return name
        .split('、')
        .map((String part) => _holidayEn[part] ?? part)
        .join(' & ');
  }

  /// 便于导出与日志：2026-11-13
  static String dateText(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';
}
