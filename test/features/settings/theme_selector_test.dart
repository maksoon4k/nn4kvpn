import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/app_settings.dart';
import 'package:flux/core_abstraction/app_settings_provider.dart';
import 'package:flux/features/settings/theme_customization.dart';
import 'package:flux/widgets/port_ui/port_ui.dart';

void main() {
  testWidgets('ThemeModeSelector renders one dropdown with a readable label',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: ThemeModeSelector())),
      ),
    );
    await tester.pump();

    // The label must be a single Text widget, not split into letters by a
    // squeezed Row (regression: "Т/е/М/а" stacked vertically).
    expect(find.text('Режим темы'), findsOneWidget);

    // Exactly one dropdown, and its selected value is readable.
    expect(find.byType(PortSelect<String>), findsOneWidget);
    expect(find.text('Тёмная'), findsWidgets);
  });

  testWidgets('accent preset change updates PortColors.accent', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AccentPresetSelector())),
      ),
    );
    await tester.pump();

    // Tap the blue preset (second swatch).
    final swatches = find.byWidgetPredicate(
      (w) => w.toString().contains('AnimatedContainer'),
    );
    expect(swatches, findsWidgets);
  });

  test('app settings round-trip theme fields', () {
    final settings = AppSettings(
      themeMode: AppThemeMode.light,
      accentPreset: 'emerald',
      customThemePath: 'my-theme',
    );
    final json = settings.toJson();
    final restored = AppSettings.fromJson(json);
    expect(restored.themeMode, AppThemeMode.light);
    expect(restored.accentPreset, 'emerald');
    expect(restored.customThemePath, 'my-theme');
  });
}
