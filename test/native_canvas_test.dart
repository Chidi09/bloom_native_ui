import 'package:bloom_native_ui/src/native/canvas.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('canvas serializes typed commands in drawing order', () {
    final canvas = BloomNativeCanvas(
      width: 240,
      height: 120,
      accessibilityLabel: 'Revenue sparkline',
      rendersAsynchronously: true,
      commands: [
        BloomNativeCanvasRectCommand(
          x: 0,
          y: 0,
          width: 240,
          height: 120,
          fillColor: const Color(0xff102030),
        ),
        BloomNativeCanvasPathCommand(
          elements: [
            BloomNativeCanvasMoveTo(0, 100),
            BloomNativeCanvasLineTo(60, 80),
            BloomNativeCanvasQuadTo(
              controlX: 90,
              controlY: 12,
              x: 120,
              y: 54,
            ),
            BloomNativeCanvasCubicTo(
              control1X: 145,
              control1Y: 12,
              control2X: 175,
              control2Y: 90,
              x: 240,
              y: 10,
            ),
          ],
          strokeColor: const Color(0xff00ff88),
          lineWidth: 3,
        ),
        BloomNativeCanvasTextCommand(
          text: 'Now',
          x: 220,
          y: 108,
          anchor: BloomNativeCanvasTextAnchor.bottomTrailing,
        ),
      ],
    );

    expect(canvas.type, 'canvas');
    expect(canvas.props['width'], 240);
    expect(canvas.props['accessibilityLabel'], 'Revenue sparkline');
    final commands = canvas.props['commands']! as List<Object?>;
    expect(commands.map((command) => (command! as Map)['op']),
        ['rect', 'path', 'text']);
    final path = commands[1]! as Map;
    expect((path['elements'] as List).map((segment) => (segment as Map)['op']),
        ['moveTo', 'lineTo', 'quadTo', 'cubicTo']);
  });

  test('groups scope transforms, clipping and opacity in the wire tree', () {
    final group = BloomNativeCanvasGroup(
      transform: [1, 0, 0, 1, 5, 7],
      opacity: 0.4,
      clipPath: [
        BloomNativeCanvasMoveTo(0, 0),
        BloomNativeCanvasLineTo(40, 0),
        BloomNativeCanvasLineTo(20, 30),
        const BloomNativeCanvasClosePath(),
      ],
      clipFillRule: BloomNativeCanvasFillRule.evenOdd,
      commands: [
        BloomNativeCanvasEllipseCommand(
          x: 0,
          y: 0,
          width: 50,
          height: 50,
          fillColor: const Color(0xffff0000),
        ),
        BloomNativeCanvasClearCommand(x: 5, y: 5, width: 4, height: 4),
      ],
    );
    final encoded = group.toMap();
    expect(encoded['opacity'], 0.4);
    expect(encoded['transform'], [1, 0, 0, 1, 5, 7]);
    expect((encoded['clipPath'] as Map)['fillRule'], 'evenOdd');
    expect(
        (encoded['commands'] as List).map((command) => (command as Map)['op']),
        ['ellipse', 'clear']);
    expect(
      BloomNativeCanvas(commands: [group]).toMap()['type'],
      'canvas',
    );
  });

  test('canvas draws local images and system symbols without URLs', () {
    final commands = [
      BloomNativeCanvasImageCommand(
        assetName: 'Brand/Wordmark',
        bundleIdentifier: 'dev.example.brand',
        x: 0,
        y: 0,
        width: 90,
        height: 24,
      ),
      BloomNativeCanvasSymbolCommand(
        name: 'star.fill',
        x: 96,
        y: 0,
        width: 24,
        height: 24,
        color: const Color(0xffffcc00),
      ),
    ];
    final encoded =
        BloomNativeCanvas(commands: commands).props['commands']! as List;
    expect((encoded[0] as Map)['assetName'], 'Brand/Wordmark');
    expect((encoded[0] as Map).containsKey('url'), isFalse);
    expect((encoded[1] as Map)['name'], 'star.fill');
  });

  test('rejects invalid geometry, paths, paints and unbounded command trees',
      () {
    expect(
      () => BloomNativeCanvasRectCommand(
        x: 0,
        y: 0,
        width: double.infinity,
        height: 3,
        fillColor: const Color(0xff000000),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeCanvasPathCommand(
        elements: [BloomNativeCanvasLineTo(1, 2)],
        strokeColor: const Color(0xff000000),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeCanvasPathCommand(
        elements: [
          BloomNativeCanvasMoveTo(0, 0),
          const BloomNativeCanvasClosePath(),
          const BloomNativeCanvasClosePath(),
        ],
        fillColor: const Color(0xff000000),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeCanvasGroup(
        commands: const [],
        transform: [1, 0, 0, 1, double.nan, 0],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeCanvasGroup(commands: const [], opacity: 1.1),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeCanvas(commands: [
        for (var index = 0; index < 2050; index++)
          BloomNativeCanvasClearCommand(x: 0, y: 0, width: 1, height: 1),
      ]),
      throwsArgumentError,
    );
  });

  test('command classes remain native-tree node props only', () {
    final serialized = BloomNativeTree(
      BloomNativeCanvas(commands: [
        BloomNativeCanvasSymbolCommand(
          name: 'heart.fill',
          x: 0,
          y: 0,
          width: 20,
          height: 20,
        ),
      ]),
    ).root;
    expect(serialized['type'], 'canvas');
    expect(serialized.containsKey('events'), isFalse);
  });
}
