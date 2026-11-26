# Native MapKit views

`BloomNativeMap` renders a real UIKit `MKMapView`. It keeps the original
`onRegionChanged` and `onAnnotationSelected` callbacks, and adds map style,
camera control, built-in UIKit controls, location tracking, points-of-interest
filters, and native polyline, polygon, and circle overlays.

```dart
BloomNativeMap(
  latitude: 37.3349,
  longitude: -122.0090,
  style: BloomNativeMapStyle.hybrid,
  cameraPitch: 40,
  cameraHeading: 20,
  cameraDistance: 1800,
  showsCompass: true,
  showsScale: true,
  showsZoomControls: true,
  showsTraffic: true,
  pointOfInterestFilter: const BloomNativeMapPointOfInterestFilter.categories(
    [BloomNativeMapPointOfInterest.cafe, BloomNativeMapPointOfInterest.park],
  ),
  overlays: const [
    BloomNativeMapPolyline(
      id: 'walk',
      coordinates: [
        BloomNativeMapCoordinate(latitude: 37.3349, longitude: -122.0090),
        BloomNativeMapCoordinate(latitude: 37.3360, longitude: -122.0070),
      ],
      strokeColor: '#007AFF',
      lineWidth: 5,
    ),
  ],
)
```

Overlay IDs must be unique across both annotations and overlays. Rebuild with a
changed geometry to replace an overlay; unchanged IDs and geometry retain their
native overlay instance. Colors accept `#RRGGBB` and `#AARRGGBB`. Polyline and
polygon coordinates use WGS-84 decimal degrees. Circle radii and camera
distances use meters.

The map starts from its center and span. Camera pitch, heading, and distance
are optional; leaving all three unset lets MapKit handle gestures and preserves
the live region when Flutter rebuilds for unrelated state or echoes a region
event. Camera settings are only reapplied when those settings change or Dart
requests a genuinely different region. Native pan, zoom, and heading changes
survive their controlled region echoes. A programmatic region change keeps the
configured camera pitch, heading, and distance. Supply one or more camera
options to enable explicit camera positioning.

## User location and authorization

User location is off by default. Add `NSLocationWhenInUseUsageDescription` to
the host app's Info.plist and set `requestsLocationAuthorization: true` to ask
for access. Bloom checks for that purpose string before prompting. Set
`showsUserLocation: true` to display the location after access is granted;
choose `userTrackingMode` to follow the location or heading. Authorization
changes arrive through `onLocationAuthorizationChanged`. A denied or missing
authorization is reported through `onError`. The map never requests access
unless the explicit request option is enabled. The MapKit user-tracking button
stays hidden and inactive until authorization is available, so it cannot
implicitly initiate a permission prompt.

## Look Around

```dart
BloomNativeLookAroundPreview(
  latitude: 37.3349,
  longitude: -122.0090,
  allowsNavigation: true,
  showsRoadLabels: true,
  onLoadingChanged: (loading) {},
  onError: (error) {},
)
```

Look Around requires iOS 16 or later and available imagery. Loading and
unavailable imagery are reported through callbacks. Moving the preview to a
different coordinate cancels its prior scene request. This view uses a fixed
coordinate and does not require device location permission.

The map package provides rendering overlays only; it does not request routing
directions or make a server-side directions service.
