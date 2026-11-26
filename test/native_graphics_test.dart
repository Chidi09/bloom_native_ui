import 'package:bloom_native_ui/src/native/graphics.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/components.dart'
    show BloomNativeAvailabilityIssue;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shape serializes native fill, stroke, and corner configuration', () {
    final shape = BloomNativeGraphics(
      shape: BloomNativeGraphicsShape.unevenRoundedRectangle,
      fill: const BloomNativeMaterialStyle(BloomNativeMaterial.thin),
      stroke: BloomNativeLinearGradient(
        stops: [
          BloomNativeGradientStop(color: const Color(0xff112233), location: 0),
          BloomNativeGradientStop(color: const Color(0xffaabbcc), location: 1),
        ],
        startPoint: BloomNativeUnitPoint.topLeading,
        endPoint: BloomNativeUnitPoint.bottomTrailing,
      ),
      lineWidth: 2.5,
      lineCap: BloomNativeStrokeCap.round,
      lineJoin: BloomNativeStrokeJoin.bevel,
      topLeadingRadius: 18,
      bottomTrailingRadius: 5,
    );
    final props = shape.toMap()['props']! as Map<String, Object?>;
    expect(props['shape'], 'unevenRoundedRectangle');
    expect((props['fill']! as Map)['material'], 'thin');
    expect((props['stroke']! as Map)['kind'], 'linearGradient');
    expect(props['lineWidth'], 2.5);
    expect(props['lineCap'], 'round');
    expect(props['bottomTrailingRadius'], 5);
  });

  test('linear, radial, and angular gradients encode positions and angles', () {
    final stops = [
      BloomNativeGradientStop(color: const Color(0xff000000), location: 0),
      BloomNativeGradientStop(color: const Color(0xffffffff), location: 1),
    ];
    final linear = BloomNativeLinearGradient(
      stops: stops,
      startPoint: BloomNativeUnitPoint(.2, -.1),
      endPoint: BloomNativeUnitPoint(.8, 1.1),
    ).toMap();
    expect(linear['startPoint'], {'x': .2, 'y': -.1});
    expect((linear['stops']! as List).length, 2);
    expect(
      BloomNativeRadialGradient(
        stops: stops,
        startRadius: 3,
        endRadius: 40,
      ).toMap()['endRadius'],
      40,
    );
    expect(
      BloomNativeAngularGradient(stops: stops, startAngle: 45)
          .toMap()['startAngle'],
      45,
    );
  });

  test('mesh gradient validates dimensions and maps every location to a color',
      () {
    final mesh = BloomNativeMeshGradient(
      width: 2,
      height: 2,
      points: const [
        BloomNativeUnitPoint.topLeading,
        BloomNativeUnitPoint.topTrailing,
        BloomNativeUnitPoint.bottomLeading,
        BloomNativeUnitPoint.bottomTrailing,
      ],
      colors: const [
        Color(0xffff0000),
        Color(0xff00ff00),
        Color(0xff0000ff),
        Color(0xffffffff),
      ],
    ).toMap();
    expect(mesh['width'], 2);
    expect((mesh['points']! as List).length, 4);
    expect((mesh['colors']! as List).length, 4);
    expect(mesh['smoothsColors'], isTrue);
  });

  test('availability callback receives the highest style or shape minimum', () {
    final stops = [
      BloomNativeGradientStop(color: const Color(0xff000000), location: 0),
      BloomNativeGradientStop(color: const Color(0xffffffff), location: 1),
    ];
    final mesh = BloomNativeMeshGradient(
      width: 2,
      height: 2,
      points: const [
        BloomNativeUnitPoint.topLeading,
        BloomNativeUnitPoint.topTrailing,
        BloomNativeUnitPoint.bottomLeading,
        BloomNativeUnitPoint.bottomTrailing,
      ],
      colors: const [
        Color(0xff000000),
        Color(0xff000000),
        Color(0xff000000),
        Color(0xff000000),
      ],
    );
    BloomNativeAvailabilityIssue? issue;
    final shape = BloomNativeGraphics(
      shape: BloomNativeGraphicsShape.unevenRoundedRectangle,
      fill: mesh,
      stroke: BloomNativeLinearGradient(stops: stops),
      onUnavailable: (value) => issue = value,
    );
    final tree = BloomNativeTree(shape);
    final props = tree.root['props']! as Map;
    expect(props['minimumIOSVersion'], 18);
    expect(props['hasUnavailableHandler'], isTrue);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'unavailable',
        'value': {
          'feature': 'SwiftUI mesh gradients',
          'minimumOSVersion': '18.0',
          'currentOSVersion': '17.7.0',
          'message': 'SwiftUI mesh gradients requires iOS 18.0 or later.',
        },
      }),
      isTrue,
    );
    expect(issue?.minimumOSVersion, '18.0');
  });

  test('rejects malformed gradients, meshes, and shape styles', () {
    expect(() => BloomNativeUnitPoint(double.nan, 0), throwsArgumentError);
    expect(
      () => BloomNativeGradientStop(
          color: const Color(0xff000000), location: 1.1),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLinearGradient(stops: [
        BloomNativeGradientStop(color: const Color(0xff000000), location: .8),
        BloomNativeGradientStop(color: const Color(0xffffffff), location: .2),
      ]),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeRadialGradient(
        stops: [
          BloomNativeGradientStop(color: const Color(0xff000000), location: 0),
          BloomNativeGradientStop(color: const Color(0xffffffff), location: 1),
        ],
        startRadius: 10,
        endRadius: 4,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMeshGradient(
        width: 2,
        height: 2,
        points: const [BloomNativeUnitPoint.center],
        colors: const [Color(0xff000000)],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMeshGradient(
        width: 2,
        height: 2,
        points: [
          BloomNativeUnitPoint.topLeading,
          BloomNativeUnitPoint.topTrailing,
          BloomNativeUnitPoint.bottomLeading,
          BloomNativeUnitPoint(1.5, 1),
        ],
        colors: const [
          Color(0xff000000),
          Color(0xff000000),
          Color(0xff000000),
          Color(0xff000000),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeGraphics(shape: BloomNativeGraphicsShape.circle),
      throwsArgumentError,
    );
  });
}
