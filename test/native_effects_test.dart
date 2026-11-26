import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native effect modifiers preserve nested content and codec values', () {
    final node = BloomNativeText('Artwork')
        .transitionSource('artwork')
        .zoomTransition('artwork')
        .backgroundExtension()
        .scrollEdge(
            style: BloomNativeScrollEdgeStyle.soft,
            edges: BloomNativeEdge.bottom)
        .colorScheme(BloomNativeColorScheme.dark)
        .locale('ar_NG')
        .direction(TextDirection.rtl)
        .safeArea(edges: BloomNativeEdge.horizontal)
        .clip(cornerRadius: 24);
    final encoded = node.toMap();
    const codec = StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(encoded)), encoded);
    expect(encoded['type'], 'effect.clip');
    var current = encoded;
    final types = <String>[];
    while (true) {
      types.add(current['type'] as String);
      final slots = current['slots'] as Map;
      if (!slots.containsKey('content')) break;
      current = Map<String, Object?>.from(slots['content'] as Map);
    }
    expect(types.last, 'text');
    expect(
        types,
        containsAll([
          'effect.transitionSource',
          'effect.zoomTransition',
          'effect.scrollEdge',
          'effect.backgroundExtension',
          'effect.direction'
        ]));
  });

  test('safeAreaBar horizontal and vertical encode edge, spacing, and bar', () {
    final horizontal = BloomNativeText('Content').safeAreaBarHorizontal(
      BloomNativeText('Leading bar'),
      edge: BloomNativeSafeAreaBarHorizontal.trailing,
      spacing: 8,
    );
    expect(horizontal.type, 'effect.safeAreaBar');
    expect(horizontal.props['axis'], 'horizontal');
    expect(horizontal.props['edge'], 'trailing');
    expect(horizontal.props['spacing'], 8);
    expect(horizontal.slots['bar']?.type, 'text');

    final vertical = BloomNativeText('Content').safeAreaBarVertical(
      BloomNativeText('Bottom bar'),
      edge: BloomNativeSafeAreaBarVertical.bottom,
    );
    expect(vertical.type, 'effect.safeAreaBar');
    expect(vertical.props['axis'], 'vertical');
    expect(vertical.props['edge'], 'bottom');
    expect(vertical.props['spacing'], isNull);
    expect(vertical.slots['content']?.type, 'text');
    expect(vertical.slots['bar']?.type, 'text');
  });
}
