import 'package:bloom_native_ui/src/native/charts.dart';
import 'package:bloom_native_ui/src/native/components.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all native chart mark payloads are finite and codec-safe', () {
    final chart = BloomNativeChart(
      accessibilityLabel: 'Weekly activity',
      xAxisLabel: 'Day',
      yAxisLabel: 'Count',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 3),
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.bar, x: 2, y: 5),
        BloomNativeChartDatum(
          mark: BloomNativeChartMarkKind.area,
          x: 2,
          y: 2,
          yEnd: 5,
        ),
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.point, x: 3, y: 4),
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.rule, x: 3),
        BloomNativeChartDatum(
          mark: BloomNativeChartMarkKind.rule,
          ruleAxis: BloomNativeChartRuleAxis.y,
          y: 4,
        ),
        BloomNativeChartDatum(
          mark: BloomNativeChartMarkKind.rectangle,
          xStart: 0,
          xEnd: 1,
          yStart: 0,
          yEnd: 2,
        ),
        BloomNativeChartDatum(
          mark: BloomNativeChartMarkKind.sector,
          y: 8,
          series: 'Completed',
        ),
      ],
    );
    final encoded = chart.toMap();
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(encoded)),
      encoded,
    );
    expect((encoded['props'] as Map)['data'], hasLength(8));
    expect((encoded['props'] as Map)['accessibilityLabel'], 'Weekly activity');
  });

  test('chart selection routes numeric values and clears as null', () {
    double? selection = 99;
    final tree = BloomNativeTree(BloomNativeChart(
      accessibilityLabel: 'Revenue by month',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 25),
      ],
      onSelectedXChanged: (value) => selection = value,
    ));
    expect(
        tree.dispatch({'id': 'root', 'name': 'select', 'value': 1.5}), isTrue);
    expect(selection, 1.5);
    expect(
        tree.dispatch({'id': 'root', 'name': 'select', 'value': null}), isTrue);
    expect(selection, isNull);
    expect(tree.dispatch({'id': 'root', 'name': 'select', 'value': 'invalid'}),
        isTrue);
    expect(selection, isNull);
  });

  test('chart Y selection routes numeric values and clears as null', () {
    double? selection;
    final tree = BloomNativeTree(BloomNativeChart(
      accessibilityLabel: 'Revenue by month',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 25),
      ],
      selectedY: 25,
      onSelectedYChanged: (value) => selection = value,
    ));
    expect(tree.root['props'], containsPair('controlsYSelection', true));
    expect(tree.dispatch({'id': 'root', 'name': 'selectY', 'value': 27.5}),
        isTrue);
    expect(selection, 27.5);
    expect(tree.dispatch({'id': 'root', 'name': 'selectY', 'value': null}),
        isTrue);
    expect(selection, isNull);
    expect(tree.dispatch({'id': 'root', 'name': 'selectY', 'value': 'invalid'}),
        isTrue);
    expect(selection, isNull);
  });

  test('chart selection requires a Dart callback even when it is controlled',
      () {
    final node = BloomNativeChart(
      accessibilityLabel: 'Revenue',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 2),
      ],
      selectedX: 1,
      controlsSelection: false,
    );
    expect(node.props['hasSelectionHandler'], isFalse);
    expect(node.events.containsKey('select'), isFalse);

    double? selected;
    final withCallback = BloomNativeChart(
      accessibilityLabel: 'Revenue',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 2),
      ],
      controlsSelection: false,
      onSelectedXChanged: (value) => selected = value,
    );
    expect(withCallback.props['hasSelectionHandler'], isTrue);
    expect(
      BloomNativeTree(withCallback)
          .dispatch({'id': 'root', 'name': 'select', 'value': 1.5}),
      isTrue,
    );
    expect(selected, 1.5);
  });

  test('chart availability callbacks distinguish Charts from chart selection',
      () {
    BloomNativeAvailabilityIssue? unavailable;
    final chart = BloomNativeChart(
      accessibilityLabel: 'Revenue',
      data: [
        BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1, y: 2),
      ],
      onSelectedXChanged: (_) {},
      onUnavailable: (issue) => unavailable = issue,
    );
    final tree = BloomNativeTree(chart);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'unavailable',
        'value': {
          'feature': 'Swift Charts selection',
          'minimumOSVersion': '17.0',
          'currentOSVersion': '16.7.1',
          'message': 'Swift Charts selection requires iOS 17.0 or later.',
        },
      }),
      isTrue,
    );
    expect(unavailable?.feature, 'Swift Charts selection');
    expect(unavailable?.minimumOSVersion, '17.0');

    BloomNativeAvailabilityIssue? chartsUnavailable;
    final noCharts = BloomNativeTree(BloomNativeChart(
      accessibilityLabel: 'Activity',
      data: const [],
      onUnavailable: (issue) => chartsUnavailable = issue,
    ));
    expect(
      noCharts.dispatch({
        'id': 'root',
        'name': 'unavailable',
        'value': {
          'feature': 'Swift Charts',
          'minimumOSVersion': '16.0',
          'currentOSVersion': '15.8.2',
          'message': 'Swift Charts requires iOS 16.0 or later.',
        },
      }),
      isTrue,
    );
    expect(chartsUnavailable?.minimumOSVersion, '16.0');
  });

  test('chart data and settings reject malformed coordinates', () {
    expect(
      () => BloomNativeChartDatum(mark: BloomNativeChartMarkKind.line, x: 1),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChartDatum(
        mark: BloomNativeChartMarkKind.line,
        x: double.nan,
        y: 1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChartDatum(
        mark: BloomNativeChartMarkKind.rectangle,
        xStart: 2,
        xEnd: 1,
        yStart: 0,
        yEnd: 1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChartDatum(mark: BloomNativeChartMarkKind.sector, y: 0),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart(accessibilityLabel: ' ', data: []),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeChart(
        accessibilityLabel: 'Chart',
        data: [],
        sectorInnerRadius: 1,
      ),
      throwsArgumentError,
    );
  });

  test('chart series colors encode in order as ARGB values', () {
    final chart = BloomNativeChart(
      accessibilityLabel: 'Glow',
      seriesColors: const {
        'Fill': Color(0x4D7FE3C4),
        'Line': Color(0xFF7FE3C4),
      },
      data: [
        BloomNativeChartDatum(
            mark: BloomNativeChartMarkKind.area, x: 0, y: 1, series: 'Fill'),
        BloomNativeChartDatum(
            mark: BloomNativeChartMarkKind.line, x: 0, y: 1, series: 'Line'),
      ],
    );
    expect(chart.props['seriesColors'], [
      {'series': 'Fill', 'argb': 0x4D7FE3C4},
      {'series': 'Line', 'argb': 0xFF7FE3C4},
    ]);
    expect(
      const StandardMessageCodec().decodeMessage(
          const StandardMessageCodec().encodeMessage(chart.toMap())),
      isA<Map>(),
    );
    expect(
        BloomNativeChart(accessibilityLabel: 'Empty', data: const [])
            .props['seriesColors'],
        isEmpty);
  });
}
