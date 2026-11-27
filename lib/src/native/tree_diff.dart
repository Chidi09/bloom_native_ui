import '../native_host.dart';

/// A flattened structural snapshot of a [BloomNativeTree] for O(changed nodes)
/// incremental updates across the platform channel.
class BloomNativeTreeSnapshot {
  BloomNativeTreeSnapshot._(this.nodes);

  factory BloomNativeTreeSnapshot.fromRoot(Map<String, Object?> root) {
    final nodes = <String, Map<String, Object?>>{};
    void visit(Map<String, Object?> node) {
      final id = node['id'] as String? ?? 'root';
      final rawChildren = node['children'] as List? ?? const [];
      final childIds = <String>[];
      for (final rawChild in rawChildren) {
        if (rawChild is Map<String, Object?>) {
          final childId = rawChild['id'] as String?;
          if (childId != null) childIds.add(childId);
          visit(rawChild);
        }
      }
      final rawSlots = node['slots'] as Map? ?? const {};
      final slotIds = <String, String>{};
      for (final entry in rawSlots.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is Map<String, Object?>) {
          final slotId = value['id'] as String?;
          if (slotId != null) slotIds[key] = slotId;
          visit(value);
        }
      }
      nodes[id] = <String, Object?>{
        'id': id,
        'type': node['type'],
        'props': node['props'] ?? const <String, Object?>{},
        'childIds': childIds,
        'slotIds': slotIds,
      };
    }

    visit(root);
    return BloomNativeTreeSnapshot._(nodes);
  }

  /// Flattened node descriptors keyed by stable node id.
  final Map<String, Map<String, Object?>> nodes;
}

/// Computes an incremental structural patch between two native tree payloads.
class BloomNativeTreeDiff {
  BloomNativeTreeDiff._({
    required this.updated,
    required this.removed,
    required this.rootId,
    this.acknowledged,
    this.layoutDirection,
    this.locale,
  });

  /// Computes a minimal patch from [previousProps] to [nextProps], or returns
  /// `null` if [previousProps] and [nextProps] are structurally identical.
  static BloomNativeTreeDiff? compute(
    Map<String, Object?> previousProps,
    Map<String, Object?> nextProps,
  ) {
    final prevRoot = previousProps['root'];
    final nextRoot = nextProps['root'];
    if (prevRoot is! Map<String, Object?> || nextRoot is! Map<String, Object?>) {
      return null;
    }

    final prevSnapshot = BloomNativeTreeSnapshot.fromRoot(prevRoot);
    final nextSnapshot = BloomNativeTreeSnapshot.fromRoot(nextRoot);
    return _computeFromSnapshots(
      prevSnapshot,
      nextSnapshot,
      previousProps,
      nextProps,
      nextRoot['id'] as String? ?? 'root',
    );
  }

  static BloomNativeTreeDiff? _computeFromSnapshots(
    BloomNativeTreeSnapshot prevSnapshot,
    BloomNativeTreeSnapshot nextSnapshot,
    Map<String, Object?> previousProps,
    Map<String, Object?> nextProps,
    String rootId,
  ) {
    final updated = <String, Map<String, Object?>>{};
    for (final entry in nextSnapshot.nodes.entries) {
      final prevNode = prevSnapshot.nodes[entry.key];
      if (prevNode == null || !deepEqualProps(prevNode, entry.value)) {
        updated[entry.key] = entry.value;
      }
    }

    final removed = <String>[
      for (final id in prevSnapshot.nodes.keys)
        if (!nextSnapshot.nodes.containsKey(id)) id,
    ];

    final prevAck = previousProps['acknowledged'];
    final nextAck = nextProps['acknowledged'];
    Map<String, int>? ackDelta;
    if (!deepEqualProps(prevAck, nextAck) && nextAck is Map) {
      final delta = <String, int>{};
      final prevMap = prevAck is Map ? prevAck : const <Object?, Object?>{};
      for (final entry in nextAck.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is int && prevMap[key] != value) {
          delta[key] = value;
        }
      }
      if (delta.isNotEmpty) {
        ackDelta = delta;
      }
    }

    final nextDirection = nextProps['layoutDirection'] as String?;
    final dirChanged = previousProps['layoutDirection'] != nextDirection;

    final nextLocale = nextProps['locale'] as String?;
    final localeChanged = previousProps['locale'] != nextLocale;

    final diff = BloomNativeTreeDiff._(
      updated: updated,
      removed: removed,
      rootId: rootId,
      acknowledged: ackDelta,
      layoutDirection: dirChanged ? nextDirection : null,
      locale: localeChanged ? (nextLocale ?? '') : null,
    );
    return diff.isEmpty ? null : diff;
  }

  final Map<String, Map<String, Object?>> updated;
  final List<String> removed;
  final String rootId;
  final Map<String, int>? acknowledged;
  final String? layoutDirection;
  final String? locale;

  bool get isEmpty =>
      updated.isEmpty &&
      removed.isEmpty &&
      acknowledged == null &&
      layoutDirection == null &&
      locale == null;

  Map<String, Object?> toMap() => <String, Object?>{
        'rootId': rootId,
        'updated': updated,
        'removed': removed,
        if (acknowledged != null) 'acknowledged': acknowledged,
        if (layoutDirection != null) 'layoutDirection': layoutDirection,
        if (locale != null) 'locale': locale,
      };
}

/// Stateful single-pass tree differ that caches the previous
/// [BloomNativeTreeSnapshot] so consecutive frames flatten only the next tree.
class BloomNativeTreeDiffer {
  BloomNativeTreeSnapshot? _lastSnapshot;

  /// Computes an incremental diff using the cached previous snapshot when
  /// available, then caches the next snapshot for the following frame.
  BloomNativeTreeDiff? diff(
    Map<String, Object?> previousProps,
    Map<String, Object?> nextProps,
  ) {
    final nextRoot = nextProps['root'];
    if (nextRoot is! Map<String, Object?>) {
      _lastSnapshot = null;
      return null;
    }

    final prevSnapshot = _lastSnapshot ??
        (previousProps['root'] is Map<String, Object?>
            ? BloomNativeTreeSnapshot.fromRoot(
                previousProps['root'] as Map<String, Object?>,
              )
            : null);
    if (prevSnapshot == null) {
      _lastSnapshot = BloomNativeTreeSnapshot.fromRoot(nextRoot);
      return null;
    }

    final nextSnapshot = BloomNativeTreeSnapshot.fromRoot(nextRoot);
    _lastSnapshot = nextSnapshot;
    return BloomNativeTreeDiff._computeFromSnapshots(
      prevSnapshot,
      nextSnapshot,
      previousProps,
      nextProps,
      nextRoot['id'] as String? ?? 'root',
    );
  }

  /// Clears the cached snapshot, e.g. when native hosting is disabled.
  void reset() {
    _lastSnapshot = null;
  }
}
