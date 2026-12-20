import 'dart:collection';

import '../../core_abstraction/proxy_node.dart';
import 'flatten_leaves.dart';
import 'group_leaves_by_name.dart';
import 'insert_auto_select_markers.dart';

/// Retains the old tree and selection for matched servers. Match by address
/// and display name first, then use an unambiguous address for renamed servers.
ProxyNode mergeSubscriptionTree(
  ProxyNode oldRoot,
  ProxyNode newRoot, {
  bool groupNewLeaves = true,
}) {
  final freshLeaves = flattenLeaves([newRoot]);
  final matches = _matchLeaves(flattenLeaves([oldRoot]), freshLeaves);
  final preserved = _preserveStructure(oldRoot, matches);
  if (preserved is! ServerGroup) return newRoot;

  final consumed = matches.values.toSet();
  final newLeaves = freshLeaves
      .where((leaf) => !consumed.contains(leaf))
      .toList();
  if (newLeaves.isEmpty) return preserved;
  return groupNewLeaves
      ? _appendNewLeaves(preserved, newLeaves)
      : preserved.copyWith(children: [...preserved.children, ...newLeaves]);
}

ProxyNode? _preserveStructure(
  ProxyNode node,
  Map<ServerLeaf, ServerLeaf> matches,
) {
  switch (node) {
    case ServerLeaf leaf:
      final fresh = matches[leaf];
      return fresh == null ? null : _mergeLeaf(leaf, fresh);
    case AutoSelectMarker marker:
      return marker;
    case ServerGroup group:
      final children = <ProxyNode>[];
      for (final child in group.children) {
        final merged = _preserveStructure(child, matches);
        if (merged != null) children.add(merged);
      }
      if (children.every((c) => c is AutoSelectMarker)) return null;
      return group.copyWith(children: children);
  }
}

/// Дописывает [newLeaves] (серверы, которых не было в старом дереве) в
/// [root]. Сперва пытается пристроить каждый лист в СУЩЕСТВУЮЩУЮ
/// одноимённую группу верхнего уровня — по префиксу имени ("Germany 2"
/// начинается с "Germany " → идёт в группу "Germany"), это работает и для
/// одного нового сервера, в отличие от `groupLeavesByName` (та не образует
/// группу ради одного элемента — см. `group_leaves_by_name.dart`).
/// Оставшиеся (для которых не нашлось подходящей группы) прогоняются через
/// `groupLeavesByName` вместе — так несколько новых серверов одной новой
/// категории всё равно сгруппируются между собой.
ServerGroup _appendNewLeaves(ServerGroup root, List<ServerLeaf> newLeaves) {
  final children = List<ProxyNode>.of(root.children);
  final indices = <String, int>{};
  for (final (index, child) in children.indexed) {
    if (child is ServerGroup) indices.putIfAbsent(child.name, () => index);
  }
  final additions = <int, List<ServerLeaf>>{};
  final unplaced = <ServerLeaf>[];
  for (final leaf in newLeaves) {
    int? firstIndex;
    for (
      var space = leaf.name.indexOf(' ');
      space >= 0;
      space = leaf.name.indexOf(' ', space + 1)
    ) {
      final index = indices[leaf.name.substring(0, space)];
      if (index != null && (firstIndex == null || index < firstIndex)) {
        firstIndex = index;
      }
    }
    if (firstIndex == null) {
      unplaced.add(leaf);
    } else {
      additions.putIfAbsent(firstIndex, () => []).add(leaf);
    }
  }
  for (final entry in additions.entries) {
    final existing = children[entry.key] as ServerGroup;
    children[entry.key] = existing.copyWith(
      children: [...existing.children, ...entry.value],
    );
  }

  for (final newNode in groupLeavesByName(unplaced)) {
    children.add(insertAutoSelectMarkers(newNode));
  }

  return root.copyWith(children: children);
}

/// Пересобирает дерево заново из свежих данных источника ([newRoot]),
/// отбрасывая любую ручную сортировку/группировку — сохраняются только
/// [ProxyNode.hidden] и [ServerLeaf.selection] совпавших по адресу
/// листьев (routingRules всегда берутся свежими, см. ROADMAP.md, трек 3).
/// В отличие от [mergeSubscriptionTree], обходит НОВОЕ дерево, поэтому
/// порядок/группировка получаются ровно такими же, как при первом импорте
/// подписки — см. ROADMAP.md, трек 6, "Сброс сортировки".
ProxyNode resetSubscriptionOrder(ProxyNode oldRoot, ProxyNode newRoot) {
  final matches = _matchLeaves(
    flattenLeaves([oldRoot]),
    flattenLeaves([newRoot]),
  );
  final oldByFresh = {
    for (final match in matches.entries) match.value: match.key,
  };
  return _merge(newRoot, oldByFresh);
}

Map<ServerLeaf, ServerLeaf> _matchLeaves(
  List<ServerLeaf> oldLeaves,
  List<ServerLeaf> freshLeaves,
) {
  final matches = <ServerLeaf, ServerLeaf>{};
  final consumed = <ServerLeaf>{};

  void matchUnique<T extends Object>(T? Function(ServerLeaf) keyFor) {
    final oldIndex = <T, List<ServerLeaf>>{};
    final newIndex = <T, List<ServerLeaf>>{};
    for (final leaf in oldLeaves) {
      final key = keyFor(leaf);
      if (key != null && !matches.containsKey(leaf)) {
        oldIndex.putIfAbsent(key, () => []).add(leaf);
      }
    }
    for (final leaf in freshLeaves) {
      final key = keyFor(leaf);
      if (key != null && !consumed.contains(leaf)) {
        newIndex.putIfAbsent(key, () => []).add(leaf);
      }
    }
    for (final entry in oldIndex.entries) {
      final fresh = newIndex[entry.key];
      if (entry.value.length == 1 && fresh?.length == 1) {
        matches[entry.value.single] = fresh!.single;
        consumed.add(fresh.single);
      }
    }
  }

  (String, int)? endpoint(ServerLeaf leaf) {
    final address = _primaryAddress(leaf);
    return address == null ? null : (address, leaf.variants.first.config.port);
  }

  matchUnique((leaf) {
    final primary = endpoint(leaf);
    return primary == null ? null : (primary, leaf.fullName);
  });
  matchUnique((leaf) {
    final address = _primaryAddress(leaf);
    return address == null ? null : (address, leaf.fullName);
  });
  matchUnique(endpoint);
  matchUnique(_primaryAddress);
  return matches;
}

ProxyNode _merge(ProxyNode node, Map<ServerLeaf, ServerLeaf> oldByFresh) {
  switch (node) {
    case ServerLeaf leaf:
      final old = oldByFresh[leaf];
      return old == null ? leaf : _mergeLeaf(old, leaf);
    case AutoSelectMarker marker:
      return marker;
    case ServerGroup group:
      return group.copyWith(
        children: [
          for (final child in group.children) _merge(child, oldByFresh),
        ],
      );
  }
}

ServerLeaf _mergeLeaf(ServerLeaf old, ServerLeaf fresh) {
  final oldVariants = <(String, String, int), Queue<String>>{};
  for (final variant in old.variants) {
    oldVariants.putIfAbsent(_variantKey(variant), Queue.new).add(variant.id);
  }
  final variants = <ConnectionVariant>[];
  for (final variant in fresh.variants) {
    final ids = oldVariants[_variantKey(variant)];
    variants.add(
      ids == null || ids.isEmpty
          ? variant
          : ConnectionVariant(
              id: ids.removeFirst(),
              label: variant.label,
              config: variant.config,
            ),
    );
  }

  final selection = switch (old.selection) {
    ManualVariantSelection(:final variantId)
        when variants.any((v) => v.id == variantId) =>
      old.selection,
    _ => fresh.selection,
  };

  return ServerLeaf(
    id: old.id,
    name: fresh.name,
    sourceName: fresh.sourceName,
    // Пользовательская иконка — локальный выбор, не перезаписывается
    // данными подписки при рефреше (аналогично hidden/selection).
    icon: old.iconPath != null || old.icon != null ? old.icon : fresh.icon,
    iconPath: old.iconPath,
    hidden: old.hidden,
    variants: variants,
    selection: selection,
    // Правила роутинга приходят с сервера при каждом импорте (см.
    // `xray_subscription_parser.dart`) — берём свежие, не переносим старые
    // (в отличие от hidden/selection, это не локальный пользовательский
    // выбор, а данные подписки), см. ROADMAP.md, трек 3.
    routingRules: fresh.routingRules,
  );
}

(String, String, int) _variantKey(ConnectionVariant variant) =>
    (variant.label, variant.config.address.toLowerCase(), variant.config.port);

String? _primaryAddress(ServerLeaf leaf) {
  if (leaf.variants.isEmpty) return null;
  return leaf.variants.first.config.address.toLowerCase();
}
