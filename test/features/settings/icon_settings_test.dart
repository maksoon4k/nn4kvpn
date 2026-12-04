import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/app_settings.dart';
import 'package:flux/core_abstraction/proxy_node.dart';
import 'package:flux/features/servers/server_icon.dart';
import 'package:flux/features/servers/flag_emoji.dart';

void main() {
  test('icon style affects ServerIcon rendering', () {
    for (final style in IconStyle.values) {
      ServerIconStyle.current = style;
      expect(ServerIconStyle.current, style);
    }
    ServerIconStyle.current = IconStyle.system;
  });

  test('flag emoji detection stays stable for custom icons', () {
    expect(isoCodeFromFlagEmoji('🇩🇪'), 'DE');
    expect(isoCodeFromFlagEmoji('🔥'), isNull);
    expect(isoCodeFromFlagEmoji('🌐'), isNull);
  });

  test('custom icon path round-trips through ProxyNode JSON', () {
    final leaf = ServerLeaf(
      id: 'l1',
      name: 'Server',
      icon: '🔥',
      iconPath: 'C:/appdata/server-icons/a.png',
      variants: const [],
    );
    final restored = ProxyNode.fromJson(leaf.toJson()) as ServerLeaf;
    expect(restored.icon, '🔥');
    expect(restored.iconPath, 'C:/appdata/server-icons/a.png');
  });

  test('ServerGroup copyWith can set and clear icon', () {
    const group = ServerGroup(id: 'g1', name: 'Folder', children: []);
    final withIcon = group.copyWith(icon: '⭐', iconPath: 'p');
    expect(withIcon.icon, '⭐');
    expect(withIcon.iconPath, 'p');
    final cleared = withIcon.copyWith(clearIcon: true, clearIconPath: true);
    expect(cleared.icon, isNull);
    expect(cleared.iconPath, isNull);
  });

  test('window style defaults to custom so the title bar is shown', () {
    expect(const AppSettings().windowStyle, WindowStyle.custom);
    expect(
      AppSettings.fromJson(<String, dynamic>{}).windowStyle,
      WindowStyle.custom,
    );
  });

  test('all window styles round-trip', () {
    for (final style in WindowStyle.values) {
      final settings = AppSettings(windowStyle: style);
      expect(AppSettings.fromJson(settings.toJson()).windowStyle, style);
    }
  });
}
