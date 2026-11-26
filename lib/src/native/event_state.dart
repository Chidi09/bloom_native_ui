import 'node.dart';

/// Tracks acknowledgements for one native host. Not part of the public API.
class NativeEventState {
  final Map<String, int> _revisions = {};

  Map<String, int> get snapshot => Map<String, int>.from(_revisions);

  void clear() => _revisions.clear();
  void prune(BloomNativeTree tree) =>
      _revisions.removeWhere((id, _) => !tree.containsId(id));

  bool accept(Object? message, BloomNativeTree tree) {
    if (message is! Map ||
        message['id'] is! String ||
        message['name'] is! String) {
      return false;
    }
    final id = message['id'] as String;
    if (!tree.containsId(id)) return false;
    final revision = message['revision'];
    // Unversioned custom events remain compatible with the basic event protocol.
    if (revision == null) return true;
    if (revision is! int || revision <= (_revisions[id] ?? 0)) return false;
    _revisions[id] = revision;
    return true;
  }
}
