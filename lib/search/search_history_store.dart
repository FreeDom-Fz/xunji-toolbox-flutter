import 'package:shared_preferences/shared_preferences.dart';

/// 搜索历史：只保存用户真正提交过或点开过结果的短词。
///
/// 搜索是即时匹配的，每敲一个字都记录会把历史变成输入法日志，所以历史只在
/// 按下键盘「搜索」、点开一条结果时写入；空态按最近优先展示。
class SearchHistoryStore {
  SearchHistoryStore._();

  static const String _prefKey = 'search_history_v1';
  static const int maxItems = 8;

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList(_prefKey) ?? const <String>[];
    return values
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .take(maxItems)
        .toList(growable: false);
  }

  /// 写一条历史并返回最新列表；同一个词再次搜索会提到最前，不重复。
  static Future<List<String>> add(String query) async {
    final String value = query.trim();
    if (value.isEmpty) return load();

    final prefs = await SharedPreferences.getInstance();
    final List<String> current = prefs.getStringList(_prefKey) ?? <String>[];
    final List<String> next = <String>[
      value,
      ...current.where((String e) => e.trim() != value),
    ].take(maxItems).toList(growable: false);
    await prefs.setStringList(_prefKey, next);
    return next;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }
}
