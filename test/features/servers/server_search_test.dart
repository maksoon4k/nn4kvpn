import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/core_config.dart';
import 'package:flux/core_abstraction/proxy_node.dart';
import 'package:flux/core_abstraction/server_config.dart';
import 'package:flux/core_abstraction/subscription.dart';
import 'package:flux/features/servers/server_search.dart';

const _visible = ServerLeaf(
  id: 'leaf',
  name: 'Берлин',
  variants: [
    ConnectionVariant(
      id: 'tcp',
      label: 'TCP',
      config: VlessConfig(
        address: 'tcp.example',
        port: 443,
        uuid: 'private-uuid',
      ),
    ),
    ConnectionVariant(
      id: 'hy2',
      label: 'Hysteria2',
      config: Hysteria2Config(
        address: 'quic.example',
        port: 8443,
        auth: 'private-auth',
      ),
    ),
  ],
);

void main() {
  test(
    'finds visible servers by subscription, path, name and matching variant',
    () {
      final config = CoreConfig(
        subscriptions: [
          Subscription(
            id: 'sub',
            name: 'Premium',
            url: 'https://example.test',
            root: ServerGroup(
              id: 'group',
              name: 'Европа',
              children: [
                _visible,
                _visible.copyWith(name: 'Hidden Berlin', hidden: true),
              ],
            ),
          ),
        ],
      );
      List<String> ids(String query) => searchServers(
        config,
        query,
      ).values.expand((leaves) => leaves).map((leaf) => leaf.id).toList();
      expect(ids('PREMIUM Европа БЕРЛИН'), ['leaf']);
      expect(ids('hy2 quic.example:8443'), ['leaf']);
      expect(ids('hy2 tcp.example'), isEmpty);
      expect(ids('hidden'), isEmpty);
      expect(ids('private-auth'), isEmpty);
      expect(ids('private-uuid'), isEmpty);
    },
  );
}
