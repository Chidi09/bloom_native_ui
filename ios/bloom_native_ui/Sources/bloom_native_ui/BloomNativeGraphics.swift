import SwiftUI

/// Builds one codec-described SwiftUI shape. The tree dispatcher owns routing.
func bloomNativeGraphicsView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
  guard node.type == "graphics",
    bloomGraphicsShapeName(node.string("shape")) != nil
  else { return nil }
  let usesMeshGradient = [node.props["fill"], node.props["stroke"]].contains {
    (($0 as? [String: Any])?["kind"] as? String) == "meshGradient"
  }
  let usesUnevenCorners = node.string("shape") == "unevenRoundedRectangle"
  if usesMeshGradient {
    if #available(iOS 18.0, *) {
      return AnyView(BloomNativeGraphicsView(node: node))
    }
    let feature = usesUnevenCorners
      ? "SwiftUI mesh gradients and uneven rounded rectangles"
      : "SwiftUI mesh gradients"
    return bloomUnsupportedComponent(
      node: node, model: model, feature: feature, minimumIOSVersion: 18,
      content: AnyView(BloomNativeGraphicsView(node: node)))
  }
  if usesUnevenCorners {
    if #available(iOS 16.0, *) {
      return AnyView(BloomNativeGraphicsView(node: node))
    }
    return bloomUnsupportedComponent(
      node: node, model: model, feature: "SwiftUI uneven rounded rectangles",
      minimumIOSVersion: 16,
      content: AnyView(BloomNativeGraphicsView(node: node)))
  }
  return AnyView(BloomNativeGraphicsView(node: node))
}

private struct BloomNativeGraphicsView: View {
  let node: BloomTreeNode

  @ViewBuilder var body: some View {
    switch node.string("shape") {
    case "circle": bloomGraphicsShapeView(Circle(), node: node)
    case "ellipse": bloomGraphicsShapeView(Ellipse(), node: node)
    case "rectangle": bloomGraphicsShapeView(Rectangle(), node: node)
    case "capsule": bloomGraphicsShapeView(Capsule(), node: node)
    case "roundedRectangle":
      bloomGraphicsShapeView(RoundedRectangle(
        cornerRadius: max(0, bloomGraphicsNumber(node.props["cornerRadius"], fallback: 12)),
        style: bloomGraphicsCornerStyle(node.string("cornerStyle"))), node: node)
    case "unevenRoundedRectangle":
      bloomUnevenRoundedRectangle(node: node)
    default: EmptyView()
    }
  }
}

@ViewBuilder
private func bloomGraphicsShapeView<S: Shape>(_ shape: S, node: BloomTreeNode) -> some View {
    let fill = bloomGraphicsStyle(node.props["fill"])
    let stroke = bloomGraphicsStyle(node.props["stroke"])
    let strokeStyle = StrokeStyle(
      lineWidth: max(0, bloomGraphicsNumber(node.props["lineWidth"], fallback: 1)),
      lineCap: bloomGraphicsLineCap(node.string("lineCap")),
      lineJoin: bloomGraphicsLineJoin(node.string("lineJoin")))
    shape
      .fill(fill ?? AnyShapeStyle(.clear))
      .overlay {
        if let stroke {
          shape.stroke(stroke, style: strokeStyle)
        }
      }
}

@ViewBuilder
private func bloomUnevenRoundedRectangle(node: BloomTreeNode) -> some View {
    let topLeading = max(0, bloomGraphicsNumber(node.props["topLeadingRadius"], fallback: 0))
    let bottomLeading = max(0, bloomGraphicsNumber(node.props["bottomLeadingRadius"], fallback: 0))
    let bottomTrailing = max(0, bloomGraphicsNumber(node.props["bottomTrailingRadius"], fallback: 0))
    let topTrailing = max(0, bloomGraphicsNumber(node.props["topTrailingRadius"], fallback: 0))
    let style = bloomGraphicsCornerStyle(node.string("cornerStyle"))
    if #available(iOS 16.0, *) {
      bloomGraphicsShapeView(UnevenRoundedRectangle(
        topLeadingRadius: topLeading,
        bottomLeadingRadius: bottomLeading,
        bottomTrailingRadius: bottomTrailing,
        topTrailingRadius: topTrailing,
        style: style), node: node)
    } else {
      // iOS 15 has no uneven-corner shape. Preserve the rectangle silhouette and
      // approximate the four radii with their maximum rather than omit the view.
      bloomGraphicsShapeView(RoundedRectangle(
        cornerRadius: max(topLeading, bottomLeading, bottomTrailing, topTrailing),
        style: style), node: node)
    }
}

private func bloomGraphicsShapeName(_ value: String) -> String? {
  ["circle", "ellipse", "rectangle", "roundedRectangle", "capsule",
    "unevenRoundedRectangle"].contains(value) ? value : nil
}

private func bloomGraphicsStyle(_ value: Any?) -> AnyShapeStyle? {
  guard let map = value as? [String: Any], let kind = map["kind"] as? String else {
    return nil
  }
  switch kind {
  case "color":
    guard let color = bloomGraphicsColor(map["argb"]) else { return nil }
    return AnyShapeStyle(color)
  case "material":
    switch map["material"] as? String {
    case "ultraThin": return AnyShapeStyle(.ultraThinMaterial)
    case "thin": return AnyShapeStyle(.thinMaterial)
    case "regular": return AnyShapeStyle(.regularMaterial)
    case "thick": return AnyShapeStyle(.thickMaterial)
    case "ultraThick": return AnyShapeStyle(.ultraThickMaterial)
    case "bar": return AnyShapeStyle(.bar)
    default: return nil
    }
  case "linearGradient":
    guard let stops = bloomGraphicsStops(map["stops"]),
      let start = bloomGraphicsUnitPoint(map["startPoint"]),
      let end = bloomGraphicsUnitPoint(map["endPoint"])
    else { return nil }
    return AnyShapeStyle(LinearGradient(gradient: Gradient(stops: stops), startPoint: start, endPoint: end))
  case "radialGradient":
    guard let stops = bloomGraphicsStops(map["stops"]),
      let center = bloomGraphicsUnitPoint(map["center"])
    else { return nil }
    let start = max(0, bloomGraphicsNumber(map["startRadius"], fallback: 0))
    let end = max(start, bloomGraphicsNumber(map["endRadius"], fallback: start))
    return AnyShapeStyle(RadialGradient(
      gradient: Gradient(stops: stops), center: center, startRadius: start, endRadius: end))
  case "angularGradient":
    guard let stops = bloomGraphicsStops(map["stops"]),
      let center = bloomGraphicsUnitPoint(map["center"])
    else { return nil }
    let start = bloomGraphicsNumber(map["startAngle"], fallback: 0)
    let end = bloomGraphicsNumber(map["endAngle"], fallback: 360)
    return AnyShapeStyle(AngularGradient(
      gradient: Gradient(stops: stops), center: center,
      startAngle: .degrees(start), endAngle: .degrees(end)))
  case "meshGradient":
    return bloomGraphicsMeshStyle(map)
  default:
    return nil
  }
}

private func bloomGraphicsMeshStyle(_ map: [String: Any]) -> AnyShapeStyle? {
  let width = bloomGraphicsInteger(map["width"])
  let height = bloomGraphicsInteger(map["height"])
  guard (2...8).contains(width), (2...8).contains(height),
    let points = (map["points"] as? [[String: Any]])?.compactMap(bloomGraphicsUnitPoint),
    let colors = (map["colors"] as? [Any])?.compactMap(bloomGraphicsColor),
    points.count == width * height, colors.count == width * height
  else { return nil }
  let background = bloomGraphicsColor(map["background"]) ?? .clear
  let smoothsColors = map["smoothsColors"] as? Bool ?? true
  if #available(iOS 18.0, *) {
    let locations = points.map { SIMD2<Float>(Float($0.x), Float($0.y)) }
    return AnyShapeStyle(MeshGradient(
      width: width, height: height, points: locations, colors: colors,
      background: background, smoothsColors: smoothsColors))
  }
  // Earlier iOS releases approximate a mesh with the first and last colors.
  return AnyShapeStyle(LinearGradient(colors: [colors.first ?? background, colors.last ?? background],
    startPoint: .topLeading, endPoint: .bottomTrailing))
}

private func bloomGraphicsStops(_ value: Any?) -> [Gradient.Stop]? {
  guard let rawStops = value as? [[String: Any]], rawStops.count >= 2 else { return nil }
  var stops: [Gradient.Stop] = []
  var previous = -Double.infinity
  for raw in rawStops {
    guard let color = bloomGraphicsColor(raw["argb"]) else { return nil }
    let location = bloomGraphicsNumber(raw["location"], fallback: .nan)
    guard (0...1).contains(location), location >= previous else { return nil }
    previous = location
    stops.append(Gradient.Stop(color: color, location: location))
  }
  return stops
}

private func bloomGraphicsUnitPoint(_ value: Any?) -> UnitPoint? {
  guard let map = value as? [String: Any],
    let x = bloomGraphicsFinite(map["x"]), let y = bloomGraphicsFinite(map["y"])
  else { return nil }
  return UnitPoint(x: x, y: y)
}

private func bloomGraphicsColor(_ value: Any?) -> Color? {
  guard let number = value as? NSNumber else { return nil }
  let argb = UInt32(truncating: number)
  return Color(
    .sRGB,
    red: Double((argb >> 16) & 255) / 255,
    green: Double((argb >> 8) & 255) / 255,
    blue: Double(argb & 255) / 255,
    opacity: Double((argb >> 24) & 255) / 255)
}

private func bloomGraphicsFinite(_ value: Any?) -> CGFloat? {
  guard let number = value as? NSNumber else { return nil }
  let result = number.doubleValue
  return result.isFinite ? CGFloat(result) : nil
}

private func bloomGraphicsNumber(_ value: Any?, fallback: Double) -> CGFloat {
  guard let number = value as? NSNumber, number.doubleValue.isFinite else {
    return CGFloat(fallback)
  }
  return CGFloat(number.doubleValue)
}

private func bloomGraphicsInteger(_ value: Any?) -> Int {
  guard let number = value as? NSNumber else { return 0 }
  let double = number.doubleValue
  guard double.isFinite, double.rounded() == double else { return 0 }
  return number.intValue
}

private func bloomGraphicsCornerStyle(_ value: String?) -> RoundedCornerStyle {
  value == "circular" ? .circular : .continuous
}

private func bloomGraphicsLineCap(_ value: String) -> CGLineCap {
  switch value {
  case "round": return .round
  case "square": return .square
  default: return .butt
  }
}

private func bloomGraphicsLineJoin(_ value: String) -> CGLineJoin {
  switch value {
  case "round": return .round
  case "bevel": return .bevel
  default: return .miter
  }
}
