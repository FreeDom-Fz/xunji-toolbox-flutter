/// 金额输入框里的四则运算解析
///
/// 需求很明确：在金额栏直接敲 `29.9+15.5` 就出 `45.40`，不用切系统计算器。
/// 只支持 + - × ÷ 与括号外的一元负号，不做函数；结果是分（int），保留两位。
class AmountExpr {
  /// 把表达式算成分；非法或除零返回 null
  static int? centsOf(String expr) {
    final double? v = evaluate(expr);
    if (v == null) return null;
    if (v.isNaN || v.isInfinite) return null;
    if (v.abs() > 99999999) return null;
    return (v * 100).round();
  }

  /// 计算表达式（元）
  static double? evaluate(String expr) {
    final List<Object> tokens = _tokenize(expr);
    if (tokens.isEmpty) return null;
    final List<Object> flat = <Object>[];
    for (int i = 0; i < tokens.length; i++) {
      final Object t = tokens[i];
      if (t is double) {
        flat.add(t);
      } else {
        // 开头或运算符后面的负号，视作负数
        final bool unary = (i == 0 || tokens[i - 1] is String) && t == '-';
        if (unary) {
          if (i + 1 >= tokens.length || tokens[i + 1] is! double) return null;
          flat.add(-(tokens[i + 1] as double));
          i++;
        } else {
          flat.add(t);
        }
      }
    }
    if (flat.isEmpty || flat.first is String || flat.last is String) return null;

    // 先乘除
    final List<Object> pass1 = <Object>[];
    for (int i = 0; i < flat.length; i++) {
      final Object t = flat[i];
      if (t == '*' || t == '/') {
        if (pass1.isEmpty || i + 1 >= flat.length) return null;
        final double left = pass1.removeLast() as double;
        final double right = flat[i + 1] as double;
        if (t == '/' && right == 0) return null;
        pass1.add(t == '*' ? left * right : left / right);
        i++;
      } else {
        pass1.add(t);
      }
    }
    // 再加减
    double acc = pass1.first as double;
    for (int i = 1; i < pass1.length; i += 2) {
      if (i + 1 >= pass1.length) return null;
      final double v = pass1[i + 1] as double;
      final Object op = pass1[i];
      if (op == '+') {
        acc += v;
      } else if (op == '-') {
        acc -= v;
      } else {
        return null;
      }
    }
    return acc;
  }

  /// 是否以运算符结尾（用于键盘连续输入 `12+` 这种状态）
  static bool endsWithOperator(String expr) {
    final String t = expr.trimRight();
    if (t.isEmpty) return false;
    return t.endsWith('+') ||
        t.endsWith('-') ||
        t.endsWith('*') ||
        t.endsWith('/') ||
        t.endsWith('×') ||
        t.endsWith('÷');
  }

  /// 展示用：最多两位小数，去掉多余的 0
  static String display(int cents) {
    final bool neg = cents < 0;
    final int abs = cents.abs();
    final int yuan = abs ~/ 100;
    final int fen = abs % 100;
    if (fen == 0) return '${neg ? '-' : ''}$yuan';
    if (fen % 10 == 0) return '${neg ? '-' : ''}$yuan.${fen ~/ 10}';
    return '${neg ? '-' : ''}$yuan.${fen.toString().padLeft(2, '0')}';
  }

  static List<Object> _tokenize(String expr) {
    final String s = expr.replaceAll('×', '*').replaceAll('÷', '/').replaceAll('，', '').replaceAll(',', '');
    final List<Object> out = <Object>[];
    final StringBuffer num = StringBuffer();
    bool dotSeen = false;

    void flush() {
      if (num.isEmpty) return;
      final double? v = double.tryParse(num.toString());
      if (v != null) out.add(v);
      num.clear();
      dotSeen = false;
    }

    for (int i = 0; i < s.length; i++) {
      final String ch = s[i];
      if (ch == '+' || ch == '-' || ch == '*' || ch == '/') {
        // 运算符前的减号可能属于负数（如 12*-3），这里只把一元负号留给上层处理
        flush();
        out.add(ch);
      } else if (ch == '.') {
        if (dotSeen) return <Object>[];
        dotSeen = true;
        num.write(ch);
      } else if (RegExp(r'[0-9]').hasMatch(ch)) {
        num.write(ch);
      } else if (ch == ' ') {
        continue;
      } else {
        return <Object>[];
      }
    }
    flush();
    return out;
  }
}
