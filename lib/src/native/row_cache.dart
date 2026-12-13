import 'node.dart';

/// Keeps row nodes between builds so a long feed rebuilds only changed rows.
///
/// A reused node instance keeps its encoding and the differ skips its
/// subtree, so updating one row of a long feed does not re-encode or re-diff
/// the others. A row is built again when its item is no longer `==` to the
/// item it was built from, or after [clear]. Use immutable items with value
/// equality, and call [clear] when something outside the items that the rows
/// show changes (a theme, a selection held elsewhere). Give each row node a
/// `key` too: unkeyed rows are placed by index, so an insert or a reorder
/// re-encodes every row after it.
///
/// ```dart
/// final _rows = BloomNativeRowCache<Message>(key: (m) => m.id);
///
/// BloomNativeNode buildTree() => BloomNativeLazyVStack(
///       children: _rows.build(messages, (m) => BloomNativeLabel(m.text, key: m.id)),
///     );
/// ```
final class BloomNativeRowCache<T> {
  /// Creates a cache whose rows are identified by [key].
  BloomNativeRowCache({required this.key});

  /// A stable, unique identity for an item, such as its database id.
  final String Function(T item) key;

  Map<String, (T, BloomNativeNode)> _entries = {};

  /// The number of rows currently kept.
  int get length => _entries.length;

  /// Returns one node per item, in order, building only rows whose item
  /// changed or is new. Rows for items no longer present are dropped.
  List<BloomNativeNode> build(
    Iterable<T> items,
    BloomNativeNode Function(T item) row,
  ) {
    final next = <String, (T, BloomNativeNode)>{};
    final nodes = <BloomNativeNode>[];
    for (final item in items) {
      final id = key(item);
      if (next.containsKey(id)) {
        throw ArgumentError.value(id, 'key', 'Duplicate row key');
      }
      final previous = _entries[id];
      final node =
          previous != null && previous.$1 == item ? previous.$2 : row(item);
      next[id] = (item, node);
      nodes.add(node);
    }
    _entries = next;
    return nodes;
  }

  /// Forgets every row, so the next [build] builds them all.
  void clear() => _entries = {};
}
