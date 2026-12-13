import '../native_host.dart';

/// Computes an incremental structural patch between two native tree payloads.
///
/// The two encoded trees are walked together by node id. A subtree whose
/// encoded map is identical to the previous one (a memoized node instance, see
/// `BloomNativeTree`) is skipped without being visited, so reusing unchanged
/// node instances makes the diff proportional to what changed.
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
    if (prevRoot is! Map<String, Object?> ||
        nextRoot is! Map<String, Object?>) {
      return null;
    }
    return _computeTrees(prevRoot, nextRoot, previousProps, nextProps);
  }

  static List<String> _childIds(Map<String, Object?> node) => [
        for (final child in node['children'] as List? ?? const [])
          if (child is Map && child['id'] is String) child['id'] as String,
      ];

  static Map<String, String> _slotIds(Map<String, Object?> node) => {
        for (final entry in (node['slots'] as Map? ?? const {}).entries)
          if (entry.key is String &&
              entry.value is Map &&
              (entry.value as Map)['id'] is String)
            entry.key as String: (entry.value as Map)['id'] as String,
      };

  static Iterable<Map<String, Object?>> _subnodes(
      Map<String, Object?> node) sync* {
    for (final child in node['children'] as List? ?? const []) {
      if (child is Map<String, Object?>) yield child;
    }
    for (final slot in (node['slots'] as Map? ?? const {}).values) {
      if (slot is Map<String, Object?>) yield slot;
    }
  }

  /// Node-level changes between two encoded roots: updated descriptors and
  /// removed ids, without the acknowledgement or environment parts.
  static BloomNativeNodeChanges diffRoots(
    Map<String, Object?> prevRoot,
    Map<String, Object?> nextRoot,
  ) {
    final updated = <String, Map<String, Object?>>{};
    final removed = <String>[];

    void collectRemoved(Map<String, Object?> node) {
      final id = node['id'];
      if (id is String) removed.add(id);
      _subnodes(node).forEach(collectRemoved);
    }

    void walk(Map<String, Object?>? prev, Map<String, Object?> next) {
      if (identical(prev, next)) return;
      final id = next['id'] as String? ?? 'root';
      final nextChildren = next['children'] as List? ?? const [];
      final nextSlots = next['slots'] as Map? ?? const {};
      final prevChildren =
          prev == null ? const [] : prev['children'] as List? ?? const [];
      final prevSlots =
          prev == null ? const {} : prev['slots'] as Map? ?? const {};
      final props = next['props'] ?? const <String, Object?>{};

      // Children and slots line up when they hold the same ids in the same
      // places; that is the common case and needs no lookup tables.
      var aligned = prev != null &&
          prevChildren.length == nextChildren.length &&
          prevSlots.length == nextSlots.length;
      for (var i = 0; aligned && i < nextChildren.length; i++) {
        aligned =
            (prevChildren[i] as Map)['id'] == (nextChildren[i] as Map)['id'];
      }
      if (aligned) {
        for (final entry in nextSlots.entries) {
          final previous = prevSlots[entry.key];
          if (previous is! Map ||
              previous['id'] != (entry.value as Map)['id']) {
            aligned = false;
            break;
          }
        }
      }

      if (!aligned ||
          prev!['type'] != next['type'] ||
          !deepEqualProps(prev['props'] ?? const <String, Object?>{}, props)) {
        updated[id] = <String, Object?>{
          'id': id,
          'type': next['type'],
          'props': props,
          'childIds': _childIds(next),
          'slotIds': _slotIds(next),
        };
      }

      if (aligned) {
        for (var i = 0; i < nextChildren.length; i++) {
          walk(prevChildren[i] as Map<String, Object?>,
              nextChildren[i] as Map<String, Object?>);
        }
        for (final entry in nextSlots.entries) {
          walk(prevSlots[entry.key] as Map<String, Object?>,
              entry.value as Map<String, Object?>);
        }
        return;
      }
      final previousById = <String, Map<String, Object?>>{
        if (prev != null)
          for (final node in _subnodes(prev))
            if (node['id'] is String) node['id'] as String: node,
      };
      for (final node in _subnodes(next)) {
        final childId = node['id'];
        walk(childId is String ? previousById.remove(childId) : null, node);
      }
      previousById.values.forEach(collectRemoved);
    }

    final prevRootId = prevRoot['id'] as String? ?? 'root';
    final nextRootId = nextRoot['id'] as String? ?? 'root';
    if (prevRootId == nextRootId) {
      walk(prevRoot, nextRoot);
    } else {
      collectRemoved(prevRoot);
      walk(null, nextRoot);
    }
    return BloomNativeNodeChanges._(prevRoot, nextRoot, updated, removed);
  }

  static BloomNativeTreeDiff? _computeTrees(
    Map<String, Object?> prevRoot,
    Map<String, Object?> nextRoot,
    Map<String, Object?> previousProps,
    Map<String, Object?> nextProps, {
    BloomNativeNodeChanges? changes,
  }) {
    final nodes = changes != null &&
            identical(changes.previousRoot, prevRoot) &&
            identical(changes.nextRoot, nextRoot)
        ? changes
        : diffRoots(prevRoot, nextRoot);
    final updated = nodes.updated;
    final removed = nodes.removed;
    final nextRootId = nextRoot['id'] as String? ?? 'root';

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
      rootId: nextRootId,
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

/// Node-level changes between two encoded roots.
class BloomNativeNodeChanges {
  BloomNativeNodeChanges._(
      this.previousRoot, this.nextRoot, this.updated, this.removed);

  final Map<String, Object?> previousRoot;
  final Map<String, Object?> nextRoot;
  final Map<String, Map<String, Object?>> updated;
  final List<String> removed;
}

/// Tree differ for one native host.
///
/// The view diffs each newly built root against the one before it in
/// [diffRoots], so removed nodes are forgotten on every build, even before
/// the platform view exists. [diff] then reuses that result when it is
/// asked for the same pair of roots, which is the normal case.
class BloomNativeTreeDiffer {
  BloomNativeNodeChanges? _last;

  /// Diffs two encoded roots and remembers the result for [diff].
  BloomNativeNodeChanges diffRoots(
    Map<String, Object?> previousRoot,
    Map<String, Object?> nextRoot,
  ) =>
      _last = BloomNativeTreeDiff.diffRoots(previousRoot, nextRoot);

  /// Computes an incremental diff between the previously sent props and the
  /// next props, or `null` when nothing changed or no diff is possible.
  BloomNativeTreeDiff? diff(
    Map<String, Object?> previousProps,
    Map<String, Object?> nextProps,
  ) {
    final prevRoot = previousProps['root'];
    final nextRoot = nextProps['root'];
    if (prevRoot is! Map<String, Object?> ||
        nextRoot is! Map<String, Object?>) {
      return null;
    }
    return BloomNativeTreeDiff._computeTrees(
        prevRoot, nextRoot, previousProps, nextProps,
        changes: _last);
  }

  /// Forgets the remembered root diff.
  void reset() {
    _last = null;
  }
}
