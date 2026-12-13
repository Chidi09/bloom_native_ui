import 'package:flutter/widgets.dart';

import '../capabilities.dart';
import '../native_host.dart';
import 'node.dart';
import 'event_state.dart';
import 'system_ui.dart';
import 'tree_diff.dart';

enum BloomNativeGestureMode {
  /// Native scrolling and controls receive touches immediately.
  exclusive,

  /// Flutter ancestors may win their gesture arena before native content.
  cooperative,
}

/// Hosts one composable native hierarchy (SwiftUI on iOS, Jetpack Compose on
/// Android) inside a Bloom/Flutter app.
///
/// Give this view bounded constraints (for example, an Expanded or a height).
/// Its children are [BloomNativeNode] descriptions; Flutter widgets can be
/// placed alongside the host. Other platforms use [fallback].
class BloomNativeView extends StatefulWidget {
  const BloomNativeView(
      {super.key,
      required this.child,
      this.height,
      this.fallback,
      this.gestureMode = BloomNativeGestureMode.exclusive,
      this.onError});

  final BloomNativeNode child;
  final double? height;
  final Widget? fallback;
  final ValueChanged<String>? onError;
  final BloomNativeGestureMode gestureMode;

  @override
  State<BloomNativeView> createState() => _BloomNativeViewState();
}

class _BloomNativeViewState extends State<BloomNativeView> {
  final _events = NativeEventState();
  final _systemUiLeases = <String, Object>{};
  final _differ = BloomNativeTreeDiffer();
  final _encoder = BloomNativeTreeEncoder();
  Map<String, Object?>? _lastRoot;

  void _handleSystemUi(Object? payload) {
    if (payload is! Map ||
        payload['id'] is! String ||
        payload['active'] is! bool) {
      return;
    }
    final id = payload['id'] as String;
    if (payload['active'] == false) {
      final lease = _systemUiLeases.remove(id);
      if (lease != null) NativeSystemUiLeases.release(lease);
    } else if (payload['visible'] is bool ||
        payload['homeIndicatorAutoHidden'] is bool) {
      NativeSystemUiLeases.update(_systemUiLeases.putIfAbsent(id, Object.new),
          payload['visible'] is bool ? payload['visible'] as bool : null,
          homeIndicatorAutoHidden: payload['homeIndicatorAutoHidden'] is bool
              ? payload['homeIndicatorAutoHidden'] as bool
              : null);
    } else {
      final lease = _systemUiLeases.remove(id);
      if (lease != null) NativeSystemUiLeases.release(lease);
    }
  }

  @override
  void dispose() {
    for (final lease in _systemUiLeases.values) {
      NativeSystemUiLeases.release(lease);
    }
    _systemUiLeases.clear();
    _encoder.reset();
    _differ.reset();
    _lastRoot = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!BloomNativeUi.isNativeSupported) {
      _events.clear();
      _differ.reset();
      _encoder.reset();
      _lastRoot = null;
      for (final lease in _systemUiLeases.values) {
        NativeSystemUiLeases.release(lease);
      }
      _systemUiLeases.clear();
      return SizedBox(
          height: widget.height,
          child: widget.fallback ?? const SizedBox.shrink());
    }
    final tree = _encoder.encode(widget.child);
    // Diff against the previous build here, not only when a patch is sent,
    // so removed nodes leave the handler table on every build (also while
    // the platform view is still being created) before events are pruned.
    final previousRoot = _lastRoot;
    if (previousRoot != null && !identical(previousRoot, tree.root)) {
      _encoder.forget(_differ.diffRoots(previousRoot, tree.root).removed);
    }
    _lastRoot = tree.root;
    _events.prune(tree);
    return SizedBox(
        height: widget.height,
        child: NativeViewHost(
          viewType: 'dev.bloom.native_ui/native_tree',
          claimGestures: widget.gestureMode == BloomNativeGestureMode.exclusive,
          patchBuilder: (previous, next) =>
              _differ.diff(previous, next)?.toMap(),
          props: {
            'root': tree.root,
            'acknowledged': _events.snapshot,
            'layoutDirection':
                (Directionality.maybeOf(context) ?? TextDirection.ltr).name,
            if (Localizations.maybeLocaleOf(context) case final locale?)
              'locale': locale.toLanguageTag(),
          },
          onEvent: (name, payload) {
            if (name == 'systemUi') {
              _handleSystemUi(payload);
              return;
            }
            if (name == 'event' && _events.accept(payload, tree)) {
              setState(() {});
              tree.dispatch(payload);
            }
            if (name == 'error') {
              final message =
                  payload is String ? payload : 'Native view rendering failed';
              if (widget.onError != null) {
                widget.onError!(message);
              } else {
                FlutterError.reportError(FlutterErrorDetails(
                    exception: FlutterError(message),
                    library: 'bloom_native_ui'));
              }
            }
          },
        ));
  }
}
