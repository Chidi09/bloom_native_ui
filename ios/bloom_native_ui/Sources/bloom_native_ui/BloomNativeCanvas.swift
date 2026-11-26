import SwiftUI
import UIKit

/// Produces a native SwiftUI Canvas from the public Dart command tree.
/// The root dispatcher calls this for the `canvas` node type.
func bloomCanvasView(node: BloomTreeNode) -> AnyView? {
  guard node.type == "canvas" else { return nil }
  return AnyView(BloomNativeCanvasView(node: node))
}

private struct BloomNativeCanvasView: View {
  let node: BloomTreeNode

  private var canvas: some View {
    Canvas(
      opaque: node.bool("opaque"),
      colorMode: node.string("colorMode") == "linear" ? .linear : .nonLinear,
      rendersAsynchronously: node.bool("rendersAsynchronously")
    ) { context, _ in
      var remaining = bloomCanvasCommandLimit
      bloomDrawCanvasCommands(
        node.props["commands"] as? [[String: Any]] ?? [],
        in: context, depth: 0, remaining: &remaining)
    }
    .accessibilityLabel(node.string("accessibilityLabel"))
  }

  var body: some View {
    canvas.frame(
      width: optionalDimension("width"),
      height: optionalDimension("height"))
  }

  private func optionalDimension(_ key: String) -> CGFloat? {
    guard let number = node.props[key] as? NSNumber else { return nil }
    let value = number.doubleValue
    guard value.isFinite, value >= 0 else { return nil }
    return CGFloat(value)
  }
}

private let bloomCanvasCommandLimit = 2_048
private let bloomCanvasGroupDepthLimit = 32

private func bloomDrawCanvasCommands(
  _ commands: [[String: Any]],
  in context: GraphicsContext,
  depth: Int,
  remaining: inout Int
) {
  guard depth <= bloomCanvasGroupDepthLimit else { return }
  for command in commands {
    guard remaining > 0 else { return }
    remaining -= 1
    switch command["op"] as? String {
    case "path":
      let elements = command["elements"] as? [[String: Any]] ?? []
      guard elements.count <= remaining,
        let path = bloomCanvasPath(elements)
      else {
        continue
      }
      remaining -= elements.count
      let fillRule = command["fillRule"] as? String == "evenOdd"
      if let color = bloomCanvasColor(command["fillColor"]) {
        context.fill(path, with: .color(color), style: FillStyle(eoFill: fillRule))
      }
      if let color = bloomCanvasColor(command["strokeColor"]) {
        context.stroke(path, with: .color(color), lineWidth: bloomCanvasPositive(command["lineWidth"], default: 1))
      }
    case "rect", "ellipse":
      guard let rect = bloomCanvasRect(command) else { continue }
      let path = (command["op"] as? String) == "ellipse"
        ? Path(ellipseIn: rect)
        : Path(rect)
      bloomDrawCanvasShape(command, path: path, in: context)
    case "text":
      bloomDrawCanvasText(command, in: context)
    case "image":
      bloomDrawCanvasImage(command, in: context)
    case "symbol":
      bloomDrawCanvasSymbol(command, in: context)
    case "clear":
      guard let rect = bloomCanvasRect(command) else { continue }
      var clearContext = context
      clearContext.blendMode = .clear
      clearContext.fill(Path(rect), with: .color(.black))
    case "group":
      bloomDrawCanvasGroup(command, in: context, depth: depth, remaining: &remaining)
    default:
      continue
    }
  }
}

private func bloomDrawCanvasGroup(
  _ command: [String: Any],
  in context: GraphicsContext,
  depth: Int,
  remaining: inout Int
) {
  guard depth < bloomCanvasGroupDepthLimit else { return }
  var scoped = context
  if let transform = command["transform"] as? [NSNumber], transform.count == 6 {
    let components = transform.map(\.doubleValue)
    guard components.allSatisfy(\.isFinite) else { return }
    scoped.concatenate(CGAffineTransform(
      a: components[0], b: components[1], c: components[2],
      d: components[3], tx: components[4], ty: components[5]))
  }
  if let opacity = command["opacity"] as? NSNumber {
    let value = opacity.doubleValue
    if value.isFinite { scoped.opacity *= min(max(value, 0), 1) }
  }
  if let clip = command["clipPath"] as? [String: Any],
    let elements = clip["elements"] as? [[String: Any]],
    elements.count <= remaining,
    let path = bloomCanvasPath(elements)
  {
    remaining -= elements.count
    let evenOdd = (clip["fillRule"] as? String) == "evenOdd"
    scoped.clip(to: path, style: FillStyle(eoFill: evenOdd))
  }
  bloomDrawCanvasCommands(
    command["commands"] as? [[String: Any]] ?? [],
    in: scoped, depth: depth + 1, remaining: &remaining)
}

private func bloomDrawCanvasShape(
  _ command: [String: Any],
  path: Path,
  in context: GraphicsContext
) {
  if let color = bloomCanvasColor(command["fillColor"]) {
    context.fill(path, with: .color(color))
  }
  if let color = bloomCanvasColor(command["strokeColor"]) {
    context.stroke(path, with: .color(color), lineWidth: bloomCanvasPositive(command["lineWidth"], default: 1))
  }
}

private func bloomDrawCanvasText(_ command: [String: Any], in context: GraphicsContext) {
  guard let text = command["text"] as? String,
    let point = bloomCanvasPoint(command),
    let color = bloomCanvasColor(command["color"])
  else { return }
  let size = bloomCanvasPositive(command["fontSize"], default: 14)
  let weight = bloomCanvasFontWeight(command["weight"] as? String)
  let resolved = context.resolve(
    Text(text).font(.system(size: size, weight: weight)).foregroundColor(color))
  context.draw(resolved, at: point, anchor: bloomCanvasAnchor(command["anchor"] as? String))
}

private func bloomDrawCanvasImage(_ command: [String: Any], in context: GraphicsContext) {
  guard let name = command["assetName"] as? String,
    !name.isEmpty,
    let rect = bloomCanvasRect(command)
  else { return }
  let bundle: Bundle
  if let identifier = command["bundleIdentifier"] as? String,
    let resolved = Bundle(identifier: identifier)
  {
    bundle = resolved
  } else {
    bundle = .main
  }
  guard let image = UIImage(named: name, in: bundle, compatibleWith: nil) else { return }
  context.draw(context.resolve(Image(uiImage: image)), in: rect)
}

private func bloomDrawCanvasSymbol(_ command: [String: Any], in context: GraphicsContext) {
  guard let name = command["name"] as? String,
    !name.isEmpty,
    let rect = bloomCanvasRect(command),
    let color = bloomCanvasColor(command["color"])
  else { return }
  var image = context.resolve(Image(systemName: name))
  image.shading = .color(color)
  context.draw(image, in: rect)
}

private func bloomCanvasPath(_ elements: [[String: Any]]) -> Path? {
  guard !elements.isEmpty, elements.count <= bloomCanvasCommandLimit else { return nil }
  var path = Path()
  var hasCurrentPoint = false
  var hasOpenSubpath = false
  for element in elements {
    switch element["op"] as? String {
    case "moveTo":
      guard let point = bloomCanvasPoint(element) else { return nil }
      path.move(to: point)
      hasCurrentPoint = true
      hasOpenSubpath = true
    case "lineTo":
      guard hasOpenSubpath, let point = bloomCanvasPoint(element) else { return nil }
      path.addLine(to: point)
    case "quadTo":
      guard hasOpenSubpath,
        let point = bloomCanvasPoint(element),
        let control = bloomCanvasPoint(element, x: "controlX", y: "controlY")
      else { return nil }
      path.addQuadCurve(to: point, control: control)
    case "cubicTo":
      guard hasOpenSubpath,
        let point = bloomCanvasPoint(element),
        let control1 = bloomCanvasPoint(element, x: "control1X", y: "control1Y"),
        let control2 = bloomCanvasPoint(element, x: "control2X", y: "control2Y")
      else { return nil }
      path.addCurve(to: point, control1: control1, control2: control2)
    case "close":
      guard hasCurrentPoint, hasOpenSubpath else { return nil }
      path.closeSubpath()
      hasOpenSubpath = false
    default:
      return nil
    }
  }
  return path
}

private func bloomCanvasRect(_ values: [String: Any]) -> CGRect? {
  guard let x = bloomCanvasNumber(values["x"]),
    let y = bloomCanvasNumber(values["y"]),
    let width = bloomCanvasNumber(values["width"]),
    let height = bloomCanvasNumber(values["height"]),
    width >= 0, height >= 0
  else { return nil }
  return CGRect(x: x, y: y, width: width, height: height)
}

private func bloomCanvasPoint(
  _ values: [String: Any],
  x xKey: String = "x",
  y yKey: String = "y"
) -> CGPoint? {
  guard let x = bloomCanvasNumber(values[xKey]),
    let y = bloomCanvasNumber(values[yKey])
  else { return nil }
  return CGPoint(x: x, y: y)
}

private func bloomCanvasColor(_ value: Any?) -> Color? {
  guard let value = value as? NSNumber else { return nil }
  let argb = UInt32(truncating: value)
  return Color(
    .sRGB,
    red: Double((argb >> 16) & 255) / 255,
    green: Double((argb >> 8) & 255) / 255,
    blue: Double(argb & 255) / 255,
    opacity: Double((argb >> 24) & 255) / 255)
}

private func bloomCanvasNumber(_ value: Any?) -> CGFloat? {
  guard let number = value as? NSNumber else { return nil }
  let result = number.doubleValue
  guard result.isFinite else { return nil }
  return CGFloat(result)
}

private func bloomCanvasPositive(_ value: Any?, default fallback: CGFloat) -> CGFloat {
  guard let result = bloomCanvasNumber(value), result >= 0 else { return fallback }
  return result
}

private func bloomCanvasFontWeight(_ name: String?) -> Font.Weight {
  switch name {
  case "ultraLight": .ultraLight
  case "thin": .thin
  case "light": .light
  case "medium": .medium
  case "semibold": .semibold
  case "bold": .bold
  case "heavy": .heavy
  case "black": .black
  default: .regular
  }
}

private func bloomCanvasAnchor(_ name: String?) -> UnitPoint {
  switch name {
  case "top": .top
  case "topTrailing": .topTrailing
  case "leading": .leading
  case "center": .center
  case "trailing": .trailing
  case "bottomLeading": .bottomLeading
  case "bottom": .bottom
  case "bottomTrailing": .bottomTrailing
  default: .topLeading
  }
}
