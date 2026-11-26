import 'package:bloom_native_ui/src/native/maps.dart';
import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/system_views.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('map serializes MapKit configuration and legacy compatible props', () {
    final map = BloomNativeMap(
      latitude: 37.3,
      longitude: -122.0,
      style: BloomNativeMapStyle.hybrid,
      cameraPitch: 35,
      cameraHeading: 70,
      cameraDistance: 1600,
      showsCompass: true,
      showsScale: true,
      showsTraffic: true,
      showsBuildings: false,
      pointOfInterestFilter:
          const BloomNativeMapPointOfInterestFilter.categories(
        [
          BloomNativeMapPointOfInterest.cafe,
          BloomNativeMapPointOfInterest.park
        ],
      ),
      annotations: const [
        BloomNativeMapAnnotation(id: 'pin', latitude: 37.3, longitude: -122),
      ],
      overlays: const [
        BloomNativeMapPolyline(
          id: 'route',
          coordinates: [
            BloomNativeMapCoordinate(latitude: 37.3, longitude: -122),
            BloomNativeMapCoordinate(latitude: 37.31, longitude: -122.01),
          ],
        ),
        BloomNativeMapPolygon(
          id: 'area',
          coordinates: [
            BloomNativeMapCoordinate(latitude: 37.3, longitude: -122),
            BloomNativeMapCoordinate(latitude: 37.31, longitude: -122),
            BloomNativeMapCoordinate(latitude: 37.31, longitude: -122.01),
          ],
          fillColor: '#FF0000',
        ),
        BloomNativeMapCircle(
          id: 'radius',
          center: BloomNativeMapCoordinate(latitude: 37.3, longitude: -122),
          radius: 250,
        ),
      ],
    );
    final root = BloomNativeTree(map).root;
    final props = root['props'] as Map;
    const codec = StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(root)), root);
    expect(root['type'], 'system.map');
    expect(props['style'], 'hybrid');
    expect(props['cameraPitch'], 35);
    expect(props['cameraHeading'], 70);
    expect(props['cameraDistance'], 1600);
    expect(props['latitude'], 37.3);
    expect(props['longitude'], -122.0);
    expect(props['poiMode'], 'categories');
    expect(props['poiCategories'], ['cafe', 'park']);
    expect((props['annotations'] as List).single['id'], 'pin');
    expect((props['overlays'] as List).map((item) => item['kind']),
        ['polyline', 'polygon', 'circle']);
  });

  test('location authorization request is opt in and events are typed', () {
    var status = BloomNativeLocationAuthorization.unknown;
    final tree = BloomNativeTree(BloomNativeMap(
      latitude: 0,
      longitude: 0,
      onLocationAuthorizationChanged: (value) => status = value,
    ));
    expect(
        (tree.root['props'] as Map)['requestsLocationAuthorization'], isFalse);
    expect((tree.root['props'] as Map).containsKey('cameraPitch'), isFalse);
    expect((tree.root['props'] as Map).containsKey('cameraHeading'), isFalse);
    expect((tree.root['props'] as Map).containsKey('cameraDistance'), isFalse);
    tree.dispatch({
      'id': 'root',
      'name': 'locationAuthorization',
      'value': 'authorizedWhenInUse',
    });
    expect(status, BloomNativeLocationAuthorization.authorizedWhenInUse);
    tree.dispatch({
      'id': 'root',
      'name': 'locationAuthorization',
      'value': 3,
    });
    expect(status, BloomNativeLocationAuthorization.authorizedWhenInUse);
  });

  test('camera fields are sent only when a camera option is selected', () {
    final tree = BloomNativeTree(BloomNativeMap(
      latitude: 12,
      longitude: 34,
      cameraPitch: 40,
    ));
    final props = tree.root['props'] as Map;
    expect(props['cameraPitch'], 40);
    expect(props.containsKey('cameraHeading'), isFalse);
    expect(props.containsKey('cameraDistance'), isFalse);
  });

  test('region echoes leave explicit camera options unchanged', () {
    BloomNativeMap mapAt(BloomNativeMapRegion region) => BloomNativeMap(
          latitude: region.latitude,
          longitude: region.longitude,
          latitudeDelta: region.latitudeDelta,
          longitudeDelta: region.longitudeDelta,
          cameraPitch: 42,
          cameraHeading: 18,
          cameraDistance: 2200,
        );

    const region = BloomNativeMapRegion(
      latitude: 37.3349,
      longitude: -122.009,
      latitudeDelta: 0.02,
      longitudeDelta: 0.02,
    );
    const panEcho = BloomNativeMapRegion(
      latitude: 37.336,
      longitude: -122.007,
      latitudeDelta: 0.018,
      longitudeDelta: 0.018,
    );
    final before = BloomNativeTree(mapAt(region)).root['props'] as Map;
    final echo = BloomNativeTree(mapAt(panEcho)).root['props'] as Map;
    expect(echo['latitude'], panEcho.latitude);
    expect(echo['longitude'], panEcho.longitude);
    expect(echo['cameraPitch'], before['cameraPitch']);
    expect(echo['cameraHeading'], before['cameraHeading']);
    expect(echo['cameraDistance'], before['cameraDistance']);
  });

  test('map rejects invalid camera, tracking, overlay identity and geometry',
      () {
    expect(
      () => BloomNativeMap(latitude: 0, longitude: 0, cameraPitch: 91),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMap(
        latitude: 0,
        longitude: 0,
        showsUserLocation: false,
        userTrackingMode: BloomNativeMapUserTrackingMode.follow,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMap(
        latitude: 0,
        longitude: 0,
        overlays: const [
          BloomNativeMapPolyline(
            id: 'invalid',
            coordinates: [
              BloomNativeMapCoordinate(latitude: 1, longitude: 1),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('Look Around validates coordinates and emits typed request events', () {
    var loading = false;
    Map<String, Object?>? error;
    final tree = BloomNativeTree(BloomNativeLookAroundPreview(
      latitude: 37.3,
      longitude: -122,
      allowsNavigation: false,
      onLoadingChanged: (value) => loading = value,
      onError: (value) => error = value,
    ));
    expect(tree.root['type'], 'system.lookAround');
    expect((tree.root['props'] as Map)['allowsNavigation'], isFalse);
    tree.dispatch({'id': 'root', 'name': 'loading', 'value': true});
    tree.dispatch({
      'id': 'root',
      'name': 'error',
      'value': {'code': 'look_around_unavailable'},
    });
    expect(loading, isTrue);
    expect(error?['code'], 'look_around_unavailable');
    expect(
      () => BloomNativeLookAroundPreview(latitude: 91, longitude: 0),
      throwsArgumentError,
    );
  });
}
