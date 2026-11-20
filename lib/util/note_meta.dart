/// 便签页用的小工具：上次编辑时间、字数、正文里的链接识别。
library;

/// 红米笔记那种时间样式：`11月12日 上午10:09`
String formatNoteTime(int millis) {
  final t = DateTime.fromMillisecondsSinceEpoch(millis);
  final am = t.hour < 12;
  var hour = t.hour % 12;
  if (hour == 0) {
    hour = 12;
  }
  final minute = t.minute.toString().padLeft(2, '0');
  return '${t.month}月${t.day}日 ${am ? '上午' : '下午'}$hour:$minute';
}

/// 英文态的时间样式：`Nov 12, 10:09 AM`
String formatNoteTimeEn(int millis) {
  final t = DateTime.fromMillisecondsSinceEpoch(millis);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final am = t.hour < 12;
  var hour = t.hour % 12;
  if (hour == 0) {
    hour = 12;
  }
  final minute = t.minute.toString().padLeft(2, '0');
  return '${months[t.month - 1]} ${t.day}, $hour:$minute ${am ? 'AM' : 'PM'}';
}

/// 字数：不算空白字符，换行和空格都不计
int countNoteChars(String text) {
  var count = 0;
  for (final rune in text.runes) {
    if (rune == 0x20 || rune == 0x0A || rune == 0x0D || rune == 0x09) {
      continue;
    }
    count++;
  }
  return count;
}

// 只认 URL 里合法的 ASCII 字符，遇到中文、全角括号、空白就截断，
// 这样「https://www.uotan.cn(关于root)」只取到前面的域名部分
final RegExp _urlPattern = RegExp(r'''https?://[A-Za-z0-9\-._~:/?#@!$&'*+,;=%\[\]]+''', caseSensitive: false);
const String _trailingMarks = '.,;:!?)]}>「」『』“”"';

/// 取光标/点击位置所在的那个网址；不在任何网址上返回 null
String? urlAt(String text, int offset) {
  for (final match in _urlPattern.allMatches(text)) {
    if (offset >= match.start && offset <= match.end) {
      return _trimTrailing(match.group(0)!);
    }
  }
  return null;
}

String _trimTrailing(String raw) {
  var url = raw;
  while (url.isNotEmpty && _trailingMarks.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// 选区（start..end）落在哪个网址上；没碰到网址返回 null。
/// 用在选区菜单的「打开链接」上：用户手动选中一段带网址的文字，才给这个入口。
String? urlInRange(String text, int start, int end) {
  final from = start < end ? start : end;
  final to = start < end ? end : start;
  for (final match in _urlPattern.allMatches(text)) {
    if (match.end <= from || match.start >= to) {
      continue;
    }
    return _trimTrailing(match.group(0)!);
  }
  return null;
}
