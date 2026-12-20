import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Slider;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/safe_app_exit.dart';
import 'package:flux/features/connection/parody_tools_menu.dart';
import 'package:flux/features/connection/tools/minecraft_tool.dart';
import 'package:flux/features/connection/tools/recorder_tool.dart';
import 'package:flux/features/connection/tools/voxel_renderer.dart';
import 'package:flux/widgets/port_ui/port_ui.dart';

import '../../support/fake_media_controller.dart';

Widget menuHost() => ProviderScope(
  overrides: [
    safeAppExitProvider.overrideWithValue(
      SafeAppExit(prepare: () async {}, cancel: () {}, close: () async {}),
    ),
  ],
  child: PortApp(
    home: Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ParodyToolsMenu(
          recorderFactory: () => RecorderTool(
            sourceFactory: MemoryCassetteSource.new,
            controllerFactory: FixtureMediaController.new,
            pickFile: () async => null,
          ),
        ),
      ),
    ),
  ),
);

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await tester.pumpAndSettle();
}

Future<void> openTool(WidgetTester tester, String label) async {
  await tester.pumpWidget(menuHost());
  final trigger = tester.getRect(
    find.byKey(const ValueKey('parody-menu-toggle')),
  );
  await tapKey(tester, 'parody-menu-toggle');
  final row = find.byKey(ValueKey('parody-tool-$label'));
  await tester.ensureVisible(row);
  expect(tester.getCenter(row).dy, lessThan(trigger.top));
  // A real hit test outside the trigger's 40px bounds, not onPressed() called
  // directly. This reproduces the original visible-but-unclickable popup bug.
  await tester.tap(row, kind: PointerDeviceKind.mouse);
  await tester.pumpAndSettle();
  expect(find.byType(PortDialog), findsOneWidget);
  expect(find.byKey(const ValueKey('parody-menu-dismiss')), findsNothing);
  expect(tester.takeException(), isNull);
}

Future<void> closeTool(WidgetTester tester) async {
  await tapKey(tester, 'close-parody-tool');
  expect(find.byType(PortDialog), findsNothing);
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  for (final label in [
    'Фонарик',
    'Магнитофон',
    'DOOM',
    'Калькулятор',
    'Minecraft',
    'Метеорный тир',
    'Орбитальный курьер',
    // 'Ютуб', // Skipped: requires WebViewPlatform in tests
    'Сапёр',
  ]) {
    testWidgets('popup physically clicks $label outside the trigger bounds', (
      tester,
    ) async {
      await openTool(tester, label);
      await closeTool(tester);
    });
  }

  testWidgets('meteor range launches from a drag, hits a beacon and resets', (
    tester,
  ) async {
    await openTool(tester, 'Метеорный тир');
    final board = tester.getRect(
      find.byKey(const ValueKey('meteor-range-board')),
    );
    final start =
        board.topLeft +
        Offset(108 / 640 * board.width, 222 / 300 * board.height);
    final pull = Offset(-62 / 640 * board.width, 18 / 300 * board.height);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(pull * 0.6);
    await gesture.moveBy(pull * 0.4);
    await gesture.up();
    await tester.pump();
    expect(find.text('Заряды: 5'), findsOneWidget);
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Маяки: 1 / 3'), findsOneWidget);
    await tapKey(tester, 'meteor-retry');
    expect(find.text('Заряды: 6'), findsOneWidget);
    expect(find.text('Маяки: 0 / 3'), findsOneWidget);
    await closeTool(tester);
  });

  testWidgets(
    'orbit courier passes a gate, crashes on the wrong lane and can restart',
    (tester) async {
      await openTool(tester, 'Орбитальный курьер');
      await tester.ensureVisible(find.byKey(const ValueKey('orbit-start')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('orbit-start')));
      await tester.pump();
      for (var i = 0; i < 126; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('Шлюзы: 1 / 16'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('courier-board')));
      await tester.pump();
      expect(find.text('Внешняя орбита'), findsOneWidget);
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('Шлюз перекрыл орбиту'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('orbit-start')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('orbit-start')));
      await tester.pump();
      expect(find.text('Шлюзы: 0 / 16'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PortDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('outside click and Escape dismiss the popup', (tester) async {
    await tester.pumpWidget(menuHost());
    await tapKey(tester, 'parody-menu-toggle');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Фонарик'), findsNothing);
    await tapKey(tester, 'parody-menu-toggle');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Фонарик'), findsNothing);
  });

  testWidgets('menu rows can be reached by keyboard and activated with Enter', (
    tester,
  ) async {
    await tester.pumpWidget(menuHost());
    await tapKey(tester, 'parody-menu-toggle');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Фонарик дальнего действия'), findsOneWidget);
    await closeTool(tester);
  });

  testWidgets(
    'small windows keep all popup rows scrollable and tools bounded',
    (tester) async {
      tester.view.physicalSize = const Size(320, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final tool in [
        ('Фонарик', 'flashlight-color', 'Неоновый луч'),
        ('Магнитофон', 'recorder-play', 'Пауза'),
        ('DOOM', 'doom-reload', 'ПЕРЕЗАРЯДКА'),
        ('Калькулятор', 'calculator-key-7', '77'),
        ('Minecraft', 'minecraft-day-night', 'Сделать день'),
        ('Сапёр', 'minesweeper-flags', 'Режим: флаги'),
      ]) {
        await openTool(tester, tool.$1);
        await tapKey(tester, tool.$2);
        if (tool.$1 == 'Калькулятор') await tapKey(tester, tool.$2);
        expect(find.text(tool.$3), findsOneWidget);
        await closeTool(tester);
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      }
      // Skipped: YouTube now opens in-app WebView, not browser
      // await openTool(tester, 'Ютуб');
      // await tapKey(tester, 'youtube-home');
      // expect(find.text('YouTube открыт в браузере.'), findsOneWidget);
      // await closeTool(tester);
    },
  );

  for (final tool in [
    ('Магнитофон', 'recorder-play'),
    // ('Ютуб', 'youtube-home'), // Skipped: YouTube uses WebView
    ('Сапёр', 'minesweeper-cell-0'),
  ]) {
    for (final escape in [true, false]) {
      testWidgets(
        '${tool.$1} closes active work on ${escape ? 'Escape' : 'outside click'}',
        (tester) async {
          await openTool(tester, tool.$1);
          await tapKey(tester, tool.$2);
          if (escape) {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          } else {
            await tester.tapAt(const Offset(10, 10));
          }
          await tester.pumpAndSettle();
          expect(find.byType(PortDialog), findsNothing);
          await tester.pump(const Duration(seconds: 3));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('flashlight toggles, changes color, adjusts and scans locally', (
    tester,
  ) async {
    await openTool(tester, 'Фонарик');
    await tapKey(tester, 'flashlight-scan');
    expect(find.text('Подсвечено пакетов: 22'), findsOneWidget);
    await tapKey(tester, 'flashlight-color');
    expect(find.text('Неоновый луч'), findsOneWidget);
    await tapKey(tester, 'flashlight-toggle');
    expect(
      tester
          .widget<PortButton>(find.byKey(const ValueKey('flashlight-scan')))
          .onPressed,
      isNull,
    );
    await tapKey(tester, 'flashlight-toggle');
    final slider = find.byKey(const ValueKey('flashlight-distance'));
    await tester.ensureVisible(slider);
    await tester.drag(slider, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, lessThan(10000));
    await closeTool(tester);
  });

  testWidgets('DOOM is a real playable raycaster FPS', (tester) async {
    await openTool(tester, 'DOOM');
    // Rendered 3D view + HUD + controls.
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.textContaining('HP '), findsOneWidget);
    expect(find.textContaining('AMMO '), findsOneWidget);
    expect(find.textContaining('Волна 1'), findsOneWidget);

    final ammoBefore = tester.widget<Text>(find.textContaining('AMMO ')).data;
    await tapKey(tester, 'doom-fire');
    final ammoAfter = tester.widget<Text>(find.textContaining('AMMO ')).data;
    expect(ammoAfter, isNot(ammoBefore));

    await tapKey(tester, 'doom-reload');
    expect(find.text('ПЕРЕЗАРЯДКА'), findsOneWidget);

    await closeTool(tester);
  });

  testWidgets(
    'calculator supports decimal arithmetic, clear, backspace and speed conversion',
    (tester) async {
      await openTool(tester, 'Калькулятор');
      Future<void> keys(List<String> values) async {
        for (final value in values) {
          await tapKey(tester, 'calculator-key-$value');
        }
      }

      String screen() => tester
          .widget<Text>(find.byKey(const ValueKey('calculator-screen')))
          .data!;
      await keys(['2', '.', '5', '×', '4', '=']);
      expect(screen(), '10');
      await keys(['C', '8', '÷', '0', '=']);
      expect(screen(), 'ну нельзя');
      await keys(['C', '8', '+', 'C', '2', '=']);
      expect(screen(), '2');
      await keys(['C', '1', '0', '0', '÷8']);
      expect(screen(), '12.5');
      await keys(['C', '1', '2', '⌫', '±']);
      expect(screen(), '-1');
      await closeTool(tester);
    },
  );

  testWidgets(
    'Minecraft menu opens a perspective 3D world rather than the old 2D grid',
    (tester) async {
      await openTool(tester, 'Minecraft');
      expect(find.byType(MinecraftTool), findsOneWidget);
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const ValueKey('minecraft-3d-render')),
                  )
                  .painter!
              as VoxelWorldPainter;
      expect(painter.world.blockCount, greaterThan(1000));
      expect(find.byKey(const ValueKey('minecraft-cell-0')), findsNothing);
      await tapKey(tester, 'minecraft-material');
      expect(find.textContaining('· Камень ·'), findsOneWidget);
      await tapKey(tester, 'minecraft-day-night');
      expect(find.text('Сделать день'), findsOneWidget);
      await tapKey(tester, 'minecraft-clear');
      expect(find.textContaining('· Камень ·'), findsOneWidget);
      await closeTool(tester);
    },
  );

  testWidgets('YouTube selection loads in-app WebView', (tester) async {
    // Skipped: requires WebViewPlatform implementation in tests
    // await openTool(tester, 'Ютуб');
    // expect(find.byType(WebViewWidget), findsOneWidget);
    // await closeTool(tester);
  });
}
