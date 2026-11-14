import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/circle_reveal.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/theme_button.dart';

/// 换肤节奏：扩散 900ms、图标旋转 900ms 且各走各的曲线，
/// 两者由同一个控制器驱动，所以同一帧起跑、同一帧收尾；主题只在铺满那一帧提交。
void main() {
  testWidgets('图标与扩散同帧起跑，900ms 转满 180°，主题最后才提交', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    expect(RevealSpec.duration, const Duration(milliseconds: 900));

    CircleRevealClipper? clipperNow() {
      for (final w in tester.widgetList<ClipPath>(find.byType(ClipPath))) {
        final c = w.clipper;
        if (c is CircleRevealClipper) {
          return c;
        }
      }
      return null;
    }

    double rotorDeg() {
      final t = tester.widget<Transform>(find.byKey(const Key('theme-icon-rotor')));
      final storage = t.transform.storage;
      return math.atan2(storage[1], storage[0]) * 180 / math.pi;
    }

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();

    // 20ms：扩散半径已经长出来，图标也已经开始转（不是等铺满才转）
    await tester.pump(const Duration(milliseconds: 20));
    expect(clipperNow()?.radius, greaterThan(0));
    expect(rotorDeg(), greaterThan(0));

    // 400ms：还在扩散，主题未提交
    await tester.pump(const Duration(milliseconds: 380));
    expect(Theme.of(tester.element(find.byType(ThemeButton))).brightness, Brightness.light);
    expect(clipperNow(), isNotNull);

    // 880ms：仍差一点，主题还没提交
    await tester.pump(const Duration(milliseconds: 480));
    expect(Theme.of(tester.element(find.byType(ThemeButton))).brightness, Brightness.light);
    expect(clipperNow(), isNotNull);

    // 900ms：转满 180°，主题提交
    await tester.pump(const Duration(milliseconds: 40));
    expect(rotorDeg(), closeTo(180, 1));
    expect(Theme.of(tester.element(find.text('寻烬工具箱'))).brightness, Brightness.dark);

    await tester.pumpAndSettle();
    expect(clipperNow(), isNull, reason: '铺满后上层应撤掉');
    expect(rotorDeg(), closeTo(180, 0.5));
    expect(tester.takeException(), isNull);
  });
}
