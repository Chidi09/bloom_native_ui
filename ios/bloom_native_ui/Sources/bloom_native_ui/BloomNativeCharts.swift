import Charts
import SwiftUI

/// Renders Swift Charts where available and explains unavailable OS features.
func bloomChartView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
  if #available(iOS 17.0, *) {
    return AnyView(BloomNativeChartView(node: node, model: model))
  }
  if #available(iOS 16.0, *) {
    let chart = AnyView(BloomNativeChartView(node: node, model: model))
    let hasSectorMark =
      (node.props["data"] as? [[String: Any]] ?? []).contains {
        ($0["mark"] as? String) == "sector"
      }
    let unavailableFeatures = [
      node.bool("hasSelectionHandler") ? "chart selection" : nil,
      hasSectorMark ? "sector marks" : nil,
    ].compactMap { $0 }
    if !unavailableFeatures.isEmpty {
      return bloomUnsupportedComponent(
        node: node,
        model: model,
        feature: "Swift Charts \(unavailableFeatures.joined(separator: " and "))",
        minimumIOSVersion: 17,
        content: chart)
    }
    return chart
  }
  return bloomUnsupportedComponent(
    node: node,
    model: model,
    feature: "Swift Charts",
    minimumIOSVersion: 16)
}

@available(iOS 16.0, *)
private struct BloomNativeChartData: Identifiable {
  let id: Int
  let mark: String
  let x: Double?
  let y: Double?
  let xStart: Double?
  let xEnd: Double?
  let yStart: Double?
  let yEnd: Double?
  let series: String?
  let label: String?
  let ruleAxis: String

  init(id: Int, map: [String: Any]) {
    self.id = id
    mark = map["mark"] as? String ?? ""
    x = Self.double(map["x"])
    y = Self.double(map["y"])
    xStart = Self.double(map["xStart"])
    xEnd = Self.double(map["xEnd"])
    yStart = Self.double(map["yStart"])
    yEnd = Self.double(map["yEnd"])
    series = map["series"] as? String
    label = map["label"] as? String
    ruleAxis = map["ruleAxis"] as? String ?? "x"
  }

  private static func double(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber else { return nil }
    let result = number.doubleValue
    return result.isFinite ? result : nil
  }

  var legendValue: String { series ?? mark.capitalized }
}

@available(iOS 16.0, *)
private struct BloomNativeChartView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  @State private var localSelection: Double?
  @State private var hasLocalSelection = false
  @State private var selectionRevision = 0
  @State private var localYSelection: Double?
  @State private var hasLocalYSelection = false
  @State private var ySelectionRevision = 0

  private var data: [BloomNativeChartData] {
    (node.props["data"] as? [[String: Any]] ?? []).enumerated().map {
      BloomNativeChartData(id: $0.offset, map: $0.element)
    }
  }
  private var selectedX: Binding<Double?> {
    Binding(
      get: {
        if hasLocalSelection { return localSelection }
        return (node.props["selectedX"] as? NSNumber)?.doubleValue
      },
      set: { value in
        guard node.bool("hasXSelectionHandler") else { return }
        hasLocalSelection = true
        localSelection = value
        selectionRevision = node.emit(model, "select", value)
      })
  }
  private var selectionSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["selectedX"] ?? NSNull()))"
  }
  private var selectedY: Binding<Double?> {
    Binding(
      get: {
        if hasLocalYSelection { return localYSelection }
        return (node.props["selectedY"] as? NSNumber)?.doubleValue
      },
      set: { value in
        guard node.bool("hasYSelectionHandler") else { return }
        hasLocalYSelection = true
        localYSelection = value
        ySelectionRevision = node.emit(model, "selectY", value)
      })
  }
  private var ySelectionSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["selectedY"] ?? NSNull()))"
  }

  /// Optional per-series colors from Dart's `seriesColors`, in declaration order.
  private var seriesColorScale: (domain: [String], range: [Color]) {
    let entries = node.props["seriesColors"] as? [[String: Any]] ?? []
    var domain: [String] = []
    var range: [Color] = []
    for entry in entries {
      guard let series = entry["series"] as? String,
        let argb = entry["argb"] as? NSNumber
      else { continue }
      let v = UInt32(truncating: argb)
      domain.append(series)
      range.append(
        Color(
          .sRGB, red: Double((v >> 16) & 255) / 255,
          green: Double((v >> 8) & 255) / 255,
          blue: Double(v & 255) / 255, opacity: Double((v >> 24) & 255) / 255))
    }
    return (domain, range)
  }

  @ViewBuilder private var chart: some View {
    let scale = seriesColorScale
    if scale.domain.isEmpty {
      baseChart
    } else {
      baseChart.chartForegroundStyleScale(domain: scale.domain, range: scale.range)
    }
  }

  private var baseChart: some View {
    Chart(data) { datum in
      mark(datum)
    }
    .chartXAxis(node.bool("showsXAxis", true) ? .visible : .hidden)
    .chartYAxis(node.bool("showsYAxis", true) ? .visible : .hidden)
    .chartLegend(node.bool("showsLegend", true) ? .visible : .hidden)
    .chartXAxisLabel(node.string("xAxisLabel"))
    .chartYAxisLabel(node.string("yAxisLabel"))
  }

  var body: some View {
    Group {
      if #available(iOS 17.0, *), node.bool("hasXSelectionHandler"),
        node.bool("hasYSelectionHandler")
      {
        chart.chartXSelection(value: selectedX)
          .chartYSelection(value: selectedY)
          .accessibilityLabel(node.string("accessibilityLabel", "Chart"))
          .accessibilityHint(node.string("accessibilityHint"))
      } else if #available(iOS 17.0, *), node.bool("hasXSelectionHandler") {
        chart.chartXSelection(value: selectedX)
          .accessibilityLabel(node.string("accessibilityLabel", "Chart"))
          .accessibilityHint(node.string("accessibilityHint"))
      } else if #available(iOS 17.0, *), node.bool("hasYSelectionHandler") {
        chart.chartYSelection(value: selectedY)
          .accessibilityLabel(node.string("accessibilityLabel", "Chart"))
          .accessibilityHint(node.string("accessibilityHint"))
      } else {
        chart
          .accessibilityLabel(node.string("accessibilityLabel", "Chart"))
          .accessibilityHint(node.string("accessibilityHint"))
      }
    }
    .bloomOnChange(of: selectionSignature) { _ in
      if node.bool("controlsSelection"),
        node.acknowledged(by: model) >= selectionRevision
      {
        hasLocalSelection = false
        localSelection = nil
      }
    }
    .bloomOnChange(of: ySelectionSignature) { _ in
      if node.bool("controlsYSelection"),
        node.acknowledged(by: model) >= ySelectionRevision
      {
        hasLocalYSelection = false
        localYSelection = nil
      }
    }
  }

  @ChartContentBuilder private func mark(_ datum: BloomNativeChartData) -> some ChartContent {
    switch datum.mark {
    case "line":
      if let x = datum.x, let y = datum.y {
        LineMark(
          x: .value("X", x), y: .value("Y", y),
          series: .value("Series", datum.legendValue)
        )
        .foregroundStyle(by: .value("Series", datum.legendValue))
      }
    case "bar":
      if let x = datum.x, let y = datum.y {
        BarMark(
          x: .value("X", x),
          yStart: .value("Start", datum.yStart ?? 0),
          yEnd: .value("Y", y)
        )
        .foregroundStyle(by: .value("Series", datum.legendValue))
      }
    case "area":
      if let x = datum.x, let y = datum.y {
        AreaMark(
          x: .value("X", x),
          yStart: .value("Start", datum.yStart ?? 0),
          yEnd: .value("Y", datum.yEnd ?? y),
          series: .value("Series", datum.legendValue)
        )
        .foregroundStyle(by: .value("Series", datum.legendValue))
      }
    case "point":
      if let x = datum.x, let y = datum.y {
        PointMark(x: .value("X", x), y: .value("Y", y))
          .foregroundStyle(by: .value("Series", datum.legendValue))
          .accessibilityLabel(datum.label ?? datum.legendValue)
      }
    case "rule":
      if datum.ruleAxis == "y", let y = datum.y {
        RuleMark(y: .value("Y", y))
          .foregroundStyle(by: .value("Series", datum.legendValue))
      } else if let x = datum.x {
        RuleMark(x: .value("X", x))
          .foregroundStyle(by: .value("Series", datum.legendValue))
      }
    case "rectangle":
      if let xStart = datum.xStart, let xEnd = datum.xEnd,
        let yStart = datum.yStart, let yEnd = datum.yEnd
      {
        RectangleMark(
          xStart: .value("X start", xStart),
          xEnd: .value("X end", xEnd),
          yStart: .value("Y start", yStart),
          yEnd: .value("Y end", yEnd)
        )
        .foregroundStyle(by: .value("Series", datum.legendValue))
      }
    case "sector":
      if #available(iOS 17.0, *), let value = datum.y, value > 0 {
        SectorMark(
          angle: .value("Value", value),
          innerRadius: .ratio(min(max(node.number("sectorInnerRadius"), 0), 0.999)),
          outerRadius: .ratio(1), angularInset: 1
        )
        .foregroundStyle(by: .value("Series", datum.series ?? datum.label ?? "Value"))
        .accessibilityLabel(datum.label ?? datum.series ?? "Chart sector")
      }
    default:
      ChartContentBuilder.buildBlock()
    }
  }
}
