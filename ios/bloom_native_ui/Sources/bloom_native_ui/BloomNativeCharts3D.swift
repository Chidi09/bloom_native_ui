import Charts
import Spatial
import SwiftUI

/// Builds the native iOS 26 Chart3D view. The tree renderer owns node routing.
func bloomChart3DView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
  guard node.type == "chart3d" else { return nil }
  if #available(iOS 26.0, *) {
    return AnyView(BloomNativeChart3DView(node: node, model: model))
  }
  return bloomUnsupportedComponent(
    node: node,
    model: model,
    feature: "Swift Charts Chart3D",
    minimumIOSVersion: 26)
}

@available(iOS 26.0, *)
private struct BloomNativeChart3DData: Identifiable {
  let id: Int
  let mark: String
  let x: Double
  let y: Double
  let z: Double
  let series: String?

  init(id: Int, map: [String: Any]) {
    self.id = id
    mark = map["mark"] as? String ?? ""
    x = Self.finiteDouble(map["x"]) ?? 0
    y = Self.finiteDouble(map["y"]) ?? 0
    z = Self.finiteDouble(map["z"]) ?? 0
    series = map["series"] as? String
  }

  private static func finiteDouble(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber else { return nil }
    let result = number.doubleValue
    return result.isFinite ? result : nil
  }

  var legendValue: String { series ?? mark.capitalized }
}

@available(iOS 26.0, *)
private struct BloomNativeChart3DSurface {
  let xs: [Double]
  let zs: [Double]
  let heights: [Double]

  init?(maps: [[String: Any]]) {
    guard maps.count >= 4, maps.count <= 256 else { return nil }
    var samples: [(x: Double, z: Double, y: Double)] = []
    for map in maps {
      guard let x = Self.finiteDouble(map["x"]),
        let z = Self.finiteDouble(map["z"]),
        let y = Self.finiteDouble(map["y"]),
        abs(x) <= 1e12, abs(z) <= 1e12, abs(y) <= 1e12
      else { return nil }
      samples.append((x, z, y))
    }
    let uniqueX = Array(Set(samples.map(\.x))).sorted()
    let uniqueZ = Array(Set(samples.map(\.z))).sorted()
    guard uniqueX.count >= 2, uniqueZ.count >= 2,
      uniqueX.count * uniqueZ.count == samples.count
    else { return nil }

    var grid: [String: Double] = [:]
    for sample in samples {
      let key = Self.key(sample.x, sample.z)
      guard grid[key] == nil else { return nil }
      grid[key] = sample.y
    }
    var orderedHeights: [Double] = []
    orderedHeights.reserveCapacity(samples.count)
    for x in uniqueX {
      for z in uniqueZ {
        guard let height = grid[Self.key(x, z)] else { return nil }
        orderedHeights.append(height)
      }
    }
    xs = uniqueX
    zs = uniqueZ
    heights = orderedHeights
  }

  func height(atX x: Double, z: Double) -> Double {
    let xValue = min(max(x, xs[0]), xs[xs.count - 1])
    let zValue = min(max(z, zs[0]), zs[zs.count - 1])
    let xi = interval(in: xs, value: xValue)
    let zi = interval(in: zs, value: zValue)
    let x0 = xs[xi]
    let x1 = xs[xi + 1]
    let z0 = zs[zi]
    let z1 = zs[zi + 1]
    let tx = (xValue - x0) / (x1 - x0)
    let tz = (zValue - z0) / (z1 - z0)
    let rowWidth = zs.count
    let h00 = heights[xi * rowWidth + zi]
    let h01 = heights[xi * rowWidth + zi + 1]
    let h10 = heights[(xi + 1) * rowWidth + zi]
    let h11 = heights[(xi + 1) * rowWidth + zi + 1]
    return (h00 * (1 - tx) * (1 - tz))
      + (h10 * tx * (1 - tz))
      + (h01 * (1 - tx) * tz)
      + (h11 * tx * tz)
  }

  private static func finiteDouble(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber else { return nil }
    let result = number.doubleValue
    return result.isFinite ? result : nil
  }

  private static func key(_ x: Double, _ z: Double) -> String {
    let normalizedX = x == 0 ? 0.0 : x
    let normalizedZ = z == 0 ? 0.0 : z
    return "\(normalizedX.bitPattern):\(normalizedZ.bitPattern)"
  }

  private func interval(in values: [Double], value: Double) -> Int {
    if value <= values[0] { return 0 }
    if value >= values[values.count - 1] { return values.count - 2 }
    for index in 0..<(values.count - 1) where value <= values[index + 1] {
      return index
    }
    return values.count - 2
  }
}

@available(iOS 26.0, *)
private struct BloomNativeChart3DView: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  @State private var localPose: Chart3DPose = .default
  @State private var hasLocalPose = false
  @State private var poseRevision = 0

  private var data: [BloomNativeChart3DData] {
    (node.props["data"] as? [[String: Any]] ?? []).enumerated().compactMap {
      index, map in
      guard ["point", "rule", "rectangle"].contains(map["mark"] as? String ?? ""),
        let x = Self.finiteDouble(map["x"]),
        let y = Self.finiteDouble(map["y"]),
        let z = Self.finiteDouble(map["z"]),
        abs(x) <= 1e12, abs(y) <= 1e12, abs(z) <= 1e12
      else { return nil }
      return BloomNativeChart3DData(id: index, map: map)
    }
  }

  private var surface: BloomNativeChart3DSurface? {
    let maps = node.props["surface"] as? [[String: Any]] ?? []
    return maps.isEmpty ? nil : BloomNativeChart3DSurface(maps: maps)
  }

  private var pose: Binding<Chart3DPose> {
    Binding(
      get: {
        hasLocalPose
          ? localPose
          : Self.cameraPose(
            preset: node.string("cameraPreset", "defaultPose"),
            value: node.props["cameraPose"])
      },
      set: { value in
        localPose = value
        hasLocalPose = true
        if node.bool("hasCameraPoseHandler") {
          poseRevision = node.emit(
            model, "cameraPoseChanged",
            [
              "azimuthDegrees": value.azimuth.degrees,
              "inclinationDegrees": value.inclination.degrees,
            ])
        }
      })
  }

  private var poseSignature: String {
    let value = node.props["cameraPose"] as? [String: Any]
    let azimuth = (value?["azimuthDegrees"] as? NSNumber)?.stringValue ?? "nil"
    let inclination = (value?["inclinationDegrees"] as? NSNumber)?.stringValue ?? "nil"
    return "\(node.string("cameraPreset", "defaultPose")):\(azimuth):\(inclination)"
  }

  private var chart: AnyView {
    let base = AnyView(Chart3D {
      ForEach(data) { datum in mark(datum) }
      if let surface {
        SurfacePlot(
          x: node.string("xAxisLabel", "X"),
          y: node.string("yAxisLabel", "Y"),
          z: node.string("zAxisLabel", "Z"),
          function: { x, z in surface.height(atX: x, z: z) })
      }
    }
    .chartXAxis(node.bool("showsXAxis", true) ? .visible : .hidden)
    .chartYAxis(node.bool("showsYAxis", true) ? .visible : .hidden)
    .chartZAxis(node.bool("showsZAxis", true) ? .visible : .hidden)
    .chartXAxisLabel(node.string("xAxisLabel"))
    .chartYAxisLabel(node.string("yAxisLabel"))
    .chartZAxisLabel(node.string("zAxisLabel"))
    .chartLegend(node.bool("showsLegend", true) ? .visible : .hidden)
    .chart3DCameraProjection(Self.projection(node.string("cameraProjection"))))
    return applyingZDomain(applyingYDomain(applyingXDomain(base)))
  }

  var body: some View {
    chart
      .chart3DPose(pose)
      .accessibilityLabel(node.string("accessibilityLabel", "3D chart"))
      .accessibilityHint(node.string("accessibilityHint"))
      .bloomOnChange(of: poseSignature) { _ in
        if node.acknowledged(by: model) >= poseRevision {
          hasLocalPose = false
          localPose = Self.cameraPose(
            preset: node.string("cameraPreset", "defaultPose"),
            value: node.props["cameraPose"])
        }
      }
  }

  @Chart3DContentBuilder private func mark(_ datum: BloomNativeChart3DData) -> some Chart3DContent {
    switch datum.mark {
    case "point":
      PointMark(
        x: .value("X", datum.x), y: .value("Y", datum.y), z: .value("Z", datum.z))
        .foregroundStyle(by: .value("Series", datum.legendValue))
    case "rule":
      RuleMark(
        x: .value("X", datum.x), y: .value("Y", datum.y), z: .value("Z", datum.z))
        .foregroundStyle(by: .value("Series", datum.legendValue))
    case "rectangle":
      RectangleMark(
        x: .value("X", datum.x), y: .value("Y", datum.y), z: .value("Z", datum.z))
        .foregroundStyle(by: .value("Series", datum.legendValue))
    default:
      PointMark(
        x: .value("X", datum.x), y: .value("Y", datum.y), z: .value("Z", datum.z))
    }
  }

  private static func finiteDouble(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber else { return nil }
    let result = number.doubleValue
    return result.isFinite ? result : nil
  }

  private static func domain(_ value: Any?) -> ClosedRange<Double>? {
    guard let pair = value as? [NSNumber], pair.count == 2 else { return nil }
    let lower = pair[0].doubleValue
    let upper = pair[1].doubleValue
    guard lower.isFinite, upper.isFinite, abs(lower) <= 1e12, abs(upper) <= 1e12,
      lower < upper
    else { return nil }
    return lower...upper
  }

  private static func cameraPose(preset name: String, value: Any?) -> Chart3DPose {
    if let map = value as? [String: Any],
      let azimuth = finiteDouble(map["azimuthDegrees"]),
      let inclination = finiteDouble(map["inclinationDegrees"]),
      abs(azimuth) <= 1e12, abs(inclination) <= 1e12
    {
      return Chart3DPose(
        azimuth: .degrees(azimuth), inclination: .degrees(inclination))
    }
    switch name {
    case "front": return .front
    case "back": return .back
    case "top": return .top
    case "bottom": return .bottom
    case "left": return .left
    case "right": return .right
    default: return .default
    }
  }

  private static func projection(_ name: String) -> Chart3DCameraProjection {
    switch name {
    case "perspective": .perspective
    case "orthographic": .orthographic
    default: .automatic
    }
  }

  private func applyingXDomain(_ view: AnyView) -> AnyView {
    guard let domain = Self.domain(node.props["xDomain"])
      ?? surface.map({ $0.xs[0]...$0.xs[$0.xs.count - 1] }) else { return view }
    return AnyView(view.chartXScale(domain: domain))
  }

  private func applyingYDomain(_ view: AnyView) -> AnyView {
    let surfaceDomain = surface.map { grid -> ClosedRange<Double> in
      let low = grid.heights.min() ?? 0
      let high = grid.heights.max() ?? 0
      return low < high ? low...high : (low - 1)...(high + 1)
    }
    guard let domain = Self.domain(node.props["yDomain"]) ?? surfaceDomain else { return view }
    return AnyView(view.chartYScale(domain: domain))
  }

  private func applyingZDomain(_ view: AnyView) -> AnyView {
    guard let domain = Self.domain(node.props["zDomain"])
      ?? surface.map({ $0.zs[0]...$0.zs[$0.zs.count - 1] }) else { return view }
    return AnyView(view.chartZScale(domain: domain))
  }
}
