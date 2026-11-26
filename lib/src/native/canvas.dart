import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'node.dart';

/// Working color space used by the native immediate-mode canvas.
enum BloomNativeCanvasColorMode { nonLinear, linear }

/// A typed drawing operation understood by Apple's SwiftUI Canvas renderer.
@immutable
abstract class BloomNativeCanvasCommand {
  const BloomNativeCanvasCommand();

  Map<String, Object?> toMap();
}

/// One segment in a [BloomNativeCanvasPathCommand].
@immutable
abstract class BloomNativeCanvasPathElement {
  const BloomNativeCanvasPathElement();

  Map<String, Object?> toMap();
}

@immutable
class BloomNativeCanvasMoveTo extends BloomNativeCanvasPathElement {
  BloomNativeCanvasMoveTo(this.x, this.y) {
    _finite(x, 'x');
    _finite(y, 'y');
  }
  final double x;
  final double y;
  @override
  Map<String, Object?> toMap() => {'op': 'moveTo', 'x': x, 'y': y};
}

@immutable
class BloomNativeCanvasLineTo extends BloomNativeCanvasPathElement {
  BloomNativeCanvasLineTo(this.x, this.y) {
    _finite(x, 'x');
    _finite(y, 'y');
  }
  final double x;
  final double y;
  @override
  Map<String, Object?> toMap() => {'op': 'lineTo', 'x': x, 'y': y};
}

@immutable
class BloomNativeCanvasQuadTo extends BloomNativeCanvasPathElement {
  BloomNativeCanvasQuadTo({
    required this.controlX,
    required this.controlY,
    required this.x,
    required this.y,
  }) {
    _finiteAll([controlX, controlY, x, y], 'Quadratic path coordinates');
  }
  final double controlX;
  final double controlY;
  final double x;
  final double y;
  @override
  Map<String, Object?> toMap() => {
        'op': 'quadTo',
        'controlX': controlX,
        'controlY': controlY,
        'x': x,
        'y': y,
      };
}

@immutable
class BloomNativeCanvasCubicTo extends BloomNativeCanvasPathElement {
  BloomNativeCanvasCubicTo({
    required this.control1X,
    required this.control1Y,
    required this.control2X,
    required this.control2Y,
    required this.x,
    required this.y,
  }) {
    _finiteAll(
      [control1X, control1Y, control2X, control2Y, x, y],
      'Cubic path coordinates',
    );
  }
  final double control1X;
  final double control1Y;
  final double control2X;
  final double control2Y;
  final double x;
  final double y;
  @override
  Map<String, Object?> toMap() => {
        'op': 'cubicTo',
        'control1X': control1X,
        'control1Y': control1Y,
        'control2X': control2X,
        'control2Y': control2Y,
        'x': x,
        'y': y,
      };
}

@immutable
class BloomNativeCanvasClosePath extends BloomNativeCanvasPathElement {
  const BloomNativeCanvasClosePath();
  @override
  Map<String, Object?> toMap() => const {'op': 'close'};
}

enum BloomNativeCanvasFillRule { nonZero, evenOdd }

/// A native path fill and/or stroke, built from ordered path segments.
@immutable
class BloomNativeCanvasPathCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasPathCommand({
    required List<BloomNativeCanvasPathElement> elements,
    this.fillColor,
    this.strokeColor,
    this.lineWidth = 1,
    this.fillRule = BloomNativeCanvasFillRule.nonZero,
  }) : elements = List.unmodifiable(elements) {
    _validatePath(this.elements);
    _validatePaint(fillColor, strokeColor, lineWidth);
  }

  final List<BloomNativeCanvasPathElement> elements;
  final Color? fillColor;
  final Color? strokeColor;
  final double lineWidth;
  final BloomNativeCanvasFillRule fillRule;

  @override
  Map<String, Object?> toMap() => {
        'op': 'path',
        'elements': elements.map((element) => element.toMap()).toList(),
        'fillColor': fillColor?.toARGB32(),
        'strokeColor': strokeColor?.toARGB32(),
        'lineWidth': lineWidth,
        'fillRule': fillRule.name,
      };
}

/// Fills and/or strokes a rectangle in canvas-local points.
@immutable
class BloomNativeCanvasRectCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasRectCommand({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.fillColor,
    this.strokeColor,
    this.lineWidth = 1,
  }) {
    _finiteAll([x, y, width, height], 'Rectangle geometry');
    _validateDimensions(width, height);
    _validatePaint(fillColor, strokeColor, lineWidth);
  }
  final double x;
  final double y;
  final double width;
  final double height;
  final Color? fillColor;
  final Color? strokeColor;
  final double lineWidth;

  @override
  Map<String, Object?> toMap() => {
        'op': 'rect',
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'fillColor': fillColor?.toARGB32(),
        'strokeColor': strokeColor?.toARGB32(),
        'lineWidth': lineWidth,
      };
}

/// Fills and/or strokes an ellipse in canvas-local points.
@immutable
class BloomNativeCanvasEllipseCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasEllipseCommand({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.fillColor,
    this.strokeColor,
    this.lineWidth = 1,
  }) {
    _finiteAll([x, y, width, height], 'Ellipse geometry');
    _validateDimensions(width, height);
    _validatePaint(fillColor, strokeColor, lineWidth);
  }
  final double x;
  final double y;
  final double width;
  final double height;
  final Color? fillColor;
  final Color? strokeColor;
  final double lineWidth;

  @override
  Map<String, Object?> toMap() => {
        'op': 'ellipse',
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'fillColor': fillColor?.toARGB32(),
        'strokeColor': strokeColor?.toARGB32(),
        'lineWidth': lineWidth,
      };
}

enum BloomNativeCanvasTextAnchor {
  topLeading,
  top,
  topTrailing,
  leading,
  center,
  trailing,
  bottomLeading,
  bottom,
  bottomTrailing,
}

/// Draws native text at a point, using a system font and Dynamic Type-independent size.
@immutable
class BloomNativeCanvasTextCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasTextCommand({
    required this.text,
    required this.x,
    required this.y,
    this.fontSize = 14,
    this.color = const Color(0xff000000),
    this.anchor = BloomNativeCanvasTextAnchor.topLeading,
    this.weight = 'regular',
  }) {
    if (text.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Must not be empty.');
    }
    _finiteAll([x, y, fontSize], 'Text geometry');
    if (fontSize <= 0) {
      throw ArgumentError.value(fontSize, 'fontSize', 'Must be positive.');
    }
    if (!_canvasFontWeights.contains(weight)) {
      throw ArgumentError.value(
          weight, 'weight', 'Unknown system font weight.');
    }
  }
  final String text;
  final double x;
  final double y;
  final double fontSize;
  final Color color;
  final BloomNativeCanvasTextAnchor anchor;
  final String weight;

  @override
  Map<String, Object?> toMap() => {
        'op': 'text',
        'text': text,
        'x': x,
        'y': y,
        'fontSize': fontSize,
        'color': color.toARGB32(),
        'anchor': anchor.name,
        'weight': weight,
      };
}

/// Draws an image from an asset catalog in the host app or a named package bundle.
@immutable
class BloomNativeCanvasImageCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasImageCommand({
    required this.assetName,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.bundleIdentifier,
  }) {
    if (assetName.trim().isEmpty) {
      throw ArgumentError.value(assetName, 'assetName', 'Must not be empty.');
    }
    _finiteAll([x, y, width, height], 'Image geometry');
    _validateDimensions(width, height);
    if (bundleIdentifier != null && bundleIdentifier!.trim().isEmpty) {
      throw ArgumentError.value(
          bundleIdentifier, 'bundleIdentifier', 'Must not be empty.');
    }
  }
  final String assetName;
  final String? bundleIdentifier;
  final double x;
  final double y;
  final double width;
  final double height;

  @override
  Map<String, Object?> toMap() => {
        'op': 'image',
        'assetName': assetName,
        'bundleIdentifier': bundleIdentifier,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      };
}

/// Draws an SF Symbol into the requested canvas-local rectangle.
@immutable
class BloomNativeCanvasSymbolCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasSymbolCommand({
    required this.name,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.color = const Color(0xff000000),
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'Must not be empty.');
    }
    _finiteAll([x, y, width, height], 'Symbol geometry');
    _validateDimensions(width, height);
  }
  final String name;
  final double x;
  final double y;
  final double width;
  final double height;
  final Color color;

  @override
  Map<String, Object?> toMap() => {
        'op': 'symbol',
        'name': name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'color': color.toARGB32(),
      };
}

/// Clears the specified rectangle to transparent without changing later draws.
@immutable
class BloomNativeCanvasClearCommand extends BloomNativeCanvasCommand {
  BloomNativeCanvasClearCommand({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  }) {
    _finiteAll([x, y, width, height], 'Clear geometry');
    _validateDimensions(width, height);
  }
  final double x;
  final double y;
  final double width;
  final double height;

  @override
  Map<String, Object?> toMap() => {
        'op': 'clear',
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      };
}

/// A scoped graphics state: transformations, opacity and clipping apply only
/// while [commands] render, then the parent state resumes unchanged.
@immutable
class BloomNativeCanvasGroup extends BloomNativeCanvasCommand {
  BloomNativeCanvasGroup({
    required List<BloomNativeCanvasCommand> commands,
    List<double>? transform,
    this.opacity = 1,
    List<BloomNativeCanvasPathElement>? clipPath,
    this.clipFillRule = BloomNativeCanvasFillRule.nonZero,
  })  : commands = List.unmodifiable(commands),
        transform = transform == null ? null : List.unmodifiable(transform),
        clipPath = clipPath == null ? null : List.unmodifiable(clipPath) {
    _finite(opacity, 'opacity');
    if (opacity < 0 || opacity > 1) {
      throw ArgumentError.value(opacity, 'opacity', 'Must be in [0, 1].');
    }
    if (transform != null) {
      final matrix = transform;
      if (matrix.length != 6) {
        throw ArgumentError.value(
            matrix, 'transform', 'Must contain six affine components.');
      }
      _finiteAll(matrix, 'Affine transform');
    }
    if (clipPath != null) {
      final clip = clipPath;
      _validatePath(clip);
    }
  }
  final List<BloomNativeCanvasCommand> commands;
  final List<double>? transform;
  final double opacity;
  final List<BloomNativeCanvasPathElement>? clipPath;
  final BloomNativeCanvasFillRule clipFillRule;

  @override
  Map<String, Object?> toMap() => {
        'op': 'group',
        'transform': transform,
        'opacity': opacity,
        'clipPath': clipPath == null
            ? null
            : {
                'elements':
                    clipPath!.map((element) => element.toMap()).toList(),
                'fillRule': clipFillRule.name,
              },
        'commands': commands.map((command) => command.toMap()).toList(),
      };
}

/// A bounded, native SwiftUI immediate-mode drawing surface.
///
/// Commands are evaluated in order in canvas-local points. Give this node
/// bounded space through its parent, or set [width]/[height]. No network images
/// are loaded: [BloomNativeCanvasImageCommand] reads an asset from a local app
/// or package bundle.
class BloomNativeCanvas extends BloomNativeNode {
  BloomNativeCanvas({
    super.key,
    required List<BloomNativeCanvasCommand> commands,
    this.width,
    this.height,
    this.colorMode = BloomNativeCanvasColorMode.nonLinear,
    this.opaque = false,
    this.rendersAsynchronously = false,
    this.accessibilityLabel,
  }) : super(type: 'canvas', props: {
          'commands': commands.map((command) => command.toMap()).toList(),
          'width': width,
          'height': height,
          'colorMode': colorMode.name,
          'opaque': opaque,
          'rendersAsynchronously': rendersAsynchronously,
          'accessibilityLabel': accessibilityLabel,
        }) {
    _validateDimensions(width, height);
    if (accessibilityLabel != null && accessibilityLabel!.trim().isEmpty) {
      throw ArgumentError.value(
          accessibilityLabel, 'accessibilityLabel', 'Must not be empty.');
    }
    final count = _validateCommandTree(commands);
    if (count > _maxCanvasCommands) {
      throw ArgumentError(
          'Canvas command tree exceeds $_maxCanvasCommands operations.');
    }
  }

  final double? width;
  final double? height;
  final BloomNativeCanvasColorMode colorMode;
  final bool opaque;
  final bool rendersAsynchronously;
  final String? accessibilityLabel;
}

const int _maxCanvasCommands = 2048;
const int _maxCanvasDepth = 32;
const Set<String> _canvasFontWeights = {
  'ultraLight',
  'thin',
  'light',
  'regular',
  'medium',
  'semibold',
  'bold',
  'heavy',
  'black',
};

int _validateCommandTree(List<BloomNativeCanvasCommand> commands,
    [int depth = 0]) {
  if (depth > _maxCanvasDepth) {
    throw ArgumentError(
        'Canvas command groups may nest at most $_maxCanvasDepth levels.');
  }
  var count = 0;
  for (final command in commands) {
    count++;
    if (command is BloomNativeCanvasPathCommand) {
      count += command.elements.length;
    }
    if (command is BloomNativeCanvasGroup) {
      count += command.clipPath?.length ?? 0;
      count += _validateCommandTree(command.commands, depth + 1);
    }
    if (count > _maxCanvasCommands) return count;
  }
  return count;
}

void _validatePath(List<BloomNativeCanvasPathElement> elements) {
  if (elements.isEmpty) {
    throw ArgumentError('A canvas path needs at least one segment.');
  }
  if (elements.length > _maxCanvasCommands) {
    throw ArgumentError(
        'A canvas path may contain at most $_maxCanvasCommands segments.');
  }
  var hasCurrentPoint = false;
  var hasOpenSubpath = false;
  for (final element in elements) {
    if (element is BloomNativeCanvasMoveTo) {
      hasCurrentPoint = true;
      hasOpenSubpath = true;
    } else if (element is BloomNativeCanvasClosePath) {
      if (!hasOpenSubpath) {
        throw ArgumentError('Close path needs an open subpath.');
      }
      hasOpenSubpath = false;
    } else if (!hasCurrentPoint || !hasOpenSubpath) {
      throw ArgumentError(
          'A drawing segment must follow an open moveTo segment.');
    }
  }
}

void _validatePaint(Color? fillColor, Color? strokeColor, double lineWidth) {
  if (fillColor == null && strokeColor == null) {
    throw ArgumentError('A canvas shape needs a fill color or a stroke color.');
  }
  _finite(lineWidth, 'lineWidth');
  if (lineWidth < 0 || (strokeColor != null && lineWidth == 0)) {
    throw ArgumentError.value(lineWidth, 'lineWidth',
        'Must be positive for strokes and non-negative otherwise.');
  }
}

void _validateDimensions(double? width, double? height) {
  for (final (value, name) in [(width, 'width'), (height, 'height')]) {
    if (value == null) continue;
    _finite(value, name);
    if (value < 0) {
      throw ArgumentError.value(value, name, 'Must be non-negative.');
    }
  }
}

void _finite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'Must be finite.');
  }
}

void _finiteAll(Iterable<double> values, String name) {
  if (values.any((value) => !value.isFinite)) {
    throw ArgumentError('$name must contain only finite values.');
  }
}
