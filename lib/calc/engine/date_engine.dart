/// 日期计算：相差天数、加减天数/月/年、工作日天数。
/// 只按日期算，不带时区换算；工作日只跳过周六周日，不认法定节假日与调休。
library;

import 'dart:math' as math;

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

const List<String> _weekdays = <String>['一', '二', '三', '四', '五', '六', '日'];
const List<String> _weekdaysEn = <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const List<String> _weekdaysShortEn = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String weekdayLabel(DateTime d) => _en ? _weekdaysEn[d.weekday - 1] : '周${_weekdays[d.weekday - 1]}';

String weekdayShort(DateTime d) => _en ? _weekdaysShortEn[d.weekday - 1] : '周${_weekdays[d.weekday - 1]}';

/// 解析 2026-11-13 / 2026/11/13 / 2026.11.13 / 20261113；非法返回 null
DateTime? parseDate(String text) {
  final String t = text.trim();
  if (t.isEmpty) return null;
  String normalized = t.replaceAll('/', '-').replaceAll('.', '-');
  if (RegExp(r'^\d{8}$').hasMatch(normalized)) {
    normalized = '${normalized.substring(0, 4)}-${normalized.substring(4, 6)}-${normalized.substring(6, 8)}';
  }
  final List<String> parts = normalized.split('-');
  if (parts.length != 3) return null;
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (y < 1900 || y > 2200 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  final DateTime parsed = DateTime(y, m, d);
  if (parsed.year != y || parsed.month != m || parsed.day != d) return null;
  return DateTime(y, m, d);
}

String formatDate(DateTime d) {
  final String m = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

/// 相隔天数（end - start），[inclusive] 为 true 时首尾都算，即加 1
int daysBetween(DateTime start, DateTime end, {bool inclusive = false}) {
  final DateTime a = DateTime(start.year, start.month, start.day);
  final DateTime b = DateTime(end.year, end.month, end.day);
  final int diff = b.difference(a).inDays;
  return inclusive ? diff + 1 : diff;
}

DateTime addMonths(DateTime d, int months) {
  final int total = d.year * 12 + (d.month - 1) + months;
  final int year = total ~/ 12;
  final int month = total % 12 + 1;
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, math.min(d.day, lastDay));
}

DateTime addYears(DateTime d, int years) => addMonths(d, years * 12);

bool isWeekend(DateTime d) => d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;

/// 区间内的工作日数（含首含尾，跳过周六周日）；起始晚于结束时自动交换
int businessDaysBetween(DateTime start, DateTime end) {
  DateTime a = DateTime(start.year, start.month, start.day);
  DateTime b = DateTime(end.year, end.month, end.day);
  if (b.isBefore(a)) {
    final DateTime tmp = a;
    a = b;
    b = tmp;
  }
  int count = 0;
  DateTime cursor = a;
  while (!cursor.isAfter(b)) {
    if (!isWeekend(cursor)) count++;
    cursor = cursor.add(const Duration(days: 1));
  }
  return count;
}

/// 从起始日起往后数第 N 个工作日（N 为 0 返回起始日当天）
DateTime addBusinessDays(DateTime start, int n) {
  DateTime cursor = DateTime(start.year, start.month, start.day);
  int left = math.max(0, n);
  while (left > 0) {
    cursor = cursor.add(const Duration(days: 1));
    if (!isWeekend(cursor)) left--;
  }
  return cursor;
}
