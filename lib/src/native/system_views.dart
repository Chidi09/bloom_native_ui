import 'package:flutter/foundation.dart';

import '../capabilities.dart';
import 'maps.dart';
import 'node.dart';

Map<String, Object?> _fileResult(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value != null)
        entry.key as String: entry.value,
  };
}

/// A native WebKit browser view. Only HTTP and HTTPS URLs are loaded.
class BloomNativeWebView extends BloomNativeNode {
  BloomNativeWebView({
    super.key,
    required Uri url,
    bool findNavigatorPresented = false,
    bool contentBackgroundHidden = false,
    bool magnificationGesturesEnabled = true,
    bool linkPreviewsEnabled = true,
    bool allowsBackForwardNavigationGestures = true,
    ValueChanged<Uri>? onNavigation,
    ValueChanged<bool>? onLoadingChanged,
    ValueChanged<String>? onTitleChanged,
    ValueChanged<bool>? onFindNavigatorChanged,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.webView',
          props: {
            'url': url.toString(),
            'findNavigatorPresented': findNavigatorPresented,
            'contentBackgroundHidden': contentBackgroundHidden,
            'magnificationGesturesEnabled': magnificationGesturesEnabled,
            'linkPreviewsEnabled': linkPreviewsEnabled,
            'allowsBackForwardNavigationGestures':
                allowsBackForwardNavigationGestures,
          },
          events: {
            if (onNavigation != null)
              'navigation': (value) {
                if (value is String) {
                  final uri = Uri.tryParse(value);
                  if (uri != null) onNavigation(uri);
                }
              },
            if (onLoadingChanged != null)
              'loading': (value) {
                if (value is bool) onLoadingChanged(value);
              },
            if (onTitleChanged != null)
              'title': (value) {
                if (value is String) onTitleChanged(value);
              },
            if (onFindNavigatorChanged != null)
              'findNavigator': (value) {
                if (value is bool) onFindNavigatorChanged(value);
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    if (!_isWebScheme(url)) {
      throw ArgumentError.value(
          url, 'url', 'Only HTTP and HTTPS URLs are supported.');
    }
  }
}

bool _isWebScheme(Uri value) =>
    (value.scheme == 'https' || value.scheme == 'http') &&
    value.host.isNotEmpty;

bool _isShareItem(Object? item) {
  if (item is String) return true;
  if (item is! Map<String, Object?>) return false;
  final text = item['text'];
  final rawUrl = item['url'];
  if (text is String) return true;
  if (rawUrl is! String) return false;
  final url = Uri.tryParse(rawUrl);
  return url != null &&
      (_isWebScheme(url) ||
          (url.isScheme('file') &&
              url.host.isEmpty &&
              url.path.startsWith('/')));
}

/// A native MapKit map. Coordinates are WGS-84 decimal degrees.
class BloomNativeMap extends BloomNativeNode {
  BloomNativeMap({
    super.key,
    required double latitude,
    required double longitude,
    double latitudeDelta = 0.08,
    double longitudeDelta = 0.08,
    BloomNativeMapStyle style = BloomNativeMapStyle.standard,
    double? cameraPitch,
    double? cameraHeading,
    double? cameraDistance,
    List<BloomNativeMapAnnotation> annotations = const [],
    List<BloomNativeMapOverlay> overlays = const [],
    BloomNativeMapPointOfInterestFilter pointOfInterestFilter =
        const BloomNativeMapPointOfInterestFilter.all(),
    bool showsCompass = true,
    bool showsScale = false,
    bool showsZoomControls = false,
    bool showsPitchControl = false,
    bool showsTraffic = false,
    bool showsBuildings = true,
    bool showsUserLocation = false,
    bool requestsLocationAuthorization = false,
    BloomNativeMapUserTrackingMode userTrackingMode =
        BloomNativeMapUserTrackingMode.none,
    ValueChanged<String>? onAnnotationSelected,
    ValueChanged<BloomNativeMapRegion>? onRegionChanged,
    ValueChanged<BloomNativeLocationAuthorization>?
        onLocationAuthorizationChanged,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.map',
          props: {
            'latitude': latitude,
            'longitude': longitude,
            'latitudeDelta': latitudeDelta,
            'longitudeDelta': longitudeDelta,
            'style': style.name,
            'cameraPitch': cameraPitch,
            'cameraHeading': cameraHeading,
            'cameraDistance': cameraDistance,
            'annotations': [for (final value in annotations) value.toMap()],
            'overlays': [for (final value in overlays) value.toMap()],
            'poiMode': pointOfInterestFilter.mode.name,
            'poiCategories': pointOfInterestFilter.categories
                .map((value) => value.name)
                .toList(),
            'showsCompass': showsCompass,
            'showsScale': showsScale,
            'showsZoomControls': showsZoomControls,
            'showsPitchControl': showsPitchControl,
            'showsTraffic': showsTraffic,
            'showsBuildings': showsBuildings,
            'showsUserLocation': showsUserLocation,
            'requestsLocationAuthorization': requestsLocationAuthorization,
            'userTrackingMode': userTrackingMode.name,
          },
          events: {
            if (onAnnotationSelected != null)
              'select': (value) {
                if (value is String) onAnnotationSelected(value);
              },
            if (onRegionChanged != null)
              'region': (value) {
                if (value is! Map) return;
                final latitude = value['latitude'];
                final longitude = value['longitude'];
                final latitudeDelta = value['latitudeDelta'];
                final longitudeDelta = value['longitudeDelta'];
                if (latitude is num &&
                    longitude is num &&
                    latitudeDelta is num &&
                    longitudeDelta is num &&
                    latitude.toDouble().isFinite &&
                    longitude.toDouble().isFinite &&
                    latitudeDelta.toDouble().isFinite &&
                    longitudeDelta.toDouble().isFinite &&
                    latitude >= -90 &&
                    latitude <= 90 &&
                    longitude >= -180 &&
                    longitude <= 180 &&
                    latitudeDelta > 0 &&
                    latitudeDelta <= 180 &&
                    longitudeDelta > 0 &&
                    longitudeDelta <= 360) {
                  onRegionChanged(BloomNativeMapRegion(
                    latitude: latitude.toDouble(),
                    longitude: longitude.toDouble(),
                    latitudeDelta: latitudeDelta.toDouble(),
                    longitudeDelta: longitudeDelta.toDouble(),
                  ));
                }
              },
            if (onLocationAuthorizationChanged != null)
              'locationAuthorization': (value) {
                if (value is String) {
                  onLocationAuthorizationChanged(
                    BloomNativeLocationAuthorization.values.firstWhere(
                      (item) => item.name == value,
                      orElse: () => BloomNativeLocationAuthorization.unknown,
                    ),
                  );
                }
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    _checkCoordinate(latitude, -90, 90, 'latitude');
    _checkCoordinate(longitude, -180, 180, 'longitude');
    if (!latitudeDelta.isFinite ||
        !longitudeDelta.isFinite ||
        latitudeDelta <= 0 ||
        latitudeDelta > 180 ||
        longitudeDelta <= 0 ||
        longitudeDelta > 360) {
      throw ArgumentError(
          'Map coordinate deltas must be positive and in range.');
    }
    final ids = annotations.map((value) => value.id).toSet();
    final overlayIds = overlays.map((value) => value.id).toSet();
    if (ids.length != annotations.length ||
        overlayIds.length != overlays.length ||
        ids.intersection(overlayIds).isNotEmpty) {
      throw ArgumentError('Map annotation and overlay ids must be unique.');
    }
    if ((cameraPitch != null &&
            (!cameraPitch.isFinite || cameraPitch < 0 || cameraPitch > 90)) ||
        (cameraHeading != null &&
            (!cameraHeading.isFinite ||
                cameraHeading < 0 ||
                cameraHeading >= 360)) ||
        (cameraDistance != null &&
            (!cameraDistance.isFinite || cameraDistance <= 0))) {
      throw ArgumentError('Map camera pitch, heading, or distance is invalid.');
    }
    if (userTrackingMode != BloomNativeMapUserTrackingMode.none &&
        !showsUserLocation) {
      throw ArgumentError('User tracking requires showsUserLocation: true.');
    }
    if (pointOfInterestFilter.mode ==
            BloomNativeMapPointOfInterestFilterMode.categories &&
        pointOfInterestFilter.categories.isEmpty) {
      throw ArgumentError(
          'A categories POI filter needs at least one category.');
    }
    if (pointOfInterestFilter.categories.toSet().length !=
        pointOfInterestFilter.categories.length) {
      throw ArgumentError('POI categories must be unique.');
    }
  }
}

enum BloomNativeMapPointOfInterestFilterMode { all, none, categories }

@immutable
class BloomNativeMapPointOfInterestFilter {
  const BloomNativeMapPointOfInterestFilter.all()
      : mode = BloomNativeMapPointOfInterestFilterMode.all,
        categories = const [];
  const BloomNativeMapPointOfInterestFilter.none()
      : mode = BloomNativeMapPointOfInterestFilterMode.none,
        categories = const [];
  const BloomNativeMapPointOfInterestFilter.categories(this.categories)
      : mode = BloomNativeMapPointOfInterestFilterMode.categories;

  final BloomNativeMapPointOfInterestFilterMode mode;
  final List<BloomNativeMapPointOfInterest> categories;
}

class BloomNativeMapRegion {
  const BloomNativeMapRegion({
    required this.latitude,
    required this.longitude,
    required this.latitudeDelta,
    required this.longitudeDelta,
  });

  final double latitude;
  final double longitude;
  final double latitudeDelta;
  final double longitudeDelta;

  @override
  bool operator ==(Object other) =>
      other is BloomNativeMapRegion &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      latitudeDelta == other.latitudeDelta &&
      longitudeDelta == other.longitudeDelta;

  @override
  int get hashCode => Object.hash(
        latitude,
        longitude,
        latitudeDelta,
        longitudeDelta,
      );
}

void _checkCoordinate(double value, double min, double max, String name) {
  if (!value.isFinite || value < min || value > max) {
    throw ArgumentError.value(
        value, name, 'Must be a finite WGS-84 coordinate.');
  }
}

class BloomNativeMapAnnotation {
  const BloomNativeMapAnnotation({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.title,
    this.subtitle,
  });

  final String id;
  final double latitude;
  final double longitude;
  final String? title;
  final String? subtitle;

  Map<String, Object?> toMap() {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'Must not be empty.');
    _checkCoordinate(latitude, -90, 90, 'latitude');
    _checkCoordinate(longitude, -180, 180, 'longitude');
    return {
      'id': id,
      'latitude': latitude,
      'longitude': longitude,
      'title': title,
      'subtitle': subtitle,
    };
  }
}

/// Native AVKit playback for an HTTP, HTTPS, or local file URL.
enum BloomNativePictureInPictureState {
  willStart,
  didStart,
  willStop,
  didStop,
  failed
}

/// Native AVKit playback. PiP also requires a compatible device, an audio
/// playback session and the host's Audio/AirPlay/Picture in Picture background mode.
class BloomNativeVideo extends BloomNativeNode {
  /// Preloads the leading media segments for [urls] into the native disk cache.
  static Future<void> preload(List<Uri> urls) =>
      BloomNativeUi.preloadVideos(urls);

  BloomNativeVideo({
    super.key,
    required Uri url,
    bool autoplay = false,
    bool showControls = true,
    bool loop = false,
    String surfaceMode = 'texture',
    bool allowsPictureInPicture = true,
    bool automaticallyStartsPictureInPicture = false,
    bool entersFullScreenWhenPlaybackBegins = false,
    bool exitsFullScreenWhenPlaybackEnds = false,
    bool requiresLinearPlayback = false,
    ValueChanged<String>? onPlaybackState,
    ValueChanged<BloomNativePictureInPictureState>? onPictureInPictureState,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.video',
          props: {
            'url': url.toString(),
            'autoplay': autoplay,
            'showControls': showControls,
            'loop': loop,
            'surfaceMode': surfaceMode,
            'observesPlayback': onPlaybackState != null,
            'allowsPictureInPicture': allowsPictureInPicture,
            'automaticallyStartsPictureInPicture':
                automaticallyStartsPictureInPicture,
            'entersFullScreenWhenPlaybackBegins':
                entersFullScreenWhenPlaybackBegins,
            'exitsFullScreenWhenPlaybackEnds': exitsFullScreenWhenPlaybackEnds,
            'requiresLinearPlayback': requiresLinearPlayback,
          },
          events: {
            if (onPlaybackState != null)
              'playback': (value) {
                if (value is String) onPlaybackState(value);
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
            if (onPictureInPictureState != null)
              'pictureInPicture': (value) {
                for (final state in BloomNativePictureInPictureState.values) {
                  if (state.name == value) {
                    onPictureInPictureState(state);
                    break;
                  }
                }
              },
          },
        ) {
    if (!(url.scheme == 'http' ||
            url.scheme == 'https' ||
            url.scheme == 'file') ||
        ((url.scheme == 'http' || url.scheme == 'https') && url.host.isEmpty)) {
      throw ArgumentError.value(
          url, 'url', 'Use HTTP, HTTPS, or a local file URL.');
    }
  }
}

/// Presents the system share sheet for text, URLs, or codec-safe values.
class BloomNativeShareSheet extends BloomNativeNode {
  BloomNativeShareSheet({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required List<Object?> items,
    required VoidCallback onDismiss,
    ValueChanged<bool>? onCompleted,
  }) : super(
          type: 'system.shareSheet',
          props: {'presented': isPresented, 'items': items},
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onCompleted != null)
              'complete': (value) {
                if (value is bool) onCompleted(value);
              },
          },
        ) {
    if (items.isEmpty) {
      throw ArgumentError('Share sheet requires at least one item.');
    }
    if (items.any((item) => !_isShareItem(item))) {
      throw ArgumentError(
          'Share items must be strings or maps containing text, an HTTP(S) URL, or an absolute file URL.');
    }
    // Force the shared serializer to reject unsupported values at construction.
    toMap();
  }
}

/// Presents the native document browser. Picked URLs are copied into a
/// package-owned temporary directory and returned as `{path, name, mimeType}`.
/// Remove the copied file after the application finishes using it.
class BloomNativeDocumentPicker extends BloomNativeNode {
  BloomNativeDocumentPicker({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    List<String> contentTypes = const ['public.data'],
    bool allowsMultiple = false,
    required VoidCallback onDismiss,
    ValueChanged<List<Map<String, Object?>>>? onPicked,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.documentPicker',
          props: {
            'presented': isPresented,
            'contentTypes': contentTypes,
            'allowsMultiple': allowsMultiple,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onPicked != null)
              'pick': (value) {
                if (value is List) {
                  onPicked(value.map(_fileResult).toList());
                }
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    if (contentTypes.isEmpty || contentTypes.any((value) => value.isEmpty)) {
      throw ArgumentError('Document picker requires valid type identifiers.');
    }
  }
}

/// Presents the native document exporter for one or more local file URLs.
class BloomNativeDocumentExporter extends BloomNativeNode {
  BloomNativeDocumentExporter({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required List<Uri> urls,
    bool asCopy = true,
    required VoidCallback onDismiss,
    ValueChanged<List<Map<String, Object?>>>? onExported,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.documentExporter',
          props: {
            'presented': isPresented,
            'urls': [for (final url in urls) url.toString()],
            'asCopy': asCopy,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onExported != null)
              'export': (value) {
                if (value is List) {
                  onExported(value.map(_fileResult).toList());
                }
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    if (urls.isEmpty || urls.any((url) => !url.isScheme('file'))) {
      throw ArgumentError(
          'Document exporter requires at least one local file URL.');
    }
  }
}

/// Presents PHPicker. Results are copied to temporary files; callers own cleanup.
class BloomNativePhotoPicker extends BloomNativeNode {
  BloomNativePhotoPicker({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    bool allowsMultiple = false,
    int selectionLimit = 0,
    required VoidCallback onDismiss,
    ValueChanged<List<Map<String, Object?>>>? onPicked,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.photoPicker',
          props: {
            'presented': isPresented,
            'allowsMultiple': allowsMultiple,
            'selectionLimit': selectionLimit,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onPicked != null)
              'pick': (value) {
                if (value is List) onPicked(value.map(_fileResult).toList());
              },
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    if (selectionLimit < 0 || (!allowsMultiple && selectionLimit > 1)) {
      throw ArgumentError(
          'Photo selectionLimit must be 0 or 1 for single selection.');
    }
  }
}

enum BloomNativeCameraMedia { image, video }

/// Presents the native camera. The host app must set NSCameraUsageDescription
/// (and NSMicrophoneUsageDescription for video); permission or availability
/// failures are sent to [onError]. Captured files are temporary and caller-owned.
class BloomNativeCamera extends BloomNativeNode {
  BloomNativeCamera({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    BloomNativeCameraMedia media = BloomNativeCameraMedia.image,
    required VoidCallback onDismiss,
    ValueChanged<Map<String, Object?>>? onCaptured,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.camera',
          props: {'presented': isPresented, 'media': media.name},
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onCaptured != null)
              'capture': (value) => onCaptured(_fileResult(value)),
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        );
}

/// Presents a local file URL using the native Quick Look UI.
class BloomNativeQuickLook extends BloomNativeNode {
  BloomNativeQuickLook({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required Uri url,
    required VoidCallback onDismiss,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.quickLook',
          props: {'presented': isPresented, 'url': url.toString()},
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onError != null)
              'error': (value) => onError(_fileResult(value)),
          },
        ) {
    if (!url.isScheme('file')) {
      throw ArgumentError.value(
          url, 'url', 'Quick Look requires a local file URL.');
    }
  }
}
