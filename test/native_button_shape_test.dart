import 'package:bloom_native_ui/src/native/controls.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('button serializes border shape and sizing with automatic defaults', () {
    final plain = BloomNativeTree(BloomNativeButton(label: 'A')).root;
    expect((plain['props'] as Map)['shape'], 'automatic');
    expect((plain['props'] as Map)['sizing'], 'automatic');

    final styled = BloomNativeTree(BloomNativeButton(
      label: 'B',
      shape: BloomNativeButtonShape.roundedRectangle,
      sizing: BloomNativeButtonSizing.flexible,
    )).root;
    expect((styled['props'] as Map)['shape'], 'roundedRectangle');
    expect((styled['props'] as Map)['sizing'], 'flexible');
  });
}
