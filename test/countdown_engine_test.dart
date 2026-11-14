import 'package:flutter_test/flutter_test.dart';
import 'package:lunar/lunar.dart';
import 'package:studyapp/countdown/data/countdown_lunar.dart';
import 'package:studyapp/countdown/engine/countdown_engine.dart';
import 'package:studyapp/countdown/models/countdown_models.dart';

CountdownEvent _event({
  required DateTime target,
  CountdownMode mode = CountdownMode.countdown,
  CountdownRepeat repeat = CountdownRepeat.none,
  bool inclusive = false,
  bool hasTime = false,
}) {
  return CountdownEvent(
    id: 'e1',
    title: '测试',
    target: target,
    mode: mode,
    repeat: repeat,
    inclusiveDay: inclusive,
    hasTime: hasTime,
  );
}

void main() {
  group('日期算术', () {
    test('dayDiff 按自然日算，跨月与跨年都稳定', () {
      expect(CountdownEngine.dayDiff(DateTime(2026, 11, 13), DateTime(2026, 11, 20)), 7);
      expect(CountdownEngine.dayDiff(DateTime(2026, 12, 31), DateTime(2027, 1, 2)), 2);
      expect(CountdownEngine.dayDiff(DateTime(2026, 11, 20), DateTime(2026, 11, 13)), -7);
    });

    test('含当天把当天算进剩余天数', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent plain = _event(target: DateTime(2026, 11, 16));
      final CountdownEvent incl = _event(target: DateTime(2026, 11, 16), inclusive: true);
      expect(CountdownEngine.daysUntilNext(plain, now), 3);
      expect(CountdownEngine.daysUntilNext(incl, now), 4);
    });

    test('正计时用「已过」天数，含当天同样生效', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 11, 10), mode: CountdownMode.countUp);
      expect(CountdownEngine.daysSinceLast(e, now), 3);
      expect(CountdownEngine.daysSinceLast(e.copyWith(inclusiveDay: true), now), 4);
    });

    test('月与年重复会把月底夹到当月最后一天', () {
      final CountdownEvent e = _event(target: DateTime(2026, 1, 31), repeat: CountdownRepeat.everyMonth);
      final DateTime next = CountdownEngine.occurrenceOnOrAfter(e, DateTime(2026, 2, 5));
      expect(next, DateTime(2026, 2, 28));
      final CountdownEvent yearly = _event(target: DateTime(2024, 2, 29), repeat: CountdownRepeat.everyYear);
      expect(CountdownEngine.occurrenceOnOrAfter(yearly, DateTime(2026, 1, 1)), DateTime(2026, 2, 28));
    });

    test('每天 / 每周重复不会停在原始过去日期', () {
      final DateTime now = DateTime(2026, 11, 13, 9);
      final CountdownEvent daily = _event(target: DateTime(2026, 1, 1), repeat: CountdownRepeat.everyDay);
      expect(CountdownEngine.occurrenceOnOrAfter(daily, now), DateTime(2026, 11, 13));
      final CountdownEvent weekly = _event(target: DateTime(2026, 1, 5), repeat: CountdownRepeat.everyWeek);
      // 2026-01-05 是周一，今天 11-13 是周五 → 下一次是 11-16 周一
      expect(CountdownEngine.occurrenceOnOrAfter(weekly, now), DateTime(2026, 11, 16));
    });

    test('农历重复按同月同日往后找，闰月读成正数', () {
      // 2026 年中秋（农历八月十五）在公历 2026-09-25
      final Lunar lunar = Lunar.fromYmd(2026, 8, 15);
      final DateTime midAutumn = DateTime(
        lunar.getSolar().getYear(),
        lunar.getSolar().getMonth(),
        lunar.getSolar().getDay(),
      );
      expect(LunarHelper.label(midAutumn), contains('八月'));
      final CountdownEvent e = _event(target: midAutumn, repeat: CountdownRepeat.lunarYear);
      final DateTime next = CountdownEngine.occurrenceOnOrAfter(e, DateTime(2026, 9, 26));
      expect(next.year, 2027);
      expect(LunarHelper.monthDay(next)!.month, 8);
      expect(LunarHelper.monthDay(next)!.day, 15);
      final CountdownEvent fromBefore = _event(target: midAutumn, repeat: CountdownRepeat.lunarYear);
      expect(CountdownEngine.occurrenceOnOrAfter(fromBefore, DateTime(2026, 9, 1)), midAutumn);
    });

    test('农历小月没有 30 日时落到 29 日', () {
      // 先找一个 2026 年只有 29 天的农历月，再验证 30 日会回退
      int? smallMonth;
      for (int m = 1; m <= 12 && smallMonth == null; m++) {
        try {
          Lunar.fromYmd(2026, m, 30);
        } catch (_) {
          smallMonth = m;
        }
      }
      expect(smallMonth, isNotNull, reason: '2026 年应该有农历小月');
      final DateTime? solar = LunarHelper.solarOf(year: 2026, month: smallMonth!, day: 30);
      expect(solar, isNotNull);
      expect(LunarHelper.monthDay(solar!)!.day, 29);
    });
  });

  group('模式与日期打架（倒计时选了过去的日期）', () {
    test('不重复的倒计时落在过去，按「已过」算，不出现「还有」', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 10, 13));
      expect(CountdownEngine.effectiveMode(e, now), CountdownMode.countUp);
      expect(CountdownEngine.signedDays(e, now), 31);
      expect(CountdownEngine.bigNumber(e, now), 31);
      expect(CountdownEngine.headline(e, now), '已过 31 天');
      expect(CountdownEngine.headline(e, now).contains('还有'), isFalse);
    });

    test('含当天在已过的日期上不会把符号弄反', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 10, 13), inclusive: true);
      expect(CountdownEngine.signedDays(e, now), 32);
      expect(CountdownEngine.headline(e, now), '已过 32 天');
    });

    test('不重复的正计时落在未来，按「还剩」算', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 11, 20), mode: CountdownMode.countUp);
      expect(CountdownEngine.effectiveMode(e, now), CountdownMode.countdown);
      expect(CountdownEngine.signedDays(e, now), 7);
      expect(CountdownEngine.headline(e, now), '还剩 7 天');
    });

    test('目标就是今天时保留用户选的模式', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 11, 13));
      expect(CountdownEngine.effectiveMode(e, now), CountdownMode.countdown);
      expect(CountdownEngine.headline(e, now), '就是今天');
    });

    test('重复条目的模式不受日期影响，仍按「下一次」算', () {
      final DateTime now = DateTime(2026, 11, 13, 10);
      final CountdownEvent e = _event(target: DateTime(2026, 10, 13), repeat: CountdownRepeat.everyYear);
      expect(CountdownEngine.effectiveMode(e, now), CountdownMode.countdown);
      expect(CountdownEngine.signedDays(e, now), greaterThan(0));
      expect(CountdownEngine.headline(e, now).startsWith('还剩'), isTrue);
    });
  });

  group('工作日', () {
    test('法定节假日不算工作日，周末不算', () {
      expect(CountdownEngine.isWorkday(DateTime(2026, 10, 1)), isFalse); // 国庆
      expect(CountdownEngine.isWorkday(DateTime(2026, 11, 14)), isFalse); // 周六
    });

    test('调休上班日算工作日', () {
      DateTime? workdayWeekend;
      for (int i = 0; i < 30 && workdayWeekend == null; i++) {
        final DateTime day = DateTime(2026, 1, 1).add(Duration(days: i));
        final Holiday? holiday = LunarHelper.holiday(day);
        final bool weekend = day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
        if (weekend && holiday != null && holiday.isWork()) workdayWeekend = day;
      }
      expect(workdayWeekend, isNotNull, reason: '2026 年元旦附近应该有调休上班的周末');
      expect(CountdownEngine.isWorkday(workdayWeekend!), isTrue);
    });

    test('工作日区间（含首尾）与自然日区间分开算', () {
      final DateTime start = DateTime(2026, 11, 13);
      final DateTime end = DateTime(2026, 11, 20);
      final int natural = CountdownEngine.dayDiff(start, end) + 1;
      final int work = CountdownEngine.workdaysBetween(start, end, inclusiveStart: true, inclusiveEnd: true);
      expect(work, lessThan(natural));
      // 「还剩」不含今天，所以只数 start 之后的工作日
      expect(
        CountdownEngine.workdaysUntil(_event(target: end), start),
        CountdownEngine.workdaysBetween(start, end, inclusiveEnd: true),
      );
    });
  });

  group('时长拆分', () {
    test('一年两个月三天，时分秒按钟点差', () {
      final DateTime from = DateTime(2025, 1, 10, 9, 0);
      final DateTime to = DateTime(2026, 3, 13, 10, 30);
      final CountdownDuration d = CountdownEngine.durationBetween(from, to);
      expect(d.years, 1);
      expect(d.months, 2);
      expect(d.days, 3);
      expect(d.hours, 1);
      expect(d.minutes, 30);
    });

    test('末日 23:59 与次日 00:01 只差 2 分钟，不算两天', () {
      final CountdownDuration d = CountdownEngine.durationBetween(
        DateTime(2026, 11, 13, 23, 59),
        DateTime(2026, 11, 14, 0, 1),
      );
      expect(d.days, 0);
      expect(d.hours, 0);
      expect(d.minutes, 2);
    });
  });

  group('时刻的写法（不把上午 12 点显示成 0:00）', () {
    test('零点写凌晨 0:00，中午写中午 12:00', () {
      expect(CountdownEngine.hourMinuteText(0, 0), '凌晨 0:00');
      expect(CountdownEngine.hourMinuteText(0, 30), '凌晨 0:30');
      expect(CountdownEngine.hourMinuteText(12, 0), '中午 12:00');
    });

    test('上下午按 12 小时制显示，小时不出现 13 以上', () {
      expect(CountdownEngine.hourMinuteText(9, 0), '上午 9:00');
      expect(CountdownEngine.hourMinuteText(17, 0), '下午 5:00');
      expect(CountdownEngine.hourMinuteText(21, 6), '晚上 9:06');
      expect(CountdownEngine.hourMinuteText(23, 59), '深夜 11:59');
      expect(CountdownEngine.hourMinuteText(6, 0), '早晨 6:00');
    });

    test('零点也要写出时刻，不能只剩日期', () {
      expect(CountdownEngine.dateTimeTextWithClock(DateTime(2027, 11, 13, 0, 0)), '2027-11-13 凌晨 0:00');
      expect(CountdownEngine.dateTimeTextWithClock(DateTime(2026, 11, 13, 12, 0)), '2026-11-13 中午 12:00');
    });
  });
}
