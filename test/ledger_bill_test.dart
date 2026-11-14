import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/bill_import.dart';
import 'package:studyapp/ledger/data/bill_models.dart';
import 'package:studyapp/ledger/data/bill_parser.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';

/// 造一份和微信导出结构一样的 xlsx：说明区 + 分隔线 + 表头 + 明细
List<int> buildBillXlsx({
  required List<List<String>> rows,
  String summary = '共 3 笔记录',
  String income = '收入：1笔 100.00元',
  String expense = '支出：2笔 300.00元',
  String neutral = '中性交易：0笔 0.00元',
}) {
  final Excel excel = Excel.createExcel();
  final Sheet sheet = excel['Sheet1'];
  sheet.appendRow(<CellValue>[TextCellValue('微信支付账单明细')]);
  sheet.appendRow(<CellValue>[TextCellValue('微信昵称：[测试]')]);
  sheet.appendRow(<CellValue>[TextCellValue('起始时间：[2026-01-01 00:00:00] 终止时间：[2026-11-13 18:32:42]')]);
  sheet.appendRow(<CellValue>[TextCellValue('导出类型：[全部账单]')]);
  sheet.appendRow(<CellValue>[TextCellValue('导出时间：[2026-11-13 18:32:42]')]);
  sheet.appendRow(<CellValue>[TextCellValue(summary)]);
  sheet.appendRow(<CellValue>[TextCellValue(income)]);
  sheet.appendRow(<CellValue>[TextCellValue(expense)]);
  sheet.appendRow(<CellValue>[TextCellValue(neutral)]);
  sheet.appendRow(<CellValue>[TextCellValue('注：')]);
  sheet.appendRow(<CellValue>[TextCellValue('1. 充值/提现/理财通购买/零钱通存取/信用卡还款等交易，将计入中性交易')]);
  sheet.appendRow(<CellValue>[TextCellValue('---------------------微信支付账单明细列表--------')]);
  sheet.appendRow(<CellValue>[
    TextCellValue('交易时间'),
    TextCellValue('交易类型'),
    TextCellValue('交易对方'),
    TextCellValue('商品'),
    TextCellValue('收/支'),
    TextCellValue('金额(元)'),
    TextCellValue('支付方式'),
    TextCellValue('当前状态'),
    TextCellValue('交易单号'),
    TextCellValue('商户单号'),
    TextCellValue('备注'),
  ]);
  for (final List<String> r in rows) {
    sheet.appendRow(<CellValue>[for (final String v in r) TextCellValue(v)]);
  }
  return excel.encode() ?? <int>[];
}

List<String> billRow({
  required String time,
  String type = '商户消费',
  String peer = '测试超市',
  String goods = 'PCD主扫-测试-123',
  String direction = '支出',
  required String amount,
  String pay = '零钱',
  String status = '支付成功',
  required String tradeNo,
  String remark = '/',
}) {
  return <String>[time, type, peer, goods, direction, amount, pay, status, tradeNo, '/', remark];
}

Future<void> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await LedgerStore.instance.load(force: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(freshStore);

  group('解析', () {
    test('说明区与明细都能读出来', () {
      final List<int> bytes = buildBillXlsx(
        rows: <List<String>>[
          billRow(time: '2026-11-13 07:58:29', amount: '3.6', tradeNo: 'T1'),
          billRow(time: '2026-11-12 07:50:24', peer: '食堂收款', goods: '/', amount: '12', tradeNo: 'T2'),
          billRow(
            time: '2026-11-11 21:26:29',
            type: '转账',
            peer: '发给妈 (黄)',
            goods: '/',
            amount: '100',
            direction: '收入',
            status: '已存入零钱',
            tradeNo: 'T3',
          ),
        ],
      );
      final BillDoc doc = BillParser.parseXlsx(bytes);
      expect(doc.rows.length, 3);
      expect(doc.nickname, '测试');
      expect(doc.declared?.count, 3);
      expect(doc.actual.expenseCents, 1560, reason: '3.60 + 12.00');
      expect(doc.rows.first.time, DateTime(2026, 11, 13, 7, 58, 29));
      expect(doc.rows.first.amountCents, 360);
      expect(doc.rows.first.direction, BillDirection.expense);
      expect(doc.rows.first.payMethod, '零钱');
      expect(doc.rows.first.tradeNo, 'T1');
    });

    test('不是账单的文件会被拒绝', () {
      final List<int> bytes = buildBillXlsx(rows: <List<String>>[]);
      expect(() => BillParser.parseXlsx(bytes), throwsA(isA<BillParseException>()));
    });

    test('金额带 ¥ 与千分位也能解析', () {
      expect(parseBillCents('¥1,234.56'), 123456);
      expect(parseBillCents('3.6'), 360);
      expect(parseBillCents(''), 0);
    });
  });

  group('映射', () {
    BillRow row({
      String type = '商户消费',
      String peer = '测试超市',
      String goods = '/',
      BillDirection d = BillDirection.expense,
      int cents = 360,
      String pay = '零钱',
      String status = '支付成功',
      String tradeNo = 'X1',
      int rowIndex = 19,
      DateTime? time,
    }) {
      return BillRow(
        time: time ?? DateTime(2026, 11, 13, 7, 58),
        tradeType: type,
        peer: peer,
        goods: goods,
        direction: d,
        amountCents: cents,
        payMethod: pay,
        status: status,
        tradeNo: tradeNo,
        merchantNo: '/',
        remark: '/',
        rowIndex: rowIndex,
      );
    }

    test('超市归日用、食堂归餐饮、转账归人情', () {
      expect(BillImporter.expenseCategoryOf(row(peer: '吉水县莲洁超市')), 'cat_daily');
      expect(BillImporter.expenseCategoryOf(row(peer: '食堂收款', goods: '食堂')), 'cat_food');
      expect(BillImporter.expenseCategoryOf(row(type: '转账', peer: '发给妈 (黄)')), 'cat_social');
      expect(BillImporter.expenseCategoryOf(row(type: '微信红包（单发）', peer: '发给老弟')), 'cat_social');
      expect(BillImporter.expenseCategoryOf(row(peer: '中国电信')), 'cat_phone');
      expect(BillImporter.expenseCategoryOf(row(peer: '淘宝平台商户')), 'cat_shop');
    });

    test('零钱提现记成转账，不进收支统计', () async {
      final BillDoc doc = BillDoc(
        rows: <BillRow>[
          row(
            type: '零钱提现',
            peer: '招商银行(4617)',
            d: BillDirection.neutral,
            cents: 240,
            pay: '招商银行储蓄卡(4617)',
            status: '提现已到账',
            tradeNo: 'N1',
          ),
        ],
      );
      final BillPlan plan = BillImporter.plan(doc, LedgerStore.instance);
      expect(plan.drafts.single.type, EntryType.transfer);
      expect(plan.drafts.single.accountName, '微信');
      expect(plan.drafts.single.toAccountName, '招商银行储蓄卡(4617)');
      expect(plan.centsOf(EntryType.expense), 0);
    });

    test('退款行与支出配对，原支出标 refunded', () {
      final BillDoc doc = BillDoc(
        rows: <BillRow>[
          row(peer: '拼多多', cents: 8645, status: '已全额退款', tradeNo: 'E1', rowIndex: 30, time: DateTime(2026, 10, 13, 9)),
          row(
            type: '拼多多平台商户-退款',
            peer: '拼多多平台商户',
            d: BillDirection.income,
            cents: 8645,
            status: '已全额退款',
            tradeNo: 'R1',
            rowIndex: 29,
            time: DateTime(2026, 10, 17, 9),
          ),
        ],
      );
      final BillPlan plan = BillImporter.plan(doc, LedgerStore.instance);
      expect(plan.refundPairs, 1);
      expect(plan.drafts.where((BillDraft d) => d.refunded).length, 1);
    });
  });

  group('写入与去重', () {
    test('导入后条数与金额对得上，再导一次全部跳过', () async {
      final BillDoc doc = BillDoc(
        rows: <BillRow>[
          BillRow(
            time: DateTime(2026, 11, 13, 7, 58),
            tradeType: '商户消费',
            peer: '莲洁超市',
            goods: '/',
            direction: BillDirection.expense,
            amountCents: 360,
            payMethod: '零钱',
            status: '支付成功',
            tradeNo: 'A1',
            merchantNo: '/',
            remark: '/',
            rowIndex: 19,
          ),
          BillRow(
            time: DateTime(2026, 11, 12, 12, 0),
            tradeType: '转账',
            peer: '发给妈 (黄)',
            goods: '/',
            direction: BillDirection.income,
            amountCents: 10000,
            payMethod: '/',
            status: '已存入零钱',
            tradeNo: 'A2',
            merchantNo: '/',
            remark: '/',
            rowIndex: 20,
          ),
        ],
      );
      final LedgerStore s = LedgerStore.instance;
      final BillPlan plan = BillImporter.plan(doc, s);
      final BillApplyResult r = await BillImporter.apply(plan, s);
      expect(r.inserted, 2);
      expect(s.allEntries.length, 2);
      expect(s.allEntries.firstWhere((LedgerEntry e) => e.externalId == 'A1').refunded, false);

      final BillPlan again = BillImporter.plan(doc, s);
      expect(again.drafts, isEmpty);
      expect(again.existing.length, 2);
    });

    test('旧数据没有 externalId 也能读回', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        LedgerStore.storageKey: '{"v":1,"books":[],"entries":[{"id":"old1","bk":"bk_daily","type":"expense","amount":500,"cat":"cat_food","acc":"acc_cash","t":"2026-01-02T12:00:00.000"}]}',
      });
      await LedgerStore.instance.load(force: true);
      expect(LedgerStore.instance.allEntries.single.externalId, '');
      expect(LedgerStore.instance.allEntries.single.refunded, false);
    });

    test('别的账本导过同一份账单，新账本照样能导进来', () async {
      final BillDoc doc = BillDoc(
        rows: <BillRow>[
          BillRow(
            time: DateTime(2026, 11, 13, 7, 58),
            tradeType: '商户消费',
            peer: '莲洁超市',
            goods: '/',
            direction: BillDirection.expense,
            amountCents: 360,
            payMethod: '零钱',
            status: '支付成功',
            tradeNo: 'B1',
            merchantNo: '/',
            remark: '/',
            rowIndex: 19,
          ),
        ],
      );
      final LedgerStore s = LedgerStore.instance;
      final BillPlan first = BillImporter.plan(doc, s);
      await BillImporter.apply(first, s);
      expect(s.allEntries.length, 1);

      final LedgerBook book = await s.addBook('测试本');
      await s.setActiveBook(book.id);
      final BillPlan second = BillImporter.plan(doc, s);
      expect(second.drafts.length, 1, reason: '新账本里还没有这笔，不该按别的账本的单号跳过');
      expect(second.existing, isEmpty);
      final BillApplyResult r = await BillImporter.apply(second, s);
      expect(r.inserted, 1);
      expect(s.allEntries.where((LedgerEntry e) => e.bookId == book.id).length, 1);

      // 同一账本再导一次才跳过
      final BillPlan third = BillImporter.plan(doc, s);
      expect(third.drafts, isEmpty);
      expect(third.existing.length, 1);
    });
  });

  group('真实账单（桌面那份，存在才跑）', () {
    final String path = r'C:\Users\zjf08\Desktop\微信支付账单流水文件(20260101-20261113)_20261113183242.xlsx';
    test('531 笔、四项汇总一致、对账通过', () async {
      if (!File(path).existsSync()) {
        return;
      }
      final BillDoc doc = BillParser.parseXlsx(File(path).readAsBytesSync(), fileName: 'wechat.xlsx');
      expect(doc.rows.length, 531);
      expect(doc.declared?.incomeCents, 523399);
      expect(doc.declared?.expenseCents, 643076);
      expect(doc.declared?.neutralCents, 218907);
      expect(doc.actual.incomeCents, 523399);
      expect(doc.actual.expenseCents, 643076);
      expect(doc.actual.neutralCents, 218907);

      final BillPlan plan = BillImporter.plan(doc, LedgerStore.instance);
      expect(plan.reconciled, true);
      expect(plan.drafts.length, 531);
      expect(plan.refundPairs, 11);
      expect(plan.countOf(EntryType.expense), 389);
      expect(plan.countOf(EntryType.income), 121);
      expect(plan.countOf(EntryType.transfer), 21);
      expect(plan.centsOf(EntryType.expense), 643076);
      expect(plan.centsOf(EntryType.income), 523399);
      expect(plan.centsOf(EntryType.transfer), 218907);
    });
  });
}
