import 'package:flutter/foundation.dart';

import 'node.dart';

/// Native MapKit map presentation. `standard` is the normal road map.
enum BloomNativeMapStyle {
  standard,
  mutedStandard,
  satellite,
  hybrid,
  satelliteFlyover,
  hybridFlyover,
}

/// Tracking behavior after the app has location authorization.
enum BloomNativeMapUserTrackingMode { none, follow, followWithHeading }

/// Point of interest categories supported by MapKit filters.
enum BloomNativeMapPointOfInterest {
  animalService,
  airport,
  amusementPark,
  aquarium,
  atm,
  automotiveRepair,
  bakery,
  bank,
  baseball,
  basketball,
  beach,
  beauty,
  bowling,
  brewery,
  cafe,
  campground,
  carRental,
  castle,
  conventionCenter,
  distillery,
  evCharger,
  fairground,
  fireStation,
  fishing,
  fitnessCenter,
  foodMarket,
  fortress,
  gasStation,
  golf,
  goKart,
  hiking,
  hospital,
  hotel,
  kayaking,
  landmark,
  laundry,
  library,
  mailbox,
  marina,
  miniGolf,
  movieTheater,
  museum,
  musicVenue,
  nationalMonument,
  nationalPark,
  nightlife,
  park,
  parking,
  pharmacy,
  planetarium,
  police,
  postOffice,
  publicTransport,
  restaurant,
  restroom,
  rockClimbing,
  rvPark,
  school,
  skatePark,
  skating,
  skiing,
  soccer,
  spa,
  stadium,
  store,
  surfing,
  swimming,
  tennis,
  theater,
  university,
  volleyball,
  winery,
  zoo,
}

enum BloomNativeLocationAuthorization {
  notDetermined,
  restricted,
  denied,
  authorizedWhenInUse,
  authorizedAlways,
  unknown,
}

/// A MapKit line, polygon, or circle overlay with stable identity.
@immutable
abstract class BloomNativeMapOverlay {
  const BloomNativeMapOverlay({
    required this.id,
    this.strokeColor = '#007AFF',
    this.fillColor,
    this.lineWidth = 3,
    this.fillOpacity = 0.2,
  });

  final String id;
  final String strokeColor;
  final String? fillColor;
  final double lineWidth;
  final double fillOpacity;

  String get kind;
  List<Map<String, double>> get points;

  Map<String, Object?> toMap() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }
    _checkColor(strokeColor, 'strokeColor');
    if (fillColor != null) _checkColor(fillColor!, 'fillColor');
    if (!lineWidth.isFinite || lineWidth < 0) {
      throw ArgumentError.value(
          lineWidth, 'lineWidth', 'Must be finite and non-negative.');
    }
    if (!fillOpacity.isFinite || fillOpacity < 0 || fillOpacity > 1) {
      throw ArgumentError.value(
          fillOpacity, 'fillOpacity', 'Must be in the range 0...1.');
    }
    for (final point in points) {
      _checkCoordinate(point['latitude']!, -90, 90, 'latitude');
      _checkCoordinate(point['longitude']!, -180, 180, 'longitude');
    }
    return {
      'id': id,
      'kind': kind,
      'points': points,
      'strokeColor': strokeColor,
      'fillColor': fillColor ?? strokeColor,
      'lineWidth': lineWidth,
      'fillOpacity': fillOpacity,
    };
  }
}

@immutable
class BloomNativeMapPolyline extends BloomNativeMapOverlay {
  const BloomNativeMapPolyline({
    required super.id,
    required this.coordinates,
    super.strokeColor,
    super.lineWidth,
  });

  final List<BloomNativeMapCoordinate> coordinates;
  @override
  String get kind => 'polyline';
  @override
  List<Map<String, double>> get points =>
      [for (final point in coordinates) point.toMap()];

  @override
  Map<String, Object?> toMap() {
    if (coordinates.length < 2) {
      throw ArgumentError('A polyline needs at least two coordinates.');
    }
    return super.toMap();
  }
}

@immutable
class BloomNativeMapPolygon extends BloomNativeMapOverlay {
  const BloomNativeMapPolygon({
    required super.id,
    required this.coordinates,
    super.strokeColor,
    super.fillColor,
    super.lineWidth,
    super.fillOpacity,
  });

  final List<BloomNativeMapCoordinate> coordinates;
  @override
  String get kind => 'polygon';
  @override
  List<Map<String, double>> get points =>
      [for (final point in coordinates) point.toMap()];

  @override
  Map<String, Object?> toMap() {
    if (coordinates.length < 3) {
      throw ArgumentError('A polygon needs at least three coordinates.');
    }
    return super.toMap();
  }
}

@immutable
class BloomNativeMapCircle extends BloomNativeMapOverlay {
  const BloomNativeMapCircle({
    required super.id,
    required this.center,
    required this.radius,
    super.strokeColor,
    super.fillColor,
    super.lineWidth,
    super.fillOpacity,
  });

  final BloomNativeMapCoordinate center;
  final double radius;
  @override
  String get kind => 'circle';
  @override
  List<Map<String, double>> get points => [center.toMap()];

  @override
  Map<String, Object?> toMap() {
    if (!radius.isFinite || radius <= 0) {
      throw ArgumentError.value(
          radius, 'radius', 'Must be finite and positive.');
    }
    return {...super.toMap(), 'radius': radius};
  }
}

@immutable
class BloomNativeMapCoordinate {
  const BloomNativeMapCoordinate(
      {required this.latitude, required this.longitude});
  final double latitude;
  final double longitude;

  Map<String, double> toMap() {
    _checkCoordinate(latitude, -90, 90, 'latitude');
    _checkCoordinate(longitude, -180, 180, 'longitude');
    return {'latitude': latitude, 'longitude': longitude};
  }
}

/// A native Look Around street-level preview for a coordinate.
///
/// Look Around imagery is available only in supported areas and requires
/// iOS 16 or later. No location permission is needed for a fixed coordinate.
class BloomNativeLookAroundPreview extends BloomNativeNode {
  BloomNativeLookAroundPreview({
    super.key,
    required double latitude,
    required double longitude,
    bool allowsNavigation = true,
    bool showsRoadLabels = true,
    ValueChanged<bool>? onLoadingChanged,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.lookAround',
          props: {
            'latitude': latitude,
            'longitude': longitude,
            'allowsNavigation': allowsNavigation,
            'showsRoadLabels': showsRoadLabels,
          },
          events: {
            if (onLoadingChanged != null)
              'loading': (value) {
                if (value is bool) onLoadingChanged(value);
              },
            if (onError != null) 'error': (value) => onError(_mapValue(value)),
          },
        ) {
    _checkCoordinate(latitude, -90, 90, 'latitude');
    _checkCoordinate(longitude, -180, 180, 'longitude');
  }
}

void _checkCoordinate(
    double value, double minimum, double maximum, String name) {
  if (!value.isFinite || value < minimum || value > maximum) {
    throw ArgumentError.value(
        value, name, 'Must be a finite WGS-84 coordinate.');
  }
}

void _checkColor(String value, String name) {
  final normalized = value.startsWith('#') ? value.substring(1) : value;
  if ((normalized.length != 6 && normalized.length != 8) ||
      int.tryParse(normalized, radix: 16) == null) {
    throw ArgumentError.value(value, name, 'Expected #RRGGBB or #AARRGGBB.');
  }
}

Map<String, Object?> _mapValue(Object? value) => value is Map
    ? {
        for (final entry in value.entries)
          if (entry.key is String && entry.value != null)
            entry.key as String: entry.value,
      }
    : const {};
