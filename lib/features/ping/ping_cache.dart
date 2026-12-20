import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_paths.dart';
import '../../core_abstraction/atomic_json_file.dart';
import '../../core_abstraction/proxy_node.dart';

/// Результат последнего замера пинга одного сервера/варианта.
class PingCacheEntry {
  final int latencyMs;
  final DateTime measuredAt;
  final String? variantId;

  const PingCacheEntry({
    required this.latencyMs,
    required this.measuredAt,
    this.variantId,
  });

  bool matchesVariant(ServerLeaf leaf) => variantId == null
      ? leaf.variants.length == 1
      : variantId == leaf.activeVariant?.id;

  factory PingCacheEntry.fromJson(Map<String, dynamic> json) => PingCacheEntry(
    latencyMs: json['latencyMs'] as int,
    measuredAt: DateTime.parse(json['measuredAt'] as String),
    variantId: json['variantId'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'latencyMs': latencyMs,
    'measuredAt': measuredAt.toIso8601String(),
    'variantId': ?variantId,
  };
}

/// Отдельный лёгкий файл-кэш `%AppData%\flux\ping_cache.json` (по аналогии с
/// `app_settings_storage.dart`) — ключ - id листа. Намеренно не часть
/// Magic JSON-профиля (`profile_storage.dart`): это часто меняющаяся
/// телеметрия, не история/схема профиля, незачем гонять её через
/// `schemaVersion`-миграции. См. ROADMAP.md, трек 4.
const _maxCachedPings = 4096;
const _maxPingCacheBytes = 2 * 1024 * 1024;
const _pingCacheWriteInterval = Duration(milliseconds: 750);

class PingCacheStorage {
  final File? file;
  const PingCacheStorage({this.file});

  File _file() =>
      file ??
      File(
        '${fluxDataDirectoryPath()}${Platform.pathSeparator}ping_cache.json',
      );

  Map<String, PingCacheEntry> load() {
    try {
      final file = _file();
      if (!file.existsSync() || file.lengthSync() > _maxPingCacheBytes) {
        return {};
      }
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final cache = <String, PingCacheEntry>{};
      for (final entry in json.entries) {
        try {
          final result = PingCacheEntry.fromJson(
            entry.value as Map<String, dynamic>,
          );
          if (entry.key.length <= 256 && result.latencyMs >= 0) {
            cache[entry.key] = result;
          }
        } on FormatException {
          continue;
        } on TypeError {
          continue;
        }
      }
      if (cache.length <= _maxCachedPings) return cache;
      final sorted = cache.entries.toList()
        ..sort((a, b) => a.value.measuredAt.compareTo(b.value.measuredAt));
      return Map.fromEntries(sorted.skip(sorted.length - _maxCachedPings));
    } on FileSystemException {
      return {};
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  void save(Map<String, PingCacheEntry> cache) {
    writeJsonFileAtomically(
      _file(),
      jsonEncode(cache.map((id, entry) => MapEntry(id, entry.toJson()))),
    );
  }
}

final pingCacheStorageProvider = Provider<PingCacheStorage>(
  (_) => const PingCacheStorage(),
);

final pingCacheProvider =
    NotifierProvider<PingCacheController, Map<String, PingCacheEntry>>(
      PingCacheController.new,
    );

class PingCacheController extends Notifier<Map<String, PingCacheEntry>> {
  late PingCacheStorage _storage;
  Timer? _saveTimer;
  Map<String, PingCacheEntry>? _pendingSave;

  @override
  Map<String, PingCacheEntry> build() {
    _storage = ref.read(pingCacheStorageProvider);
    ref.onDispose(() {
      _saveTimer?.cancel();
      _flush();
    });
    return _storage.load();
  }

  void setResult(String id, int latencyMs, {String? variantId}) {
    if (id.length > 256 || (variantId?.length ?? 0) > 256 || latencyMs < 0) {
      return;
    }
    final next = {...state}
      ..remove(id)
      ..[id] = PingCacheEntry(
        latencyMs: latencyMs,
        measuredAt: DateTime.now(),
        variantId: variantId,
      );
    if (next.length > _maxCachedPings) next.remove(next.keys.first);
    state = next;
    _pendingSave = next;
    _saveTimer ??= Timer(_pingCacheWriteInterval, _flush);
  }

  void _flush() {
    _saveTimer = null;
    final pending = _pendingSave;
    _pendingSave = null;
    if (pending == null) return;
    try {
      _storage.save(pending);
    } on FileSystemException {
      // The current session can use the measurement even if disk is unavailable.
    }
  }
}

/// Id серверов, для которых прямо сейчас выполняется замер — чисто
/// UI-состояние (спиннер на строке), в файл не сохраняется.
final pingingLeafIdsProvider =
    NotifierProvider<PingingLeafIdsController, Set<String>>(
      PingingLeafIdsController.new,
    );

class PingingLeafIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void start(String id) => state = {...state, id};

  void finish(String id) => state = {...state}..remove(id);
}
