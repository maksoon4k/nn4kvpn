import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/core_abstraction/app_settings.dart';
import 'package:flux/core_abstraction/app_settings_provider.dart';
import 'package:flux/core_abstraction/core_config.dart';
import 'package:flux/core_abstraction/core_config_provider.dart';
import 'package:flux/core_abstraction/proxy_node.dart';
import 'package:flux/core_abstraction/subscription.dart';
import 'package:flux/features/servers/subscription_import.dart';
import 'package:flux/features/servers/subscription_refresh_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../updates/app_update_controller_test.dart' show MemorySettings;

const _first = Subscription(
  id: 'first',
  name: 'First',
  url: 'https://first.example/list',
  domainTimeoutMs: 1400,
  root: ServerGroup(id: 'root', name: 'Old', children: []),
);
const _second = Subscription(
  id: 'second',
  name: 'Second',
  url: 'https://second.example/list',
  root: ServerGroup(id: 'root2', name: 'Old', children: []),
);

class _Profile extends CoreConfigController {
  @override
  CoreConfig build() => CoreConfig(subscriptions: [_first, _second]);

  @override
  void updateSubscription(Subscription updated) {
    state = CoreConfig(
      subscriptions: [
        for (final subscription in state.subscriptions)
          subscription.id == updated.id ? updated : subscription,
      ],
    );
  }
}

ProviderContainer _container(http.Client client) => ProviderContainer(
  overrides: [
    appSettingsProvider.overrideWith(
      () => MemorySettings(const AppSettings(autoGroupSubscriptions: false)),
    ),
    coreConfigProvider.overrideWith(_Profile.new),
    subscriptionFetcherProvider.overrideWithValue(
      (
        subscription, {
        required autoGroup,
        required resetOrder,
        required currentSubscription,
      }) => refreshSubscription(
        subscription,
        autoGroup: autoGroup,
        resetOrder: resetOrder,
        currentSubscription: currentSubscription,
        client: client,
      ),
    ),
    serverLinkImporterProvider.overrideWithValue(
      (_, {required autoGroup}) =>
          throw StateError('a known URL should go straight to refresh'),
    ),
  ],
);

http.Response _body() => http.Response(
  'vless://id@a.example:443#Europe%20North\n'
  'trojan://example@b.example:443#Europe%20South',
  200,
);

void main() {
  test(
    'bulk and known-link requests share a running refresh and continue after a failure',
    () async {
      final response = Completer<http.Response>();
      final requests = <String>[];
      final client = MockClient((request) async {
        requests.add(request.url.host);
        return request.url.host == 'first.example'
            ? response.future
            : http.Response('', 503);
      });
      addTearDown(client.close);
      final container = _container(client);
      addTearDown(container.dispose);
      final bulk = container
          .read(bulkSubscriptionRefreshProvider.notifier)
          .refreshAll();
      final existing = container.read(importServerLinkProvider)(_first.url);
      expect(container.read(subscriptionRefreshProvider), {'first'});
      expect(container.read(bulkSubscriptionRefreshProvider)?.total, 2);
      container
          .read(coreConfigProvider.notifier)
          .updateSubscription(_first.copyWith(autoRefreshOnStartup: true));
      response.complete(_body());
      expect(await bulk, (updated: 1, failed: 1, skipped: 0));
      expect((await existing).refreshed, isTrue);
      expect(requests, ['first.example', 'second.example']);
      expect(container.read(subscriptionRefreshProvider), isEmpty);
      expect(container.read(bulkSubscriptionRefreshProvider), isNull);
      final refreshed = container.read(coreConfigProvider).subscriptions.first;
      expect(refreshed.autoRefreshOnStartup, isTrue);
      expect(refreshed.domainTimeoutMs, 1400);
      expect(
        (refreshed.root as ServerGroup).children.whereType<ServerLeaf>(),
        hasLength(2),
      );
    },
  );

  test(
    'a late refresh does not overwrite a URL edited during the download',
    () async {
      final response = Completer<http.Response>();
      final client = MockClient((_) => response.future);
      addTearDown(client.close);
      final container = _container(client);
      addTearDown(container.dispose);
      final pending = container
          .read(subscriptionRefreshProvider.notifier)
          .refresh('first');
      final edited = _first.copyWith(url: 'https://edited.example/list');
      container.read(coreConfigProvider.notifier).updateSubscription(edited);
      response.complete(_body());
      expect(await pending, isA<LinkImportFailure>());
      expect(
        container.read(coreConfigProvider).subscriptions.first,
        same(edited),
      );
    },
  );
}
