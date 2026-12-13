import 'package:flutter/foundation.dart';

/// A description of a real native view. Callbacks remain in Dart.
///
/// Use the typed subclasses for built-in views, or supply a custom [type]
/// registered with `BloomNativeViewRegistry` in your iOS app.
class BloomNativeNode {
  BloomNativeNode({
    required this.type,
    this.key,
    Map<String, Object?> props = const {},
    List<BloomNativeNode> children = const [],
    Map<String, BloomNativeNode> slots = const {},
    Map<String, ValueChanged<Object?>> events = const {},
  })  : props = Map.unmodifiable(props),
        children = List.unmodifiable(children),
        slots = Map.unmodifiable(slots),
        events = Map.unmodifiable(events) {
    if (type.isEmpty) {
      throw ArgumentError.value(type, 'type', 'Must not be empty');
    }
  }

  final String type;

  /// Stable among siblings. Supply keys to preserve focus/state when reordering.
  final String? key;
  final Map<String, Object?> props;
  final List<BloomNativeNode> children;
  final Map<String, BloomNativeNode> slots;
  final Map<String, ValueChanged<Object?>> events;

  /// Serializes this hierarchy without callbacks.
  Map<String, Object?> toMap() => BloomNativeTree(this).root;
}

/// An encoded tree and its Dart event handlers, sharing the same identities.
///
/// Encoding is memoized by node identity: when the same [BloomNativeNode]
/// instance appears at the same path in consecutive trees, its previous
/// encoding (and that of its whole subtree) is reused instead of rebuilt, and
/// the differ skips the subtree with an identity check. Nodes are treated as
/// immutable: do not mutate a node's props, children or slots after building
/// it.
class BloomNativeTree {
  BloomNativeTree(BloomNativeNode node) {
    root = _encode(node, 'root');
  }

  static final Expando<_EncodedNode> _cache =
      Expando<_EncodedNode>('bloomNativeEncoding');

  late final Map<String, Object?> root;
  final Map<String, Map<String, ValueChanged<Object?>>> _handlers = {};

  Map<String, Object?> _encode(BloomNativeNode node, String path) {
    final cached = _cache[node];
    if (cached != null && cached.path == path) {
      _registerCached(node, cached.encoded);
      return cached.encoded;
    }
    _handlers[path] = node.events;
    final usedKeys = <String>{};
    final children = <Map<String, Object?>>[];
    for (var index = 0; index < node.children.length; index++) {
      final child = node.children[index];
      final key = child.key;
      if (key != null && !usedKeys.add(key)) {
        throw ArgumentError('Duplicate native child key "$key" at $path');
      }
      final component =
          key == null ? 'i:$index' : 'k:${Uri.encodeComponent(key)}';
      children.add(_encode(child, '$path/$component'));
    }
    final encoded = <String, Object?>{
      'id': path,
      'type': node.type,
      'props': _wireValue(node.props),
      'children': children,
      'slots': {
        for (final entry in node.slots.entries)
          entry.key:
              _encode(entry.value, '$path/s:${Uri.encodeComponent(entry.key)}'),
      },
    };
    _cache[node] = _EncodedNode(path, encoded);
    return encoded;
  }

  /// Re-registers the handlers of a reused subtree, walking the node and its
  /// cached encoding together so ids come from the encoding itself.
  void _registerCached(BloomNativeNode node, Map<String, Object?> encoded) {
    _handlers[encoded['id'] as String] = node.events;
    final children = encoded['children'] as List;
    for (var index = 0; index < node.children.length; index++) {
      _registerCached(
          node.children[index], children[index] as Map<String, Object?>);
    }
    final slots = encoded['slots'] as Map;
    for (final entry in node.slots.entries) {
      _registerCached(entry.value, slots[entry.key] as Map<String, Object?>);
    }
  }

  bool containsId(String id) => _handlers.containsKey(id);

  /// Returns false for malformed events or identities no longer in the tree.
  bool dispatch(Object? message) {
    if (message is! Map) return false;
    final id = message['id'];
    final name = message['name'];
    if (id is! String || name is! String) return false;
    final handler = _handlers[id]?[name];
    if (handler == null) return false;
    handler(message['value']);
    return true;
  }
}

class _EncodedNode {
  _EncodedNode(this.path, this.encoded);

  final String path;
  final Map<String, Object?> encoded;
}

Object? _wireValue(Object? value) {
  if (value == null || value is String || value is bool || value is int) {
    return value;
  }
  if (value is double && value.isFinite) return value;
  if (value is List) return [for (final item in value) _wireValue(item)];
  if (value is Map<String, Object?>) {
    return {
      for (final entry in value.entries)
        if (entry.value != null) entry.key: _wireValue(entry.value),
    };
  }
  throw ArgumentError('Native props require strings, finite numbers, booleans, '
      'lists, and string-keyed maps; received ${value.runtimeType}.');
}

/// Native system control size, independent of Flutter layout constraints.
enum BloomNativeControlSize { mini, small, regular, large, extraLarge }

/// System button semantics, including destructive and cancel actions.
enum BloomNativeButtonRole { normal, destructive, cancel }

enum BloomNativeButtonStyle {
  automatic,
  glass,
  prominent,
  glassProminent,
  bordered,
  borderedProminent,
  plain,
}

enum BloomNativeAlignment { leading, center, trailing }

enum BloomNativeAxis { horizontal, vertical }
