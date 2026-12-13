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
  })  : props = props.isEmpty ? const {} : Map.unmodifiable(props),
        children = children.isEmpty ? const [] : List.unmodifiable(children),
        slots = slots.isEmpty ? const {} : Map.unmodifiable(slots),
        events = events.isEmpty ? const {} : Map.unmodifiable(events) {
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
/// A tree built with this constructor encodes every node. A native host
/// encodes through a [BloomNativeTreeEncoder] instead, which reuses the
/// encoding of unchanged node instances between builds.
class BloomNativeTree {
  BloomNativeTree(BloomNativeNode node)
      : this._(BloomNativeTreeEncoder(), node);

  BloomNativeTree._(this._encoder, BloomNativeNode node) {
    root = _encoder._encode(node, 'root');
  }

  final BloomNativeTreeEncoder _encoder;
  late final Map<String, Object?> root;

  bool containsId(String id) => _encoder._handlers.containsKey(id);

  /// Returns false for malformed events or identities no longer in the tree.
  bool dispatch(Object? message) {
    if (message is! Map) return false;
    final id = message['id'];
    final name = message['name'];
    if (id is! String || name is! String) return false;
    final handler = _encoder._handlers[id]?[name];
    if (handler == null) return false;
    handler(message['value']);
    return true;
  }
}

/// Encodes trees for one native host, memoized by node identity.
///
/// When the same [BloomNativeNode] instance appears at the same path as in an
/// earlier build of this encoder, its encoding (and its whole subtree's) is
/// reused and the subtree is not visited at all; the differ then skips it with
/// an identity check. Event handlers live in one table that persists between
/// builds: encoding a node writes its entry, and [forget] removes the entries
/// of nodes the differ reports as removed. Nodes are treated as immutable:
/// do not mutate a node's props, children or slots after building it.
class BloomNativeTreeEncoder {
  Expando<_EncodedNode> _cache = Expando<_EncodedNode>('bloomNativeEncoding');
  final Map<String, _EncodedNode> _byPath = {};
  final Map<String, Map<String, ValueChanged<Object?>>> _handlers = {};

  /// Encodes [node] as the root of a new tree.
  BloomNativeTree encode(BloomNativeNode node) => BloomNativeTree._(this, node);

  /// Drops the handlers and cached encodings of removed node ids.
  void forget(Iterable<String> removedIds) {
    for (final id in removedIds) {
      _handlers.remove(id);
      _byPath.remove(id)?.valid = false;
    }
  }

  /// Clears every handler and cached encoding.
  void reset() {
    _handlers.clear();
    _byPath.clear();
    _cache = Expando<_EncodedNode>('bloomNativeEncoding');
  }

  Map<String, Object?> _encode(BloomNativeNode node, String path) {
    final cached = _cache[node];
    if (cached != null && cached.valid && cached.path == path) {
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
    final entry = _EncodedNode(path, encoded);
    // A different node now owns this path, so the old owner's cached
    // encoding no longer matches the handler table.
    _byPath[path]?.valid = false;
    _byPath[path] = entry;
    _cache[node] = entry;
    return encoded;
  }
}

class _EncodedNode {
  _EncodedNode(this.path, this.encoded);

  final String path;
  final Map<String, Object?> encoded;
  bool valid = true;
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
