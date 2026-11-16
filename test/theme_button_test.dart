import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/widgets/theme_button.dart';

void main() {
  Widget app(ThemeButton button, Brightness brightness) {
    return MaterialApp(
      theme: buildAppTheme(
        brightness == Brightness.dark ? AppPalette.dark : AppPalette.light,
        brightness,
      ),
      home: Scaffold(body: Center(child: button)),
    );
  }

  testWidgets('深色主题是黑底太阳，浅色主题是白底月亮', (WidgetTester tester) async {
    await tester.pumpWidget(
      app(ThemeButton(dark: true, progress: 1, onTap: () {}), Brightness.dark),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('theme-icon-sun')), findsOneWidget);
    expect(find.byKey(const Key('theme-icon-moon')), findsNothing);
    final DecoratedBox box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(const Key('theme-button-disc')),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      (box.decoration as BoxDecoration).color,
      ToggleColors.buttonDarkTheme,
    );

    await tester.pumpWidget(
      app(
        ThemeButton(dark: false, progress: 0, onTap: () {}),
        Brightness.light,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('theme-icon-moon')), findsOneWidget);
    expect(find.byKey(const Key('theme-icon-sun')), findsNothing);
    final DecoratedBox lightBox = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(const Key('theme-button-disc')),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      (lightBox.decoration as BoxDecoration).color,
      ToggleColors.buttonLightTheme,
    );
  });

  testWidgets('可见圆缩到 30，热区仍是 44', (WidgetTester tester) async {
    await tester.pumpWidget(
      app(
        ThemeButton(dark: false, progress: 0, onTap: () {}),
        Brightness.light,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const Key('theme-button-disc'))),
      const Size(30, 30),
    );
    expect(tester.getSize(find.byType(ThemeButton)), const Size(44, 44));
  });
}
