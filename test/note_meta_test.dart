import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/util/note_meta.dart';

void main() {
  test('选区内碰到网址才算，整段不碰网址就不给「打开链接」', () {
    const text = 'a https://x.cn?p=1 其它';
    expect(urlInRange(text, 2, 8), 'https://x.cn?p=1');
    expect(urlInRange(text, 10, 12), 'https://x.cn?p=1');
    expect(urlInRange(text, 0, 1), isNull);
    expect(urlInRange(text, 20, 22), isNull);
    // 选区从左往右拖和从右往左拖一样
    expect(urlInRange(text, 8, 2), 'https://x.cn?p=1');
  });

  test('网址后面紧跟的括号/句号会被剥掉', () {
    const text = 'https://www.uotan.cn(关于root)';
    expect(urlInRange(text, 0, text.length), 'https://www.uotan.cn');
  });
}
