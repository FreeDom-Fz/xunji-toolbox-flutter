import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/ledger/data/amount_calc.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';

void main() {
  group('AmountExpr 四则运算', () {
    test('单个数字直接转分', () {
      expect(AmountExpr.centsOf('12.3'), 1230);
      expect(AmountExpr.centsOf('0'), 0);
      expect(AmountExpr.centsOf('12.'), 1200);
    });

    test('加减乘除按优先级', () {
      expect(AmountExpr.centsOf('29.9+15.5'), 4540);
      expect(AmountExpr.centsOf('29.9+15.5-2'), 4340);
      expect(AmountExpr.centsOf('2×3.5'), 700);
      expect(AmountExpr.centsOf('2*3.5'), 700);
      expect(AmountExpr.centsOf('10÷4'), 250);
      expect(AmountExpr.centsOf('12+2*3'), 1800);
    });

    test('一元负号', () {
      expect(AmountExpr.centsOf('-5'), -500);
      expect(AmountExpr.centsOf('12*-3'), -3600);
      expect(AmountExpr.centsOf('-5+10'), 500);
    });

    test('非法输入返回 null', () {
      expect(AmountExpr.centsOf(''), null);
      expect(AmountExpr.centsOf('abc'), null);
      expect(AmountExpr.centsOf('10÷0'), null);
      expect(AmountExpr.centsOf('12+'), null);
      expect(AmountExpr.centsOf('1.2.3'), null);
    });

    test('浮点误差不会漏到分', () {
      // 0.1 + 0.2 的经典误差，取整到分后必须正好 0.30
      expect(AmountExpr.centsOf('0.1+0.2'), 30);
      expect(AmountExpr.centsOf('1.1+2.2'), 330);
    });

    test('endsWithOperator 判断续输状态', () {
      expect(AmountExpr.endsWithOperator('12+'), true);
      expect(AmountExpr.endsWithOperator('12×'), true);
      expect(AmountExpr.endsWithOperator('12'), false);
      expect(AmountExpr.endsWithOperator(''), false);
    });

    test('display 去尾零', () {
      expect(AmountExpr.display(4540), '45.4');
      expect(AmountExpr.display(4500), '45');
      expect(AmountExpr.display(4505), '45.05');
      expect(AmountExpr.display(-100), '-1');
    });
  });

  group('L 金额格式化', () {
    test('元转文本带千分位', () {
      expect(L.money(123456789), '¥1,234,567.89');
      expect(L.money(0), '¥0.00');
      expect(L.plain(4540), '45.40');
      expect(L.parseAmount('45.4'), 4540);
      expect(L.parseAmount(''), null);
      expect(L.parseAmount('¥1,200'), 120000);
    });

    test('日期键与月份边界', () {
      final DateTime d = DateTime(2026, 11, 12, 9, 5);
      expect(L.dateKey(d), '2026-11-12');
      expect(L.time(d), '09:05');
      final DateTime start = L.monthStart(d);
      final DateTime end = L.monthEnd(d);
      expect(start.day, 1);
      expect(end.month, 11);
      expect(end.day, 30);
      expect(L.sameMonth(d, DateTime(2026, 11, 1)), true);
      expect(L.sameMonth(d, DateTime(2026, 10, 1)), false);
      expect(L.addMonths(DateTime(2026, 12, 1), 1).month, 1);
      expect(L.addMonths(DateTime(2026, 12, 1), 1).year, 2027);
    });
  });
}
