import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core_abstraction/app_settings_provider.dart';
import '../../core_abstraction/core_config_provider.dart';
import '../../core_abstraction/subscription.dart';
import '../../l10n/strings.dart';
import 'subscription_import.dart';

typedef SubscriptionFetcher =
    Future<LinkImportResult> Function(
      Subscription subscription, {
      required bool autoGroup,
      required bool resetOrder,
      required Subscription? Function() currentSubscription,
    });

final subscriptionFetcherProvider = Provider<SubscriptionFetcher>(
  (_) => refreshSubscription,
);

final subscriptionRefreshProvider =
    NotifierProvider<SubscriptionRefreshController, Set<String>>(
      SubscriptionRefreshController.new,
    );

class SubscriptionRefreshController extends Notifier<Set<String>> {
  final _inFlight = <String, Future<LinkImportResult>>{};

  @override
  Set<String> build() => const {};

  /// Startup, bulk and individual refreshes share the same pending request.
  Future<LinkImportResult> refresh(String id, {bool resetOrder = false}) {
    final active = _inFlight[id];
    if (active != null) return active;

    Subscription? current() => ref
        .read(coreConfigProvider)
        .subscriptions
        .where((subscription) => subscription.id == id)
        .firstOrNull;
    final initial = current();
    if (initial == null) {
      return Future.value(LinkImportFailure(S.subscriptionDeleted));
    }

    final completion = Completer<LinkImportResult>();
    _inFlight[id] = completion.future;
    state = {...state, id};
    unawaited(() async {
      try {
        final result = await ref.read(subscriptionFetcherProvider)(
          initial,
          autoGroup: ref.read(appSettingsProvider).autoGroupSubscriptions,
          resetOrder: resetOrder,
          currentSubscription: () => ref.mounted ? current() : null,
        );
        if (ref.mounted && result is SubscriptionImportResultOk) {
          ref
              .read(coreConfigProvider.notifier)
              .updateSubscription(result.subscription);
        }
        completion.complete(result);
      } catch (_) {
        completion.complete(LinkImportFailure(S.subscriptionRefreshFailed));
      } finally {
        _inFlight.remove(id);
        if (ref.mounted) state = {...state}..remove(id);
      }
    }());
    return completion.future;
  }
}

typedef ServerLinkImporter =
    Future<LinkImportResult> Function(String link, {required bool autoGroup});

final serverLinkImporterProvider = Provider<ServerLinkImporter>(
  (_) => importLink,
);

/// Use the refresh path immediately for known URLs, including its mirrors and
/// request deduplication. The first import saves a new subscription only once.
final importServerLinkProvider = Provider((ref) {
  return (String rawLink) async {
    final link = normalizeImportLink(rawLink);
    Subscription? findExisting() =>
        findSubscriptionByUrl(ref.read(coreConfigProvider).subscriptions, link);
    final existing = findExisting();
    if (existing != null) {
      final refreshed = await ref
          .read(subscriptionRefreshProvider.notifier)
          .refresh(existing.id);
      final result =
          refreshed is SubscriptionImportResultOk ||
              refreshed is LinkImportFailure
          ? refreshed
          : LinkImportFailure(S.subscriptionNoLongerServing);
      return (result: result, refreshed: true);
    }

    final result = await ref.read(serverLinkImporterProvider)(
      link,
      autoGroup: ref.read(appSettingsProvider).autoGroupSubscriptions,
    );
    if (result is SubscriptionImportResultOk && ref.mounted) {
      final addedWhileDownloading = findExisting();
      if (addedWhileDownloading != null) {
        return (
          result: SubscriptionImportResultOk(addedWhileDownloading, const []),
          refreshed: true,
        );
      }
      ref
          .read(coreConfigProvider.notifier)
          .addSubscription(result.subscription);
    }
    return (result: result, refreshed: false);
  };
});

typedef SubscriptionRefreshProgress = ({int completed, int total});
typedef SubscriptionRefreshSummary = ({int updated, int failed, int skipped});

final bulkSubscriptionRefreshProvider =
    NotifierProvider<
      BulkSubscriptionRefreshController,
      SubscriptionRefreshProgress?
    >(BulkSubscriptionRefreshController.new);

class BulkSubscriptionRefreshController
    extends Notifier<SubscriptionRefreshProgress?> {
  @override
  SubscriptionRefreshProgress? build() => null;

  Future<SubscriptionRefreshSummary?> refreshAll() async {
    if (state != null) return null;
    final ids = ref
        .read(coreConfigProvider)
        .subscriptions
        .map((sub) => sub.id)
        .toList();
    if (ids.isEmpty) return null;

    var updated = 0;
    var failed = 0;
    var skipped = 0;
    state = (completed: 0, total: ids.length);
    try {
      final refresh = ref.read(subscriptionRefreshProvider.notifier);
      for (final id in ids) {
        final result = await refresh.refresh(id);
        if (!ref.mounted) return null;
        if (result is SubscriptionImportResultOk) {
          updated++;
          skipped += result.skipped.length;
        } else {
          failed++;
        }
        state = (completed: updated + failed, total: ids.length);
      }
      return (updated: updated, failed: failed, skipped: skipped);
    } finally {
      if (ref.mounted) state = null;
    }
  }
}
