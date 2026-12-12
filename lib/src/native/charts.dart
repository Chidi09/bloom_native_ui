import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

import 'components.dart';
import 'node.dart';

/// Native mark types supplied by Apple's Swift Charts framework.
enum BloomNativeChartMarkKind {
  line,
  bar,
  area,
  point,
  rule,
  rectangle,
  sector,
}

enum BloomNativeChartRuleAxis { x, y }

/// One codec-safe numeric data record for a native chart mark.
class BloomNativeChartDatum {
  BloomNativeChartDatum({
    required this.mark,
    this.x,
    this.y,
    this.xStart,
    this.xEnd,
    this.yStart,
    this.yEnd,
    this.series,
    this.label,
    this.ruleAxis = BloomNativeChartRuleAxis.x,
  }) {
    final startX = xStart;
    final endX = xEnd;
    final startY = yStart;
    final endY = yEnd;
    final valueY = y;
    final values = [x, y, xStart, xEnd, yStart, yEnd];
    if (values.any((value) => value != null && !value.isFinite)) {
      throw ArgumentError('Chart coordinates must be finite numbers.');
    }
    switch (mark) {
      case BloomNativeChartMarkKind.line:
      case BloomNativeChartMarkKind.bar:
      case BloomNativeChartMarkKind.area:
      case BloomNativeChartMarkKind.point:
        if (x == null || y == null) {
          throw ArgumentError('${mark.name} marks require both x and y.');
        }
      case BloomNativeChartMarkKind.rule:
        if (ruleAxis == BloomNativeChartRuleAxis.x ? x == null : y == null) {
          throw ArgumentError(
              'A ${ruleAxis.name}-axis rule needs its coordinate.');
        }
      case BloomNativeChartMarkKind.rectangle:
        if (startX == null || endX == null || startY == null || endY == null) {
          throw ArgumentError(
              'Rectangle marks need xStart, xEnd, yStart, and yEnd.');
        }
        if (startX >= endX || startY >= endY) {
          throw ArgumentError(
              'Rectangle mark start coordinates must precede ends.');
        }
      case BloomNativeChartMarkKind.sector:
        if (valueY == null || valueY <= 0) {
          throw ArgumentError('Sector marks require a positive y value.');
        }
    }
    if (series != null && series!.isEmpty) {
      throw ArgumentError.value(series, 'series', 'Must not be empty.');
    }
  }

  final BloomNativeChartMarkKind mark;
  final double? x;
  final double? y;
  final double? xStart;
  final double? xEnd;
  final double? yStart;
  final double? yEnd;
  final String? series;
  final String? label;
  final BloomNativeChartRuleAxis ruleAxis;

  Map<String, Object?> toMap() => {
        'mark': mark.name,
        'x': x,
        'y': y,
        'xStart': xStart,
        'xEnd': xEnd,
        'yStart': yStart,
        'yEnd': yEnd,
        'series': series,
        'label': label,
        'ruleAxis': ruleAxis.name,
      };
}

/// Renders real Swift Charts marks, axes, a native legend, and VoiceOver labels.
class BloomNativeChart extends BloomNativeNode {
  BloomNativeChart({
    super.key,
    required String accessibilityLabel,
    required List<BloomNativeChartDatum> data,
    String? accessibilityHint,
    String? xAxisLabel,
    String? yAxisLabel,
    bool showsXAxis = true,
    bool showsYAxis = true,
    bool showsLegend = true,
    double? selectedX,
    double? selectedY,
    bool controlsSelection = false,
    ValueChanged<double?>? onSelectedXChanged,
    ValueChanged<double?>? onSelectedYChanged,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
    double sectorInnerRadius = 0,
    Map<String, Color> seriesColors = const {},
  }) : super(type: 'chart', props: {
          'accessibilityLabel': accessibilityLabel,
          'accessibilityHint': accessibilityHint,
          'xAxisLabel': xAxisLabel,
          'yAxisLabel': yAxisLabel,
          'showsXAxis': showsXAxis,
          'showsYAxis': showsYAxis,
          'showsLegend': showsLegend,
          'selectedX': selectedX,
          'selectedY': selectedY,
          'controlsSelection': controlsSelection || selectedX != null,
          'controlsYSelection': controlsSelection || selectedY != null,
          'sectorInnerRadius': sectorInnerRadius,
          'seriesColors': [
            for (final entry in seriesColors.entries)
              {'series': entry.key, 'argb': entry.value.toARGB32()},
          ],
          'data': data.map((datum) => datum.toMap()).toList(),
          'hasSelectionHandler':
              onSelectedXChanged != null || onSelectedYChanged != null,
          'hasXSelectionHandler': onSelectedXChanged != null,
          'hasYSelectionHandler': onSelectedYChanged != null,
          'hasUnavailableHandler': onUnavailable != null,
        }, events: {
          if (onUnavailable != null)
            'unavailable': (value) {
              final issue = BloomNativeAvailabilityIssue.tryParse(value);
              if (issue != null) onUnavailable(issue);
            },
          if (onSelectedXChanged != null)
            'select': (value) {
              if (value == null) {
                onSelectedXChanged(null);
              } else if (value is num && value.toDouble().isFinite) {
                onSelectedXChanged(value.toDouble());
              }
            },
          if (onSelectedYChanged != null)
            'selectY': (value) {
              if (value == null) {
                onSelectedYChanged(null);
              } else if (value is num && value.toDouble().isFinite) {
                onSelectedYChanged(value.toDouble());
              }
            }
        }) {
    if (accessibilityLabel.trim().isEmpty) {
      throw ArgumentError.value(
          accessibilityLabel, 'accessibilityLabel', 'Must not be empty.');
    }
    if ((selectedX != null && !selectedX.isFinite) ||
        (selectedY != null && !selectedY.isFinite)) {
      throw ArgumentError('Selected chart coordinates must be finite.');
    }
    if (!sectorInnerRadius.isFinite ||
        sectorInnerRadius < 0 ||
        sectorInnerRadius >= 1) {
      throw ArgumentError.value(
          sectorInnerRadius, 'sectorInnerRadius', 'Must be in [0, 1).');
    }
  }
}
