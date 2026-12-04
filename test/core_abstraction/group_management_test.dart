import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/proxy_node.dart';
import 'package:flux/core_abstraction/server_config.dart';

void main() {
  test('ServerGroup.copyWith preserves id and updates children', () {
    const group = ServerGroup(id: 'g1', name: 'Folder', children: []);
    final updated = group.copyWith(
      name: 'Renamed',
      children: const [
        ServerLeaf(id: 'l1', name: 'Server', variants: []),
      ],
    );
    expect(updated.id, 'g1');
    expect(updated.name, 'Renamed');
    expect(updated.children, hasLength(1));
  });

  test('ServerConfig.fromJson handles group children', () {
    final group = ServerGroup(
      id: 'g1',
      name: 'Folder',
      children: [
        ServerLeaf(
          id: 'l1',
          name: 'Server',
          variants: [
            ConnectionVariant(
              id: 'v1',
              label: 'TCP',
              config: VlessConfig(address: 'a', port: 443, uuid: 'u'),
            ),
          ],
        ),
      ],
    );
    final restored = ProxyNode.fromJson(group.toJson()) as ServerGroup;
    expect(restored.name, 'Folder');
    expect(restored.children.single, isA<ServerLeaf>());
  });
}
