import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'components.dart' show BloomNativeAvailabilityIssue;
import 'node.dart';

/// Normalized SwiftUI UnitPoint coordinates. Gradient endpoints may extend
/// outside the unit square, as SwiftUI permits.
@immutable
class BloomNativeUnitPoint {
  BloomNativeUnitPoint(this.x, this.y) {
    _finite(x, 'x');
    _finite(y, 'y');
  }

  final double x;
  final double y;

  Map<String, Object?> toMap() => {'x': x, 'y': y};

  static const topLeading = BloomNativeUnitPoint._(0, 0);
  static const top = BloomNativeUnitPoint._(.5, 0);
  static const topTrailing = BloomNativeUnitPoint._(1, 0);
  static const leading = BloomNativeUnitPoint._(0, .5);
  static const center = BloomNativeUnitPoint._(.5, .5);
  static const trailing = BloomNativeUnitPoint._(1, .5);
  static const bottomLeading = BloomNativeUnitPoint._(0, 1);
  static const bottom = BloomNativeUnitPoint._(.5, 1);
  static const bottomTrailing = BloomNativeUnitPoint._(1, 1);

  const BloomNativeUnitPoint._(this.x, this.y);
}

/// ShapeStyle values that can be encoded in a native tree.
@immutable
abstract class BloomNativeShapeStyle {
  const BloomNativeShapeStyle();

  Map<String, Object?> toMap();
}

/// A solid Flutter [Color], converted to ARGB32 for the native wire format.
@immutable
class BloomNativeColorStyle extends BloomNativeShapeStyle {
  const BloomNativeColorStyle(this.color);

  final Color color;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'color',
        'argb': color.toARGB32(),
      };
}

enum BloomNativeMaterial { ultraThin, thin, regular, thick, ultraThick, bar }

/// A native SwiftUI material shape style.
@immutable
class BloomNativeMaterialStyle extends BloomNativeShapeStyle {
  const BloomNativeMaterialStyle(this.material);

  final BloomNativeMaterial material;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'material',
        'material': material.name,
      };
}

/// One positioned color in a linear, radial, or angular gradient.
@immutable
class BloomNativeGradientStop {
  BloomNativeGradientStop({required this.color, required this.location}) {
    _finite(location, 'location');
    if (location < 0 || location > 1) {
      throw ArgumentError.value(location, 'location', 'Must be in 0...1.');
    }
  }

  final Color color;
  final double location;

  Map<String, Object?> toMap() => {
        'argb': color.toARGB32(),
        'location': location,
      };
}

@immutable
abstract class BloomNativeGradientStyle extends BloomNativeShapeStyle {
  BloomNativeGradientStyle(List<BloomNativeGradientStop> stops)
      : stops = List.unmodifiable(stops) {
    _validateStops(this.stops);
  }

  final List<BloomNativeGradientStop> stops;

  List<Map<String, Object?>> encodeStops() =>
      stops.map((stop) => stop.toMap()).toList(growable: false);
}

@immutable
class BloomNativeLinearGradient extends BloomNativeGradientStyle {
  BloomNativeLinearGradient({
    required List<BloomNativeGradientStop> stops,
    this.startPoint = BloomNativeUnitPoint.center,
    this.endPoint = BloomNativeUnitPoint.bottom,
  }) : super(stops);

  final BloomNativeUnitPoint startPoint;
  final BloomNativeUnitPoint endPoint;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'linearGradient',
        'stops': encodeStops(),
        'startPoint': startPoint.toMap(),
        'endPoint': endPoint.toMap(),
      };
}

@immutable
class BloomNativeRadialGradient extends BloomNativeGradientStyle {
  BloomNativeRadialGradient({
    required List<BloomNativeGradientStop> stops,
    this.center = BloomNativeUnitPoint.center,
    required this.startRadius,
    required this.endRadius,
  }) : super(stops) {
    _finite(startRadius, 'startRadius');
    _finite(endRadius, 'endRadius');
    if (startRadius < 0 || endRadius < startRadius) {
      throw ArgumentError('Radial gradient radii must satisfy '
          '0 <= startRadius <= endRadius.');
    }
  }

  final BloomNativeUnitPoint center;
  final double startRadius;
  final double endRadius;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'radialGradient',
        'stops': encodeStops(),
        'center': center.toMap(),
        'startRadius': startRadius,
        'endRadius': endRadius,
      };
}

@immutable
class BloomNativeAngularGradient extends BloomNativeGradientStyle {
  BloomNativeAngularGradient({
    required List<BloomNativeGradientStop> stops,
    this.center = BloomNativeUnitPoint.center,
    this.startAngle = 0,
    this.endAngle = 360,
  }) : super(stops) {
    _finite(startAngle, 'startAngle');
    _finite(endAngle, 'endAngle');
  }

  final BloomNativeUnitPoint center;

  /// Start angle in degrees, matching SwiftUI's `Angle.degrees`.
  final double startAngle;

  /// End angle in degrees, matching SwiftUI's `Angle.degrees`.
  final double endAngle;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'angularGradient',
        'stops': encodeStops(),
        'center': center.toMap(),
        'startAngle': startAngle,
        'endAngle': endAngle,
      };
}

/// iOS 18 mesh gradient locations and their corresponding colors.
@immutable
class BloomNativeMeshGradient extends BloomNativeShapeStyle {
  BloomNativeMeshGradient({
    required this.width,
    required this.height,
    required List<BloomNativeUnitPoint> points,
    required List<Color> colors,
    this.background = const Color(0x00000000),
    this.smoothsColors = true,
  })  : points = List.unmodifiable(points),
        colors = List.unmodifiable(colors) {
    if (width < 2 || height < 2 || width > 8 || height > 8) {
      throw ArgumentError('Mesh width and height must each be in 2...8.');
    }
    final count = width * height;
    if (this.points.length != count || this.colors.length != count) {
      throw ArgumentError('Mesh points and colors must each contain exactly '
          'width * height entries ($count).');
    }
    for (final point in this.points) {
      if (point.x < 0 || point.x > 1 || point.y < 0 || point.y > 1) {
        throw ArgumentError('Mesh points must be inside the normalized 0...1 '
            'coordinate space.');
      }
    }
  }

  final int width;
  final int height;
  final List<BloomNativeUnitPoint> points;
  final List<Color> colors;
  final Color background;
  final bool smoothsColors;

  @override
  Map<String, Object?> toMap() => {
        'kind': 'meshGradient',
        'width': width,
        'height': height,
        'points': points.map((point) => point.toMap()).toList(growable: false),
        'colors': colors.map((color) => color.toARGB32()).toList(),
        'background': background.toARGB32(),
        'smoothsColors': smoothsColors,
      };
}

enum BloomNativeGraphicsShape {
  circle,
  ellipse,
  rectangle,
  roundedRectangle,
  capsule,
  unevenRoundedRectangle,
}

enum BloomNativeRoundedCornerStyle { circular, continuous }

enum BloomNativeStrokeCap { butt, round, square }

enum BloomNativeStrokeJoin { miter, round, bevel }

/// A native SwiftUI shape filled or stroked with codec-safe shape styles.
/// Size and placement come from the surrounding native layout tree.
class BloomNativeGraphics extends BloomNativeNode {
  BloomNativeGraphics({
    super.key,
    required BloomNativeGraphicsShape shape,
    BloomNativeShapeStyle? fill,
    BloomNativeShapeStyle? stroke,
    double lineWidth = 1,
    BloomNativeStrokeCap lineCap = BloomNativeStrokeCap.butt,
    BloomNativeStrokeJoin lineJoin = BloomNativeStrokeJoin.miter,
    double cornerRadius = 12,
    BloomNativeRoundedCornerStyle cornerStyle =
        BloomNativeRoundedCornerStyle.continuous,
    double topLeadingRadius = 0,
    double bottomLeadingRadius = 0,
    double bottomTrailingRadius = 0,
    double topTrailingRadius = 0,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'graphics',
          props: {
            'shape': shape.name,
            'fill': fill?.toMap(),
            'stroke': stroke?.toMap(),
            'lineWidth': lineWidth,
            'lineCap': lineCap.name,
            'lineJoin': lineJoin.name,
            'cornerRadius': cornerRadius,
            'cornerStyle': cornerStyle.name,
            'topLeadingRadius': topLeadingRadius,
            'bottomLeadingRadius': bottomLeadingRadius,
            'bottomTrailingRadius': bottomTrailingRadius,
            'topTrailingRadius': topTrailingRadius,
            'minimumIOSVersion': _minimumIOSVersion(shape, fill, stroke),
            'hasUnavailableHandler': onUnavailable != null,
          },
          events: {
            if (onUnavailable != null)
              'unavailable': (value) {
                final issue = BloomNativeAvailabilityIssue.tryParse(value);
                if (issue != null) onUnavailable(issue);
              },
          },
        ) {
    if (fill == null && stroke == null) {
      throw ArgumentError('A native shape needs a fill, a stroke, or both.');
    }
    _finite(lineWidth, 'lineWidth');
    _finite(cornerRadius, 'cornerRadius');
    _finiteAll([
      topLeadingRadius,
      bottomLeadingRadius,
      bottomTrailingRadius,
      topTrailingRadius
    ], 'corner radii');
    if (lineWidth < 0 ||
        cornerRadius < 0 ||
        topLeadingRadius < 0 ||
        bottomLeadingRadius < 0 ||
        bottomTrailingRadius < 0 ||
        topTrailingRadius < 0) {
      throw ArgumentError('Line width and corner radii must be non-negative.');
    }
  }
}

int _minimumIOSVersion(
  BloomNativeGraphicsShape shape,
  BloomNativeShapeStyle? fill,
  BloomNativeShapeStyle? stroke,
) {
  if (fill is BloomNativeMeshGradient || stroke is BloomNativeMeshGradient) {
    return 18;
  }
  return shape == BloomNativeGraphicsShape.unevenRoundedRectangle ? 16 : 15;
}

void _validateStops(List<BloomNativeGradientStop> stops) {
  if (stops.length < 2) {
    throw ArgumentError('A gradient needs at least two color stops.');
  }
  var previous = -1.0;
  for (final stop in stops) {
    if (stop.location < previous) {
      throw ArgumentError('Gradient stop locations must be ordered.');
    }
    previous = stop.location;
  }
}

void _finite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'Must be finite.');
  }
}

void _finiteAll(List<double> values, String name) {
  if (values.any((value) => !value.isFinite)) {
    throw ArgumentError('$name must be finite.');
  }
}
