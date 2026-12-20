import '../../core_abstraction/core_config.dart';
import '../../core_abstraction/proxy_node.dart';
import '../../core_abstraction/server_config.dart';

final _spaces = RegExp(r'\s+');

/// Matches the visible name, folder, subscription, endpoint and protocol.
/// Credentials and other connection settings never enter the search index.
Map<String?, List<ServerLeaf>> searchServers(CoreConfig config, String query) {
  final terms = query.toLowerCase().trim().split(_spaces);
  final results = <String?, List<ServerLeaf>>{};

  void visit(ProxyNode node, String? subscriptionId, String ancestors) {
    if (node.hidden) return;
    switch (node) {
      case ServerGroup(:final name, :final children):
        final path = '$ancestors ${name.toLowerCase()}';
        for (final child in children) {
          visit(child, subscriptionId, path);
        }
      case ServerLeaf(:final fullName, :final variants):
        final nameAndFolders = '$ancestors ${fullName.toLowerCase()}';
        bool matches(String haystack) => terms.every(haystack.contains);
        if (matches(nameAndFolders) ||
            variants.any((variant) {
              final config = variant.config;
              final protocol = switch (config) {
                VlessConfig() => 'vless',
                VmessConfig() => 'vmess',
                TrojanConfig() => 'trojan',
                Hysteria2Config() => 'hysteria2 hy2',
                ShadowsocksConfig() => 'shadowsocks ss',
                ForwardProxyConfig(:final socks) =>
                  socks ? 'socks socks5' : 'http connect',
              };
              return matches(
                '$nameAndFolders $protocol ${variant.label.toLowerCase()} '
                '${config.address.toLowerCase()}:${config.port}',
              );
            })) {
          results.putIfAbsent(subscriptionId, () => []).add(node);
        }
      case AutoSelectMarker():
        break;
    }
  }

  for (final node in config.standaloneNodes) {
    visit(node, null, '');
  }
  for (final subscription in config.subscriptions) {
    visit(subscription.root, subscription.id, subscription.name.toLowerCase());
  }
  return results;
}
