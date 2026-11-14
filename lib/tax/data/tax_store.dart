import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一条历史计算记录
class TaxRecord {
  TaxRecord({
    required this.id,
    required this.calcId,
    required this.calcName,
    required this.values,
    required this.headline,
    required this.headlineText,
    required this.summary,
    required this.createdAt,
    this.ledger = '默认账本',
    this.note = '',
  });

  final String id;
  final String calcId;
  final String calcName;

  /// 当时的输入参数，用于「一键回填」
  final Map<String, double> values;

  /// 结果标题，如「净利润」
  final String headline;
  final String headlineText;
  final String summary;
  final DateTime createdAt;
  final String ledger;
  final String note;

  TaxRecord copyWith({String? ledger, String? note}) => TaxRecord(
    id: id,
    calcId: calcId,
    calcName: calcName,
    values: values,
    headline: headline,
    headlineText: headlineText,
    summary: summary,
    createdAt: createdAt,
    ledger: ledger ?? this.ledger,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'calcId': calcId,
    'calcName': calcName,
    'values': values,
    'headline': headline,
    'headlineText': headlineText,
    'summary': summary,
    'createdAt': createdAt.toIso8601String(),
    'ledger': ledger,
    'note': note,
  };

  static TaxRecord? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? calcId = raw['calcId'];
    if (id is! String || calcId is! String) return null;
    final Map<String, double> values = {};
    final Object? v = raw['values'];
    if (v is Map) {
      v.forEach((Object? k, Object? val) {
        if (k is String && val is num) values[k] = val.toDouble();
      });
    }
    final DateTime createdAt = DateTime.tryParse(raw['createdAt']?.toString() ?? '') ?? DateTime.now();
    return TaxRecord(
      id: id,
      calcId: calcId,
      calcName: raw['calcName']?.toString() ?? '',
      values: values,
      headline: raw['headline']?.toString() ?? '',
      headlineText: raw['headlineText']?.toString() ?? '',
      summary: raw['summary']?.toString() ?? '',
      createdAt: createdAt,
      ledger: raw['ledger']?.toString() ?? '默认账本',
      note: raw['note']?.toString() ?? '',
    );
  }
}

/// 本地存储：历史记录、收藏的计算器、账本、免责已读
class TaxStore {
  TaxStore._();

  static final TaxStore instance = TaxStore._();

  static const String _kRecords = 'tax_records_v1';
  static const String _kFavCalc = 'tax_favorite_calcs_v1';
  static const String _kLedgers = 'tax_ledgers_v1';
  static const String _kDisclaimer = 'tax_disclaimer_ok_v1';
  static const int _maxRecords = 300;

  final ValueNotifier<List<TaxRecord>> records = ValueNotifier<List<TaxRecord>>([]);
  final ValueNotifier<List<String>> favoriteCalcs = ValueNotifier<List<String>>([]);
  final ValueNotifier<List<String>> ledgers = ValueNotifier<List<String>>(['默认账本']);
  final ValueNotifier<bool> disclaimerOk = ValueNotifier<bool>(false);

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();

    disclaimerOk.value = prefs.getBool(_kDisclaimer) ?? false;

    final String rawRecords = prefs.getString(_kRecords) ?? '';
    if (rawRecords.isNotEmpty) {
      final List<TaxRecord> list = [];
      try {
        final Object? decoded = jsonDecode(rawRecords);
        if (decoded is List) {
          for (final Object? item in decoded) {
            final TaxRecord? r = TaxRecord.fromJson(item);
            if (r != null) list.add(r);
          }
        }
      } catch (_) {
        // 记录损坏时丢弃，不让历史拖垮启动
      }
      list.sort((TaxRecord a, TaxRecord b) => b.createdAt.compareTo(a.createdAt));
      records.value = list;
    }

    favoriteCalcs.value = prefs.getStringList(_kFavCalc) ?? <String>[];

    final List<String>? savedLedgers = prefs.getStringList(_kLedgers);
    if (savedLedgers != null && savedLedgers.isNotEmpty) {
      ledgers.value = savedLedgers;
    }
  }

  /// 全量恢复后重新读盘
  Future<void> reload() async {
    _loaded = false;
    records.value = const <TaxRecord>[];
    favoriteCalcs.value = const <String>[];
    ledgers.value = const <String>['默认账本'];
    disclaimerOk.value = false;
    await load();
  }

  Future<void> markDisclaimerOk() async {
    disclaimerOk.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDisclaimer, true);
  }

  Future<void> toggleFavoriteCalc(String calcId) async {
    final List<String> next = List<String>.from(favoriteCalcs.value);
    if (next.contains(calcId)) {
      next.remove(calcId);
    } else {
      next.add(calcId);
    }
    favoriteCalcs.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavCalc, next);
  }

  Future<void> addLedger(String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty || ledgers.value.contains(trimmed)) return;
    final List<String> next = List<String>.from(ledgers.value)..add(trimmed);
    ledgers.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kLedgers, next);
  }

  Future<void> addRecord(TaxRecord record) async {
    final List<TaxRecord> next = List<TaxRecord>.from(records.value)..insert(0, record);
    while (next.length > _maxRecords) {
      next.removeLast();
    }
    records.value = next;
    await _persistRecords(next);
  }

  Future<void> updateRecord(String id, {String? ledger, String? note}) async {
    final List<TaxRecord> next = [
      for (final TaxRecord r in records.value)
        if (r.id == id) r.copyWith(ledger: ledger, note: note) else r,
    ];
    records.value = next;
    await _persistRecords(next);
  }

  Future<void> deleteRecord(String id) async {
    final List<TaxRecord> next = records.value.where((TaxRecord r) => r.id != id).toList(growable: false);
    records.value = next;
    await _persistRecords(next);
  }

  Future<void> clearRecords() async {
    records.value = const [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecords);
  }

  Future<void> _persistRecords(List<TaxRecord> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRecords, jsonEncode([for (final TaxRecord r in list) r.toJson()]));
  }
}
