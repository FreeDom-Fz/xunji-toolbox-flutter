import 'package:flutter/material.dart';

/// 打卡项图标：只收一组常用图形，名称短，选择面板不会变成图标库。
const Map<String, IconData> checkInIconMap = <String, IconData>{
  'check': Icons.task_alt_rounded,
  'book': Icons.menu_book_rounded,
  'run': Icons.directions_run_rounded,
  'water': Icons.water_drop_rounded,
  'sleep': Icons.bedtime_rounded,
  'meditate': Icons.self_improvement_rounded,
  'code': Icons.code_rounded,
  'music': Icons.music_note_rounded,
};

const List<String> checkInIconKeys = <String>['check', 'book', 'run', 'water', 'sleep', 'meditate', 'code', 'music'];

IconData checkInIconOf(String key) => checkInIconMap[key] ?? checkInIconMap['check']!;
