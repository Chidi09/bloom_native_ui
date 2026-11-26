import 'package:bloom_native_ui/src/native/charts_3d.dart';
import 'package:bloom_native_ui/src/native/components.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('3D numeric mark payloads are finite and codec-safe', () {
    final node = BloomNativeChart3D(
      accessibilityLabel: 'Terrain samples',
      xAxisLabel: 'Longitude',
      yAxisLabel: 'Elevation',
      zAxisLabel: 'Latitude',
      xDomain: [-180, 180],
      yDomain: [-500, 9000],
      zDomain: [-90, 90],
      data: [
        BloomNativeChart3DDatum(
          mark: BloomNativeChart3DMarkKind.point,
          x: 12,
          y: 120,
          z: 44,
          series: 'North',
        ),
        BloomNativeChart3DDatum(
          mark: BloomNativeChart3DMarkKind.rule,
          x: 10,
          y: 100,
          z: 40,
        ),
        BloomNativeChart3DDatum(
          mark: BloomNativeChart3DMarkKind.rectangle,
          x: 11,
          y: 110,
          z: 41,
        ),
      ],
    );
    final encoded = node.toMap();
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(encoded)),
      encoded,
    );
    expect(encoded['type'], 'chart3d');
    expect((encoded['props'] as Map)['data'], hasLength(3));
    expect((encoded['props'] as Map)['zDomain'], [-90, 90]);
  });

  test('camera pose callbacks preserve arbitrary finite SDK angles', () {
    BloomNativeChart3DCameraPose? pose;
    final tree = BloomNativeTree(BloomNativeChart3D(
      accessibilityLabel: 'Cloud',
      data: const [],
      onCameraPoseChanged: (value) => pose = value,
    ));
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'cameraPoseChanged',
        'value': {'azimuthDegrees': 37.5, 'inclinationDegrees': -18.25},
      }),
      isTrue,
    );
    expect(pose?.azimuthDegrees, 37.5);
    expect(pose?.inclinationDegrees, -18.25);
    tree.dispatch({
      'id': 'root',
      'name': 'cameraPoseChanged',
      'value': {'azimuthDegrees': double.infinity, 'inclinationDegrees': 0},
    });
    expect(pose?.azimuthDegrees, 37.5);
  });

  test('custom camera poses are sent as finite degrees', () {
    final node = BloomNativeChart3D(
      accessibilityLabel: 'Cloud',
      cameraPose: BloomNativeChart3DCameraPose(
        azimuthDegrees: 22,
        inclinationDegrees: 41,
      ),
      data: const [],
    );
    expect((node.toMap()['props'] as Map)['cameraPose'], {
      'azimuthDegrees': 22,
      'inclinationDegrees': 41,
    });
  });

  test('iOS 26 availability events preserve a typed report', () {
    BloomNativeAvailabilityIssue? issue;
    final tree = BloomNativeTree(BloomNativeChart3D(
      accessibilityLabel: 'Point cloud',
      data: const [],
      onUnavailable: (value) => issue = value,
    ));
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'unavailable',
        'value': {
          'feature': 'Swift Charts Chart3D',
          'minimumOSVersion': '26.0',
          'currentOSVersion': '25.7.1',
          'message': 'Swift Charts Chart3D requires iOS 26.0 or later.',
        },
      }),
      isTrue,
    );
    expect(issue?.minimumOSVersion, '26.0');
  });

  test('finite domains and a complete bounded surface grid are required', () {
    expect(
      () => BloomNativeChart3D(
        accessibilityLabel: 'Bad domain',
        data: const [],
        xDomain: [double.nan, 3],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart3DDatum(
        mark: BloomNativeChart3DMarkKind.point,
        x: 0,
        y: double.infinity,
        z: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart3DCameraPose(
        azimuthDegrees: double.nan,
        inclinationDegrees: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart3D(
        accessibilityLabel: 'Incomplete surface',
        data: const [],
        surface: const [
          BloomNativeChart3DSurfaceSample(x: 0, z: 0, y: 0),
          BloomNativeChart3DSurfaceSample(x: 1, z: 0, y: 1),
          BloomNativeChart3DSurfaceSample(x: 0, z: 1, y: 1),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart3D(
        accessibilityLabel: 'Signed zero surface',
        data: const [],
        surface: const [
          BloomNativeChart3DSurfaceSample(x: -0.0, z: 0, y: 0),
          BloomNativeChart3DSurfaceSample(x: 0.0, z: 0, y: 1),
          BloomNativeChart3DSurfaceSample(x: -0.0, z: 1, y: 2),
          BloomNativeChart3DSurfaceSample(x: 0.0, z: 1, y: 3),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('a complete surface grid is represented as real 3D samples', () {
    final node = BloomNativeChart3D(
      accessibilityLabel: 'Bilinear hill and observed point',
      data: [
        BloomNativeChart3DDatum(
            mark: BloomNativeChart3DMarkKind.point, x: 0.5, y: 1, z: 0.5)
      ],
      surface: const [
        BloomNativeChart3DSurfaceSample(x: 0, z: 0, y: 0),
        BloomNativeChart3DSurfaceSample(x: 1, z: 0, y: 1),
        BloomNativeChart3DSurfaceSample(x: 0, z: 1, y: 1),
        BloomNativeChart3DSurfaceSample(x: 1, z: 1, y: 2),
      ],
    );
    expect((node.toMap()['props'] as Map)['surface'], hasLength(4));
    expect((node.toMap()['props'] as Map)['data'], hasLength(1));
  });
}
