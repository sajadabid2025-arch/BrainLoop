import 'package:brainloop/core/design/theme.dart';
import 'package:brainloop/core/localization/strings.dart';
import 'package:brainloop/shared/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initial locales have correct layout direction', () {
    for (final code in ['fa', 'ps', 'ar', 'ur'])
      expect(directionFor(code), TextDirection.rtl);
    for (final code in ['en', 'es', 'ja'])
      expect(directionFor(code), TextDirection.ltr);
    expect(languageNames.length, greaterThanOrEqualTo(21));
  });

  testWidgets('JSON assets, placeholders and English fallback', (tester) async {
    await loadLanguage('en');
    await loadLanguage('fa');
    expect(tr('fa', 'home.welcome', {'name': 'نوا'}), contains('نوا'));
    expect(tr('fa', 'games.filter.memory'), 'حافظه');
    expect(tr('fa', 'rewards.ad_diamonds'), isNotEmpty);
    expect(tr('es', 'home.welcome', {'name': 'Alex'}), contains('Alex'));
    expect(tr('fa', 'unknown.test.key'), 'unknown.test.key');
  });

  testWidgets('card and currency stay readable on compact and desktop widths', (
    tester,
  ) async {
    for (final width in [375.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: brainTheme('theme_0', 'light', false),
          home: const Scaffold(
            body: Center(
              child: BrainCard(child: CurrencyChip(value: 250, diamond: false)),
            ),
          ),
        ),
      );
      expect(find.text('250'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
