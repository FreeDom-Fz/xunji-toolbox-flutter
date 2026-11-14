import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/calc/engine/date_engine.dart';

void main() {
  group('日期解析', () {
    test('容忍 - / . 与 8 位纯数字', () {
      expect(parseDate('2026-11-13'), DateTime(2026, 11, 13));
      expect(parseDate('2026/11/13'), DateTime(2026, 11, 13));
      expect(parseDate('2026.11.13'), DateTime(2026, 11, 13));
      expect(parseDate('20261113'), DateTime(2026, 11, 13));
      expect(parseDate(' 2026-1-3 '), DateTime(2026, 1, 3));
    });

    test('非法日期返回 null', () {
      expect(parseDate('2026-02-30'), isNull);
      expect(parseDate('2026-13-01'), isNull);
      expect(parseDate('abc'), isNull);
      expect(parseDate(''), isNull);
      expect(parseDate('1899-01-01'), isNull);
    });

    test('格式化成 yyyy-MM-dd，星期用中文', () {
      expect(formatDate(DateTime(2026, 1, 3)), '2026-01-03');
      expect(weekdayLabel(DateTime(2026, 11, 13)), '周五');
      expect(weekdayLabel(DateTime(2026, 11, 15)), '周日');
    });
  });

  group('相差天数', () {
    test('1 号到 3 号：不含首尾 2 天，含首尾 3 天', () {
      final DateTime a = DateTime(2026, 11, 1);
      final DateTime b = DateTime(2026, 11, 3);
      expect(daysBetween(a, b), 2);
      expect(daysBetween(a, b, inclusive: true), 3);
    });

    test('结束早于起始时返回负数', () {
      expect(daysBetween(DateTime(2026, 11, 13), DateTime(2026, 11, 1)), -12);
    });
  });

  group('加减日期', () {
    test('1 月 31 日加一个月钳到 2 月 28 日', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    });

    test('闰年 2 月 29 日加一年变 2 月 28 日', () {
      expect(addYears(DateTime(2024, 2, 29), 1), DateTime(2025, 2, 28));
    });

    test('往前推也支持', () {
      expect(addMonths(DateTime(2026, 3, 31), -1), DateTime(2026, 2, 28));
      expect(addYears(DateTime(2026, 11, 13), -3), DateTime(2023, 11, 13));
    });
  });

  group('工作日', () {
    test('周一到周五共 5 个工作日，周末不算', () {
      expect(businessDaysBetween(DateTime(2026, 11, 9), DateTime(2026, 11, 13)), 5);
      expect(isWeekend(DateTime(2026, 11, 14)), isTrue);
      expect(isWeekend(DateTime(2026, 11, 13)), isFalse);
    });

    test('跨两周：11 月 9 日到 11 月 20 日共 10 个工作日', () {
      expect(businessDaysBetween(DateTime(2026, 11, 9), DateTime(2026, 11, 20)), 10);
    });

    test('起始晚于结束时自动交换', () {
      expect(businessDaysBetween(DateTime(2026, 11, 20), DateTime(2026, 11, 9)), 10);
    });

    test('周五往后数 1 个工作日落到周一', () {
      expect(addBusinessDays(DateTime(2026, 11, 13), 1), DateTime(2026, 11, 16));
      expect(addBusinessDays(DateTime(2026, 11, 13), 0), DateTime(2026, 11, 13));
    });
  });
}
