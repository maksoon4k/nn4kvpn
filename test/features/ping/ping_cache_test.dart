import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/features/ping/ping_cache.dart';

void main() {
  testWidgets(
    'burst of measurements persists once and flushes the last result on dispose',
    (tester) async {
      final storage = _CountingStorage();
      final container = ProviderContainer(
        overrides: [pingCacheStorageProvider.overrideWithValue(storage)],
      );
      final cache = container.read(pingCacheProvider.notifier);
      cache.setResult('first', 12);
      cache.setResult('second', 34, variantId: 'trojan');
      expect(container.read(pingCacheProvider).length, 2);
      expect(storage.saves, 0);
      await tester.pump(const Duration(milliseconds: 750));
      expect(storage.saves, 1);
      expect(storage.saved['second']?.latencyMs, 34);
      expect(storage.saved['second']?.variantId, 'trojan');
      cache.setResult('first', 23);
      container.dispose();
      expect(storage.saves, 2);
      expect(storage.saved['first']?.latencyMs, 23);
    },
  );

  test('a malformed entry does not discard the other measured servers', () {
    final directory = Directory.systemTemp.createTempSync(
      'nn4k-ping-cache-test',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/ping.json');
    file.writeAsStringSync(
      '{"broken":false,"working":{"latencyMs":15,"measuredAt":"2026-01-01"}}',
    );
    final storage = PingCacheStorage(file: file);
    expect(storage.load().keys, ['working']);
  });

  test('PingCacheEntry round-trips through JSON', () {
    final entry = PingCacheEntry(
      latencyMs: 42,
      variantId: 'variant-1',
      measuredAt: DateTime.utc(2026, 1, 1, 12),
    );

    final restored = PingCacheEntry.fromJson(entry.toJson());

    expect(restored.latencyMs, 42);
    expect(restored.variantId, 'variant-1');
    expect(restored.measuredAt, DateTime.utc(2026, 1, 1, 12));
  });
}

class _CountingStorage extends PingCacheStorage {
  int saves = 0;
  Map<String, PingCacheEntry> saved = {};

  @override
  Map<String, PingCacheEntry> load() => {};

  @override
  void save(Map<String, PingCacheEntry> cache) {
    saves++;
    saved = cache;
  }
}
