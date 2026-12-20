import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/app_title_bar.dart';
import 'package:flux/core_abstraction/app_settings.dart';
import 'package:flux/core_abstraction/app_settings_provider.dart';
import 'package:flux/features/servers/server_icon.dart';

void main() {
  testWidgets('window style changes title bar border and buttons', (
    tester,
  ) async {
    for (final style in WindowStyle.values) {
      final container = ProviderContainer(
        overrides: [
          appSettingsProvider.overrideWith(
            () => _PresetSettings(AppSettings(windowStyle: style)),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: AppTitleBar(
                key: ValueKey(style),
                settingsOpen: false,
                onToggleSettings: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final bars = tester.widgetList<Container>(
        find.byWidgetPredicate(
          (w) => w is Container && w.decoration is BoxDecoration,
        ),
      );
      final bar = bars.firstWhere(
        (c) => (c.decoration! as BoxDecoration).border != null,
      );
      final decoration = bar.decoration! as BoxDecoration;
      final borderRadius = decoration.borderRadius as BorderRadius?;
      final topLeft = borderRadius?.topLeft.x ?? 0.0;
      switch (style) {
        case WindowStyle.iphone:
          expect(topLeft, 12.0, reason: 'iPhone must have rounded border');
          expect(find.bySemanticsLabel('Закрыть'), findsOneWidget);
          expect(find.bySemanticsLabel('Свернуть'), findsOneWidget);
          expect(find.bySemanticsLabel('Развернуть'), findsOneWidget);
        case WindowStyle.compact:
          expect(topLeft, 6.0);
        case WindowStyle.tablet:
          expect(topLeft, 8.0);
        case WindowStyle.custom:
          expect(topLeft, 4.0);
        default:
          expect(topLeft, 0.0);
      }
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('icon style changes the ServerIcon bubble shape', (tester) async {
    final radii = <double>{};
    for (final style in IconStyle.values) {
      ServerIconStyle.current = style;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ServerIcon(key: ValueKey(style), icon: '🌐'),
          ),
        ),
      );
      await tester.pump();

      final containers = find.byKey(const ValueKey('server-icon-bubble'));
      for (final element in containers.evaluate()) {
        final c = element.widget as Container;
        final decoration = c.decoration;
        if (decoration is! BoxDecoration) continue;
        final radius = decoration.borderRadius as BorderRadius?;
        radii.add(radius?.topLeft.x ?? -1.0);
      }
    }
    // system/custom — круг (13), material/cupertino/fluent — разные радиусы.
    expect(radii.length >= 3, isTrue, reason: 'styles must look different');
    ServerIconStyle.current = IconStyle.system;
  });
}

class _PresetSettings extends AppSettingsController {
  _PresetSettings(this._initial);
  final AppSettings _initial;
  @override
  AppSettings build() => _initial;
}
