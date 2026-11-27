import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'node.dart';

enum BloomNativeScrollEdgeStyle { automatic, soft, hard }

enum BloomNativeEdge {
  all,
  top,
  bottom,
  leading,
  trailing,
  horizontal,
  vertical
}

enum BloomNativeColorScheme { system, light, dark }

/// Organic and geometric clip shapes backed by Material 3 Expressive
/// `MaterialShapes` on Android and SwiftUI `Shape` on iOS.
enum BloomNativeClipShape {
  roundedRectangle,
  circle,
  pill,
  oval,
  arch,
  clover4Leaf,
  clover8Leaf,
  cookie4Sided,
  cookie6Sided,
  cookie7Sided,
  cookie9Sided,
  cookie12Sided,
  softBurst,
  sunny,
  ghostish,
  slanted,
}

/// Horizontal placement for an iOS 26 safe-area bar (leading or trailing).
enum BloomNativeSafeAreaBarHorizontal { leading, trailing }

/// Vertical placement for an iOS 26 safe-area bar (top or bottom).
enum BloomNativeSafeAreaBarVertical { top, bottom }

/// Values transferred by a native text or URL drop, in the target's local points.
@immutable
class BloomNativeDrop {
  const BloomNativeDrop(
      {required this.items, required this.x, required this.y});
  final List<String> items;
  final double x;
  final double y;

  static BloomNativeDrop? tryParse(Object? value) {
    if (value is! Map ||
        value['items'] is! List ||
        value['x'] is! num ||
        value['y'] is! num) {
      return null;
    }
    final items = value['items'] as List;
    final x = (value['x'] as num).toDouble();
    final y = (value['y'] as num).toDouble();
    if (items.isEmpty ||
        items.any((item) => item is! String) ||
        !x.isFinite ||
        !y.isFinite) {
      return null;
    }
    return BloomNativeDrop(items: List<String>.unmodifiable(items), x: x, y: y);
  }
}

/// Native system view modifiers. These operate inside the shared native host.
extension BloomNativeEffects on BloomNativeNode {
  /// A system text drag source, including cross-app drags (iOS 16+).
  BloomNativeNode draggableText(
    String text, {
    BloomNativeNode? preview,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'effect.drag',
          key: key,
          props: {'kind': 'text', 'value': text},
          slots: {'content': this, if (preview != null) 'preview': preview});

  /// A system URL drag source. The URL must have an absolute scheme (iOS 16+).
  BloomNativeNode draggableUrl(
    Uri url, {
    BloomNativeNode? preview,
    String? key,
  }) {
    if (!url.hasScheme) {
      throw ArgumentError.value(url, 'url', 'Use an absolute URL.');
    }
    return BloomNativeNode(
        type: 'effect.drag',
        key: key,
        props: {'kind': 'url', 'value': url.toString()},
        slots: {'content': this, if (preview != null) 'preview': preview});
  }

  /// A native drop destination. Disabled destinations reject drops.
  ///
  /// Set [urls] to receive URLs instead of plain text. The native system accepts
  /// the transfer before notifying Dart; validate application data in [onDrop].
  /// On iOS 15 this leaves the content unchanged.
  BloomNativeNode dropDestination({
    required ValueChanged<BloomNativeDrop> onDrop,
    bool urls = false,
    bool enabled = true,
    ValueChanged<bool>? onTargetedChanged,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.drop', key: key, props: {
        'kind': urls ? 'url' : 'text',
        'enabled': enabled
      }, slots: {
        'content': this
      }, events: {
        'drop': (value) {
          final drop = BloomNativeDrop.tryParse(value);
          if (drop != null && enabled) onDrop(drop);
        },
        if (onTargetedChanged != null)
          'targeted': (value) {
            if (value is bool && enabled) onTargetedChanged(value);
          },
      });

  /// Extends artwork behind native sidebars and inspectors on iOS 26.
  BloomNativeNode backgroundExtension({bool enabled = true, String? key}) =>
      BloomNativeNode(
          type: 'effect.backgroundExtension',
          key: key,
          props: {'enabled': enabled},
          slots: {'content': this});

  BloomNativeNode scrollEdge({
    BloomNativeScrollEdgeStyle style = BloomNativeScrollEdgeStyle.automatic,
    BloomNativeEdge edges = BloomNativeEdge.all,
    bool hidden = false,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'effect.scrollEdge',
          key: key,
          props: {'style': style.name, 'edges': edges.name, 'hidden': hidden},
          slots: {'content': this});

  /// iOS 26 `safeAreaBar` on a horizontal edge (leading or trailing).
  ///
  /// Anchors [bar] beside the modified view, insets the safe area, and
  /// extends scroll edge effects to match — unlike `safeAreaInset`, which
  /// does not extend those effects.
  BloomNativeNode safeAreaBarHorizontal(
    BloomNativeNode bar, {
    required BloomNativeSafeAreaBarHorizontal edge,
    double? spacing,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.safeAreaBar', key: key, props: {
        'axis': 'horizontal',
        'edge': edge.name,
        'spacing': spacing,
      }, slots: {
        'content': this,
        'bar': bar
      });

  /// iOS 26 `safeAreaBar` on a vertical edge (top or bottom).
  BloomNativeNode safeAreaBarVertical(
    BloomNativeNode bar, {
    required BloomNativeSafeAreaBarVertical edge,
    double? spacing,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.safeAreaBar', key: key, props: {
        'axis': 'vertical',
        'edge': edge.name,
        'spacing': spacing,
      }, slots: {
        'content': this,
        'bar': bar
      });

  /// Identify the native source of a system zoom navigation/presentation transition.
  BloomNativeNode transitionSource(String id, {String? key}) => BloomNativeNode(
      type: 'effect.transitionSource',
      key: key,
      props: {'id': id},
      slots: {'content': this});

  BloomNativeNode zoomTransition(String sourceId, {String? key}) =>
      BloomNativeNode(
          type: 'effect.zoomTransition',
          key: key,
          props: {'id': sourceId},
          slots: {'content': this});

  BloomNativeNode colorScheme(BloomNativeColorScheme value, {String? key}) =>
      BloomNativeNode(
          type: 'effect.colorScheme',
          key: key,
          props: {'value': value.name},
          slots: {'content': this});

  BloomNativeNode locale(String identifier, {String? key}) => BloomNativeNode(
      type: 'effect.locale',
      key: key,
      props: {'value': identifier},
      slots: {'content': this});

  BloomNativeNode direction(TextDirection direction, {String? key}) =>
      BloomNativeNode(
          type: 'effect.direction',
          key: key,
          props: {'value': direction.name},
          slots: {'content': this});

  BloomNativeNode safeArea(
          {bool ignore = true,
          BloomNativeEdge edges = BloomNativeEdge.all,
          String? key}) =>
      BloomNativeNode(
          type: 'effect.safeArea',
          key: key,
          props: {'ignore': ignore, 'edges': edges.name},
          slots: {'content': this});

  BloomNativeNode clip({double cornerRadius = 16, String? key}) =>
      BloomNativeNode(
          type: 'effect.clip',
          key: key,
          props: {'cornerRadius': cornerRadius},
          slots: {'content': this});

  /// Clips this node using an expressive organic or geometric shape.
  BloomNativeNode clipShape(
    BloomNativeClipShape shape, {
    double cornerRadius = 16,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'effect.clipShape',
          key: key,
          props: {'shape': shape.name, 'cornerRadius': cornerRadius},
          slots: {'content': this});

  /// Attaches a native frame-0 tap handler with GPU press-scale and haptics.
  BloomNativeNode onTap(
    VoidCallback onPressed, {
    bool haptics = true,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'effect.tap',
          key: key,
          props: {'haptics': haptics},
          slots: {'content': this},
          events: {'tap': (_) => onPressed()});

  /// Reports window active/focus state changes (SwiftUI `@Environment(\.appearsActive)`
  /// / Android lifecycle active state).
  BloomNativeNode windowActivity({
    required ValueChanged<bool> onActiveChanged,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'effect.windowActivity',
          key: key,
          slots: {'content': this},
          events: {
            'active': (value) {
              if (value is bool) onActiveChanged(value);
            },
          });
}
