import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const MapsCatalogApp()));
}

class MapsCatalogApp extends StatelessWidget {
  const MapsCatalogApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Native MapKit catalog',
        theme: ThemeData(colorSchemeSeed: const Color(0xff1769aa)),
        home: const MapsCatalogPage(),
      );
}

class MapsCatalogPage extends StatefulWidget {
  const MapsCatalogPage({super.key});

  @override
  State<MapsCatalogPage> createState() => _MapsCatalogPageState();
}

class _MapsCatalogPageState extends State<MapsCatalogPage> {
  BloomNativeMapStyle _style = BloomNativeMapStyle.standard;
  BloomNativeMapRegion _region = const BloomNativeMapRegion(
    latitude: 37.3349,
    longitude: -122.0090,
    latitudeDelta: 0.025,
    longitudeDelta: 0.025,
  );
  bool _showCamera = false;
  bool _showTraffic = false;
  bool _showControls = true;
  bool _requestLocation = false;
  String _status = 'Location is off. Enable it only with a usage description.';

  @override
  Widget build(BuildContext context) {
    final origin = BloomNativeMapCoordinate(
      latitude: _region.latitude,
      longitude: _region.longitude,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Native MapKit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_status, key: const ValueKey('map-status')),
          DropdownButtonFormField<BloomNativeMapStyle>(
            key: const ValueKey('map-style'),
            initialValue: _style,
            decoration: const InputDecoration(labelText: 'Map style'),
            items: [
              for (final style in BloomNativeMapStyle.values)
                DropdownMenuItem(value: style, child: Text(style.name)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _style = value);
            },
          ),
          SwitchListTile(
            key: const ValueKey('map-camera-toggle'),
            title: const Text('3D camera'),
            value: _showCamera,
            onChanged: (value) => setState(() => _showCamera = value),
          ),
          SwitchListTile(
            key: const ValueKey('map-traffic-toggle'),
            title: const Text('Traffic'),
            value: _showTraffic,
            onChanged: (value) => setState(() => _showTraffic = value),
          ),
          SwitchListTile(
            key: const ValueKey('map-controls-toggle'),
            title: const Text('Map controls'),
            value: _showControls,
            onChanged: (value) => setState(() => _showControls = value),
          ),
          SwitchListTile(
            key: const ValueKey('map-location-toggle'),
            title: const Text('Request location access'),
            subtitle: const Text(
              'Requires NSLocationWhenInUseUsageDescription in the host app.',
            ),
            value: _requestLocation,
            onChanged: (value) => setState(() => _requestLocation = value),
          ),
          SizedBox(
            height: 430,
            child: BloomNativeView(
              key: const ValueKey('native-map-host'),
              fallback: const Center(child: Text('MapKit preview is iOS only')),
              child: BloomNativeMap(
                latitude: _region.latitude,
                longitude: _region.longitude,
                latitudeDelta: _region.latitudeDelta,
                longitudeDelta: _region.longitudeDelta,
                style: _style,
                cameraPitch: _showCamera ? 48 : null,
                cameraHeading: _showCamera ? 24 : null,
                cameraDistance: _showCamera ? 1800 : null,
                showsCompass: _showControls,
                showsScale: _showControls,
                showsZoomControls: _showControls,
                showsPitchControl: _showControls,
                showsTraffic: _showTraffic,
                showsBuildings: true,
                showsUserLocation: _requestLocation,
                requestsLocationAuthorization: _requestLocation,
                userTrackingMode: _requestLocation
                    ? BloomNativeMapUserTrackingMode.follow
                    : BloomNativeMapUserTrackingMode.none,
                annotations: [
                  BloomNativeMapAnnotation(
                    id: 'apple-park',
                    latitude: 37.3349,
                    longitude: -122.0090,
                    title: 'Apple Park',
                    subtitle: 'Cupertino, California',
                  ),
                ],
                overlays: [
                  BloomNativeMapPolyline(
                    id: 'walking-line',
                    coordinates: [
                      origin,
                      const BloomNativeMapCoordinate(
                        latitude: 37.3370,
                        longitude: -122.0068,
                      ),
                    ],
                    strokeColor: '#1769AA',
                    lineWidth: 5,
                  ),
                  BloomNativeMapPolygon(
                    id: 'sample-area',
                    coordinates: [
                      const BloomNativeMapCoordinate(
                        latitude: 37.3322,
                        longitude: -122.0112,
                      ),
                      const BloomNativeMapCoordinate(
                        latitude: 37.3334,
                        longitude: -122.0068,
                      ),
                      const BloomNativeMapCoordinate(
                        latitude: 37.3308,
                        longitude: -122.0075,
                      ),
                    ],
                    strokeColor: '#D45500',
                    fillColor: '#55D45500',
                  ),
                  BloomNativeMapCircle(
                    id: 'sample-radius',
                    center: origin,
                    radius: 300,
                    strokeColor: '#7A35B8',
                    fillColor: '#337A35B8',
                  ),
                ],
                onRegionChanged: (region) {
                  setState(() {
                    _region = region;
                    _status = 'Map region updated';
                  });
                },
                onLocationAuthorizationChanged: (status) {
                  setState(
                      () => _status = 'Location authorization: ${status.name}');
                },
                onAnnotationSelected: (id) {
                  setState(() => _status = 'Selected annotation: $id');
                },
                onError: (error) {
                  setState(() => _status = 'Map error: ${error['code']}');
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Look Around', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SizedBox(
            height: 260,
            child: BloomNativeView(
              key: const ValueKey('look-around-host'),
              fallback: const Center(
                child: Text('Look Around preview is iOS 16 or later'),
              ),
              child: BloomNativeLookAroundPreview(
                latitude: 37.3349,
                longitude: -122.0090,
                onLoadingChanged: (loading) {
                  if (loading) setState(() => _status = 'Loading Look Around');
                },
                onError: (error) {
                  setState(() => _status = 'Look Around: ${error['code']}');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
