import 'dart:convert';

import 'package:country_flags/country_flags.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/proxy_node.dart';
import 'package:flux/core_abstraction/server_config.dart';
import 'package:flux/core_abstraction/subscription.dart';
import 'package:flux/features/servers/proxy_tree_list.dart';
import 'package:flux/features/servers/subscription_import.dart';
import 'package:flux/widgets/port_ui/port_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _url = 'https://example.test/xray';
const _names = [
  'Италия SS',
  'Англия SS',
  '⬇️ Обходы белых списков ⬇️',
  '⚪Швейцария (БС-1)☁',
  '⚪Швейцария (БС-2)☁',
  '⚪Турция (БС-3)☁',
  '⚪Турция (БС-4)☁',
];

Map<String, dynamic> _vless(String tag, String host, int port) => {
  'tag': tag,
  'protocol': 'vless',
  'settings': {
    'vnext': [
      {
        'address': host,
        'port': port,
        'users': [
          {'id': 'example-id'},
        ],
      },
    ],
  },
  'streamSettings': {'network': 'tcp', 'security': 'reality'},
};

List<Map<String, dynamic>> _profiles() => [
  for (final (index, name) in _names.indexed)
    {
      'remarks': name,
      'outbounds': [
        _vless('decoy', 'helper.example', 80),
        if (index >= 2)
          _vless('proxy', 'shared.example', 443 + index)
        else
          {
            'tag': 'proxy',
            'protocol': 'shadowsocks',
            'settings': {
              'servers': [
                {
                  'address': 'shared.example',
                  'port': 443 + index,
                  'method': 'aes-128-gcm',
                  'password': 'fixture',
                },
              ],
            },
          },
        {'tag': 'direct', 'protocol': 'freedom'},
      ],
    },
];

MockClient _client(List<Map<String, dynamic>> profiles) => MockClient(
  (_) async => http.Response.bytes(utf8.encode(jsonEncode(profiles)), 200),
);

List<ServerLeaf> _leaves(Subscription subscription) =>
    (subscription.root as ServerGroup).children.cast<ServerLeaf>();

void main() {
  test(
    'JSON profiles keep full remarks, flag, order and an independent entry',
    () async {
      final client = _client([
        ..._profiles(),
        _profiles().last, // Even identical named profiles remain separate rows.
      ]);
      addTearDown(client.close);
      final result =
          await importLink(_url, client: client) as SubscriptionImportResultOk;
      final leaves = _leaves(result.subscription);
      expect(result.subscription.xrayJsonProfiles, isTrue);
      expect(result.skipped, isEmpty);
      expect(leaves.map((leaf) => leaf.name), [..._names, _names.last]);
      expect(leaves.map((leaf) => leaf.id).toSet(), hasLength(8));
      expect(leaves.map((leaf) => leaf.icon), [
        '🇮🇹',
        '🇬🇧',
        '🌐',
        '🇨🇭',
        '🇨🇭',
        '🇹🇷',
        '🇹🇷',
        '🇹🇷',
      ]);
      expect(
        leaves.every(
          (leaf) => leaf.variants.single.config.address == 'shared.example',
        ),
        isTrue,
      );
      expect(leaves[0].variants.single.label, 'SHADOWSOCKS / TCP / JSON');
      expect(leaves[3].variants.single.label, 'VLESS / TCP / REALITY / JSON');
    },
  );

  test(
    'refresh repairs nested legacy folders and leaves subsequent additions flat',
    () async {
      const old = ServerLeaf(
        id: 'preserve-id',
        name: 'proxy 1',
        hidden: true,
        variants: [
          ConnectionVariant(
            id: 'old-variant',
            label: 'TCP Reality',
            config: VlessConfig(
              address: 'shared.example',
              port: 446,
              uuid: 'example-id',
            ),
          ),
        ],
      );
      final legacy = Subscription(
        id: 'sub',
        name: 'Old',
        url: _url,
        root: const ServerGroup(
          id: 'root',
          name: 'Old',
          children: [
            ServerGroup(id: 'nested', name: 'Швейцария', children: [old]),
          ],
        ),
      );
      final client = _client(_profiles().take(6).toList());
      addTearDown(client.close);
      final migrated =
          (await refreshSubscription(legacy, client: client)
                  as SubscriptionImportResultOk)
              .subscription;
      final restored = Subscription.fromJson(migrated.toJson());
      expect(_leaves(restored).map((leaf) => leaf.name), _names.take(6));
      expect(_leaves(restored)[3].id, old.id);
      expect(_leaves(restored)[3].hidden, isTrue);
      expect(restored.xrayJsonProfiles, isTrue);
      final nextClient = _client(_profiles());
      addTearDown(nextClient.close);
      final refreshed =
          (await refreshSubscription(restored, client: nextClient)
                  as SubscriptionImportResultOk)
              .subscription;
      expect(_leaves(refreshed).map((leaf) => leaf.name), _names);
      expect(_leaves(refreshed)[3].id, old.id);
    },
  );

  testWidgets('renders the full profile rows in a narrow NN4K panel', (
    tester,
  ) async {
    final client = _client(_profiles());
    addTearDown(client.close);
    final result = await tester.runAsync(
      () => importLink(_url, client: client),
    );
    final leaves = _leaves((result as SubscriptionImportResultOk).subscription);
    await tester.pumpWidget(
      ProviderScope(
        child: PortApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: ProxyTreeList(
                nodes: leaves,
                selectedLeafId: null,
                onSelectLeaf: (_) {},
                onSelectVariant: (_, _) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final name in _names) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('SHADOWSOCKS / TCP / JSON'), findsNWidgets(2));
    expect(find.text('VLESS / TCP / REALITY / JSON'), findsNWidgets(5));
    expect(find.byType(CountryFlag), findsNWidgets(6));
    expect(find.text('Авто'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
