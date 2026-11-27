import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Removes null values from props before they cross the platform channel.
Map<String, Object?> pruneNulls(Map<String, Object?> props) {
  return Map<String, Object?>.fromEntries(
    props.entries.where((entry) => entry.value != null),
  );
}

/// Deeply compares the map/list value shapes used by widget props.
bool deepEqualProps(Object? left, Object? right) => _deepEqual(left, right);

/// Deeply compares the map/list value shapes used by widget props.
@visibleForTesting
bool debugDeepEqual(Object? left, Object? right) => _deepEqual(left, right);

bool _deepEqual(Object? left, Object? right) {
  if (identical(left, right)) return true;
  if (left is Map && right is Map) {
    if (left.length != right.length) return false;
    for (final key in left.keys) {
      if (!right.containsKey(key) || !_deepEqual(left[key], right[key])) {
        return false;
      }
    }
    return true;
  }
  if (left is List && right is List) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (!_deepEqual(left[index], right[index])) return false;
    }
    return true;
  }
  return left == right;
}

/// Builds an incremental patch map between [previous] and [next] props.
/// Returning `null` indicates no update needs to be sent.
typedef NativePropsPatchBuilder = Map<String, Object?>? Function(
  Map<String, Object?> previous,
  Map<String, Object?> next,
);

/// Hosts a registered native platform view and its per-view event channel.
class NativeViewHost extends StatefulWidget {
  /// Creates a native host.
  const NativeViewHost({
    super.key,
    required this.viewType,
    required this.props,
    this.onEvent,
    this.claimGestures = true,
    this.patchBuilder,
  });

  /// Registered native view type.
  final String viewType;

  /// Complete current props map.
  final Map<String, Object?> props;

  /// Whether this host claims touches before Flutter ancestor recognizers.
  final bool claimGestures;

  /// Receives events sent by the native view.
  final void Function(String name, Object? payload)? onEvent;

  /// Optional incremental patch builder used after initial creation.
  final NativePropsPatchBuilder? patchBuilder;

  @override
  State<NativeViewHost> createState() => _NativeViewHostState();
}

class _NativeViewHostState extends State<NativeViewHost> {
  MethodChannel? _channel;
  Map<String, Object?>? _pendingProps;
  Map<String, Object?>? _lastSentProps;

  Map<String, Object?> get _effectiveProps => {
        ...widget.props,
        'layoutDirection':
            (Directionality.maybeOf(context) ?? TextDirection.ltr).name,
        if (Localizations.maybeLocaleOf(context) case final locale?)
          'locale': locale.toLanguageTag(),
      };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateNativeProps();
  }

  @override
  void didUpdateWidget(covariant NativeViewHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.patchBuilder != null || !_deepEqual(oldWidget.props, widget.props)) {
      _updateNativeProps();
    }
  }

  void _updateNativeProps() {
    final nextProps = _effectiveProps;
    final channel = _channel;
    if (channel == null) {
      _pendingProps = nextProps;
      return;
    }
    final previousProps = _lastSentProps;
    final patchBuilder = widget.patchBuilder;
    if (patchBuilder != null && previousProps != null) {
      final patch = patchBuilder(previousProps, nextProps);
      _lastSentProps = nextProps;
      _pendingProps = null;
      if (patch == null) return;
      _sendPatchOrFallback(channel, patch, nextProps);
      return;
    }
    if (previousProps != null && _deepEqual(previousProps, nextProps)) {
      return;
    }
    _lastSentProps = nextProps;
    _pendingProps = null;
    channel.invokeMethod<void>('updateProps', nextProps);
  }

  Future<void> _sendPatchOrFallback(
    MethodChannel channel,
    Map<String, Object?> patch,
    Map<String, Object?> fullProps,
  ) async {
    try {
      await channel.invokeMethod<void>('patchTree', patch);
    } on MissingPluginException {
      if (mounted && identical(_channel, channel)) {
        await channel.invokeMethod<void>('updateProps', fullProps);
      }
    }
  }

  void _onPlatformViewCreated(int id) {
    if (!mounted) return;
    final channel = MethodChannel('dev.bloom.views/${widget.viewType}_$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      widget.onEvent?.call(call.method, call.arguments);
    });
    final pending = _pendingProps;
    if (pending != null) {
      _lastSentProps = pending;
      _pendingProps = null;
      channel.invokeMethod<void>('updateProps', pending);
    }
  }

  Set<Factory<OneSequenceGestureRecognizer>> get _gestureRecognizers =>
      <Factory<OneSequenceGestureRecognizer>>{
        if (widget.claimGestures)
          Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      };

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final initialProps = _effectiveProps;
      _lastSentProps ??= initialProps;
      return PlatformViewLink(
        viewType: widget.viewType,
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: _gestureRecognizers,
          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
        ),
        onCreatePlatformView: (params) {
          return PlatformViewsService.initSurfaceAndroidView(
            id: params.id,
            viewType: widget.viewType,
            layoutDirection: direction,
            creationParams: initialProps,
            creationParamsCodec: const StandardMessageCodec(),
            onFocus: () => params.onFocusChanged(true),
          )
            ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
            ..addOnPlatformViewCreatedListener(_onPlatformViewCreated)
            ..create();
        },
      );
    }
    final initialProps = _effectiveProps;
    _lastSentProps ??= initialProps;
    return UiKitView(
      viewType: widget.viewType,
      creationParams: initialProps,
      layoutDirection: direction,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: _onPlatformViewCreated,
      gestureRecognizers: _gestureRecognizers,
    );
  }
}
