import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/app_settings.dart';
import 'package:flux/features/settings/theme_customization.dart';

void main() {
  test('theme storage rejects names outside its filename contract', () async {
    for (final name in [
      'bad/name',
      r'bad\name',
      'disk:name',
      'CON',
      'NUL.dark',
      '.hidden',
    ]) {
      await expectLater(
        ThemeTokensStorage.saveTheme(
          CustomThemeTokens(name: name, tokens: const {}),
        ),
        throwsFormatException,
      );
      await expectLater(
        ThemeTokensStorage.deleteTheme(name),
        throwsFormatException,
      );
    }
  });

  test('the selected custom theme can be explicitly cleared', () {
    final settings = AppSettings(customThemePath: 'Моя тема');
    expect(settings.copyWith().customThemePath, 'Моя тема');
    expect(
      settings.copyWith(clearCustomThemePath: true).customThemePath,
      isNull,
    );
  });
}
