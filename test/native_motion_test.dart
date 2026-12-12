import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('motion modifiers wrap content with codec-safe props', () {
    final node = BloomNativeText('Orb')
        .scale(.6,
            anchorY: 1,
            animation: const BloomNativeAnimation.easeInOut(duration: 4))
        .offset(x: 12, y: -8)
        .rotation(90, animation: const BloomNativeAnimation.spring())
        .blur(30)
        .fade(.5, animation: const BloomNativeAnimation.linear());

    expect(node.type, 'opacity');
    final blur = node.slots['content']!;
    final rotation = blur.slots['content']!;
    final offset = rotation.slots['content']!;
    final scale = offset.slots['content']!;
    expect([blur.type, rotation.type, offset.type, scale.type],
        ['effect.blur', 'effect.rotation', 'effect.offset', 'effect.scale']);
    expect(scale.props['x'], .6);
    expect(scale.props['y'], .6);
    expect(scale.props['anchorY'], 1.0);
    expect((scale.props['animation'] as Map)['duration'], 4.0);
    expect(offset.props['animation'], isNull);

    const codec = StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(node.toMap())), isA<Map>());
  });

  test('animations encode curve, delay, speed and repetition', () {
    final drift = const BloomNativeAnimation.easeInOut(duration: 6)
        .delayed(1.5)
        .speedMultiplier(2)
        .repeatForever(autoreverses: true);
    expect(drift.toMap(), {
      'kind': 'easeInOut',
      'duration': 6.0,
      'response': .5,
      'dampingFraction': .825,
      'delay': 1.5,
      'speed': 2.0,
      'repeatCount': -1,
      'autoreverses': true,
    });
    final pulse =
        const BloomNativeAnimation.bouncy().repeated(3, autoreverses: false);
    expect(pulse.toMap()['kind'], 'bouncy');
    expect(pulse.toMap()['repeatCount'], 3);
    expect(pulse.toMap()['autoreverses'], false);
    expect(const BloomNativeAnimation.spring().toMap()['repeatCount'], isNull);
  });

  test('motion values reject non-finite and out-of-range input', () {
    final text = BloomNativeText('x');
    expect(() => text.offset(x: double.nan), throwsArgumentError);
    expect(() => text.scale(double.infinity), throwsArgumentError);
    expect(() => text.rotation(double.nan), throwsArgumentError);
    expect(() => text.blur(-1), throwsArgumentError);
    expect(() => text.fade(1.5, animation: const BloomNativeAnimation.linear()),
        throwsArgumentError);
    expect(() => const BloomNativeAnimation.linear().repeated(0),
        throwsArgumentError);
    expect(() => const BloomNativeAnimation.easeInOut(duration: -1).toMap(),
        throwsArgumentError);
  });
}
