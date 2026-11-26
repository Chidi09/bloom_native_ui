import 'package:flutter/foundation.dart';

import 'components.dart';
import 'node.dart';

/// The numeric marks available in Apple's iOS 26 Chart3D API.
///
/// Swift Charts does not expose a 3D line mark. Use [point], [rule], or
/// [rectangle] for numeric 3D data.
enum BloomNativeChart3DMarkKind { point, rule, rectangle }

enum BloomNativeChart3DCameraPreset {
  defaultPose,
  front,
  back,
  top,
  bottom,
  left,
  right,
}

enum BloomNativeChart3DCameraProjection { automatic, perspective, orthographic }

/// A bindable Chart3D pose, expressed in degrees as provided by Swift Charts.
@immutable
class BloomNativeChart3DCameraPose {
  BloomNativeChart3DCameraPose({
    required this.azimuthDegrees,
    required this.inclinationDegrees,
  }) {
    if (!azimuthDegrees.isFinite ||
        !inclinationDegrees.isFinite ||
        azimuthDegrees.abs() > 1e12 ||
        inclinationDegrees.abs() > 1e12) {
      throw ArgumentError(
          'Camera pose angles must be finite and within ±1e12.');
    }
  }

  final double azimuthDegrees;
  final double inclinationDegrees;

  Map<String, double> toMap() => {
        'azimuthDegrees': azimuthDegrees,
        'inclinationDegrees': inclinationDegrees,
      };

  static BloomNativeChart3DCameraPose? tryParse(Object? value) {
    if (value is! Map ||
        value['azimuthDegrees'] is! num ||
        value['inclinationDegrees'] is! num) {
      return null;
    }
    final azimuth = (value['azimuthDegrees'] as num).toDouble();
    final inclination = (value['inclinationDegrees'] as num).toDouble();
    if (!azimuth.isFinite ||
        !inclination.isFinite ||
        azimuth.abs() > 1e12 ||
        inclination.abs() > 1e12) {
      return null;
    }
    return BloomNativeChart3DCameraPose(
      azimuthDegrees: azimuth,
      inclinationDegrees: inclination,
    );
  }
}

/// A finite numeric coordinate for an iOS 26 native Chart3D mark.
@immutable
class BloomNativeChart3DDatum {
  BloomNativeChart3DDatum({
    required this.mark,
    required this.x,
    required this.y,
    required this.z,
    this.series,
  }) {
    if (![x, y, z].every((value) => value.isFinite && value.abs() <= 1e12)) {
      throw ArgumentError(
          'Chart3D coordinates must be finite and within ±1e12.');
    }
    if (series != null && series!.trim().isEmpty) {
      throw ArgumentError.value(series, 'series', 'Must not be empty.');
    }
  }

  final BloomNativeChart3DMarkKind mark;
  final double x;
  final double y;
  final double z;
  final String? series;

  Map<String, Object?> toMap() => {
        'mark': mark.name,
        'x': x,
        'y': y,
        'z': z,
        'series': series,
      };
}

/// One sample in a bounded rectangular surface grid. `y` is the plotted
/// height at the `(x, z)` coordinate.
@immutable
class BloomNativeChart3DSurfaceSample {
  const BloomNativeChart3DSurfaceSample({
    required this.x,
    required this.z,
    required this.y,
  });

  final double x;
  final double z;
  final double y;

  Map<String, Object> toMap() => {
        'x': x,
        'z': z,
        'y': y,
      };
}

/// Renders real Swift Charts Chart3D marks, optional bounded gridded
/// surfaces, native axes and legend, and the framework's pose control.
///
/// This node requires iOS 26. Its camera pose is a Swift Charts binding, so
/// the user can rotate the chart natively and receive changes through
/// [onCameraPoseChanged].
class BloomNativeChart3D extends BloomNativeNode {
  BloomNativeChart3D({
    super.key,
    required String accessibilityLabel,
    required List<BloomNativeChart3DDatum> data,
    String? accessibilityHint,
    String? xAxisLabel,
    String? yAxisLabel,
    String? zAxisLabel,
    bool showsXAxis = true,
    bool showsYAxis = true,
    bool showsZAxis = true,
    bool showsLegend = true,
    BloomNativeChart3DCameraPreset cameraPreset =
        BloomNativeChart3DCameraPreset.defaultPose,
    BloomNativeChart3DCameraPose? cameraPose,
    BloomNativeChart3DCameraProjection cameraProjection =
        BloomNativeChart3DCameraProjection.automatic,
    List<double>? xDomain,
    List<double>? yDomain,
    List<double>? zDomain,
    List<BloomNativeChart3DSurfaceSample> surface = const [],
    ValueChanged<BloomNativeChart3DCameraPose>? onCameraPoseChanged,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(type: 'chart3d', props: {
          'accessibilityLabel': accessibilityLabel,
          'accessibilityHint': accessibilityHint,
          'xAxisLabel': xAxisLabel,
          'yAxisLabel': yAxisLabel,
          'zAxisLabel': zAxisLabel,
          'showsXAxis': showsXAxis,
          'showsYAxis': showsYAxis,
          'showsZAxis': showsZAxis,
          'showsLegend': showsLegend,
          'cameraPreset': cameraPreset.name,
          'cameraPose': cameraPose?.toMap(),
          'cameraProjection': cameraProjection.name,
          'xDomain': xDomain,
          'yDomain': yDomain,
          'zDomain': zDomain,
          'data': data.map((datum) => datum.toMap()).toList(),
          'surface': surface.map((sample) => sample.toMap()).toList(),
          'hasCameraPoseHandler': onCameraPoseChanged != null,
          'hasUnavailableHandler': onUnavailable != null,
        }, events: {
          if (onUnavailable != null)
            'unavailable': (value) {
              final issue = BloomNativeAvailabilityIssue.tryParse(value);
              if (issue != null) onUnavailable(issue);
            },
          if (onCameraPoseChanged != null)
            'cameraPoseChanged': (value) {
              final pose = BloomNativeChart3DCameraPose.tryParse(value);
              if (pose != null) onCameraPoseChanged(pose);
            },
        }) {
    if (accessibilityLabel.trim().isEmpty) {
      throw ArgumentError.value(
          accessibilityLabel, 'accessibilityLabel', 'Must not be empty.');
    }
    _validateDomain(xDomain, 'xDomain');
    _validateDomain(yDomain, 'yDomain');
    _validateDomain(zDomain, 'zDomain');
    _validateSurface(surface);
  }

  static void _validateDomain(List<double>? domain, String name) {
    if (domain == null) return;
    if (domain.length != 2 ||
        domain.any((value) => !value.isFinite || value.abs() > 1e12) ||
        domain[0] >= domain[1]) {
      throw ArgumentError.value(domain, name,
          'Must contain two finite values in ascending order within ±1e12.');
    }
  }

  static void _validateSurface(List<BloomNativeChart3DSurfaceSample> surface) {
    if (surface.isEmpty) return;
    if (surface.length > 256) {
      throw ArgumentError.value(
          surface.length, 'surface', 'Limit is 256 samples.');
    }
    final xs = <double>{};
    final zs = <double>{};
    final coordinates = <(double, double)>{};
    for (final sample in surface) {
      final values = [sample.x, sample.y, sample.z];
      if (values.any((value) => !value.isFinite || value.abs() > 1e12)) {
        throw ArgumentError('Surface coordinates must be finite and bounded.');
      }
      final x = sample.x == 0 ? 0.0 : sample.x;
      final z = sample.z == 0 ? 0.0 : sample.z;
      if (!coordinates.add((x, z))) {
        throw ArgumentError('Surface grid coordinates must be unique.');
      }
      xs.add(sample.x);
      zs.add(sample.z);
    }
    if (xs.length < 2 ||
        zs.length < 2 ||
        xs.length * zs.length != surface.length) {
      throw ArgumentError(
          'A surface needs a complete grid with at least 2 samples per axis.');
    }
  }
}
