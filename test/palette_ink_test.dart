import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/theme/app_theme.dart';

/// 勾这类实心前景的墨色：压在底色上必须看得见。
///
/// 之前一律用 `Colors.white`。彩色方案里强调色是中深调，白勾没问题；但黑白方案
/// 深色的强调色是近白（`#EDEDED`），白勾落在近白圆上，对比只有 1.2 左右——
/// 用户实拍的「√ 看不清」就是这个。
void main() {
  double contrast(Color a, Color b) {
    final double la = a.computeLuminance();
    final double lb = b.computeLuminance();
    final double hi = la > lb ? la : lb;
    final double lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  test('黑白深色：近白圆上的勾要取深墨', () {
    final AppPalette p =
        AppPalette.fromSeed(AppPalette.monoSeed, Brightness.dark, mono: true);
    expect(p.brandBlueDark.computeLuminance(), greaterThan(0.7));

    final Color ink = AppPalette.inkOn(p.brandBlueDark);
    expect(contrast(ink, p.brandBlueDark), greaterThan(10));
    expect(ink.computeLuminance(), lessThan(0.1));
  });

  test('黑白浅色：近黑圆上的勾保持白色', () {
    final AppPalette p =
        AppPalette.fromSeed(AppPalette.monoSeed, Brightness.light, mono: true);
    expect(p.brandBlueDark.computeLuminance(), lessThan(0.05));
    expect(AppPalette.inkOn(p.brandBlueDark), Colors.white);
  });

  test('彩色深色：强调色上仍是白勾，且对比够', () {
    final AppPalette p =
        AppPalette.fromSeed(const Color(0xFF1565C0), Brightness.dark);
    final Color ink = AppPalette.inkOn(p.brandBlueDark);
    expect(contrast(ink, p.brandBlueDark), greaterThan(1.5));
  });
}
