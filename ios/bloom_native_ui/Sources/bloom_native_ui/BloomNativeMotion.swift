import SwiftUI

/// Native transforms with optional SwiftUI animations, plus `clipShape`.
///
/// Each transform owns both its value and its animation, so SwiftUI animates
/// the change inside the same view that observes the node's props.
func bloomMotionView(node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?)
    -> AnyView?
{
    switch node.type {
    case "effect.offset", "effect.scale", "effect.rotation", "effect.blur", "effect.clipShape":
        return AnyView(BloomNativeMotionEffect(node: node, model: model, namespace: namespace))
    case "opacity" where node.props["animation"] != nil:
        return AnyView(BloomNativeMotionEffect(node: node, model: model, namespace: namespace))
    default:
        return nil
    }
}

struct BloomNativeMotionEffect: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var content: BloomTreeSlotView {
        BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace)
    }

    private var animation: Animation? {
        BloomNativeAnimationSpec(node.props["animation"])?.animation(reduceMotion: reduceMotion)
    }

    private var anchor: UnitPoint {
        UnitPoint(x: node.number("anchorX", 0.5), y: node.number("anchorY", 0.5))
    }

    @ViewBuilder var body: some View {
        switch node.type {
        case "effect.offset":
            let x = node.number("x")
            let y = node.number("y")
            content.offset(x: x, y: y)
                .animation(animation, value: x)
                .animation(animation, value: y)
        case "effect.scale":
            let x = node.number("x", 1)
            let y = node.number("y", 1)
            content.scaleEffect(x: x, y: y, anchor: anchor)
                .animation(animation, value: x)
                .animation(animation, value: y)
        case "effect.rotation":
            let degrees = node.number("degrees")
            content.rotationEffect(.degrees(degrees), anchor: anchor)
                .animation(animation, value: degrees)
        case "effect.blur":
            let radius = max(0, node.number("radius"))
            content.blur(radius: radius, opaque: node.bool("opaque"))
                .animation(animation, value: radius)
        case "opacity":
            let value = min(max(node.number("value", 1), 0), 1)
            content.opacity(value).animation(animation, value: value)
        case "effect.clipShape":
            content.clipShape(
                BloomNativeClipShape(
                    name: node.string("shape"),
                    cornerRadius: max(0, node.number("cornerRadius", 16))))
        default:
            content
        }
    }
}

/// Decodes Dart's `BloomNativeAnimation` map.
struct BloomNativeAnimationSpec {
    let kind: String
    let duration: Double
    let response: Double
    let dampingFraction: Double
    let delay: Double
    let speed: Double
    let repeatCount: Int?
    let repeatForever: Bool
    let autoreverses: Bool

    init?(_ value: Any?) {
        guard let map = value as? [String: Any], let kind = map["kind"] as? String else {
            return nil
        }
        func number(_ key: String, _ fallback: Double) -> Double {
            let v = (map[key] as? NSNumber)?.doubleValue ?? fallback
            return v.isFinite ? v : fallback
        }
        self.kind = kind
        duration = max(0, number("duration", 0.35))
        response = max(0.01, number("response", 0.5))
        dampingFraction = max(0, number("dampingFraction", 0.825))
        delay = max(0, number("delay", 0))
        speed = max(0.01, number("speed", 1))
        let count = (map["repeatCount"] as? NSNumber)?.intValue
        repeatForever = count == -1
        repeatCount = (count ?? 0) > 0 ? count : nil
        autoreverses = map["autoreverses"] as? Bool ?? true
    }

    func animation(reduceMotion: Bool) -> Animation? {
        // Endless motion is decorative: Reduce Motion turns it off entirely.
        if reduceMotion && repeatForever { return nil }
        var result: Animation
        switch kind {
        case "linear": result = .linear(duration: duration)
        case "easeIn": result = .easeIn(duration: duration)
        case "easeOut": result = .easeOut(duration: duration)
        case "easeInOut": result = .easeInOut(duration: duration)
        case "spring":
            result = .spring(response: response, dampingFraction: dampingFraction)
        case "bouncy": result = .spring(response: response, dampingFraction: 0.6)
        case "smooth": result = .spring(response: response, dampingFraction: 1)
        default: result = .default
        }
        if reduceMotion { result = .easeInOut(duration: min(duration, 0.2)) }
        if delay > 0 { result = result.delay(delay) }
        if speed != 1 { result = result.speed(speed) }
        if repeatForever {
            result = result.repeatForever(autoreverses: autoreverses)
        } else if let repeatCount {
            result = result.repeatCount(repeatCount, autoreverses: autoreverses)
        }
        return result
    }
}

/// SwiftUI counterparts of the Material 3 Expressive shapes used on Android.
/// Organic shapes are polar curves that approximate `MaterialShapes`.
struct BloomNativeClipShape: Shape {
    let name: String
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        switch name {
        case "circle":
            let side = min(rect.width, rect.height)
            return Path(
                ellipseIn: CGRect(
                    x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
        case "pill": return Capsule(style: .continuous).path(in: rect)
        case "oval": return Ellipse().path(in: rect)
        case "arch":
            // Semicircular top over a softly rounded base (iOS 15 safe).
            let r = min(rect.width / 2, rect.height)
            let c = min(cornerRadius, rect.width / 2, max(0, rect.height - r))
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
                startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX - c, y: rect.maxY),
                control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY - c),
                control: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
            return path
        case "slanted":
            return slanted(in: rect)
        case "ghostish":
            return ghostish(in: rect)
        case "clover4Leaf": return polar(in: rect) { 0.72 + 0.28 * pow(abs(cos(2 * $0)), 0.6) }
        case "clover8Leaf": return polar(in: rect) { 0.80 + 0.20 * pow(abs(cos(4 * $0)), 0.6) }
        case "cookie4Sided": return polar(in: rect) { 0.90 + 0.10 * cos(4 * $0) }
        case "cookie6Sided": return polar(in: rect) { 0.92 + 0.08 * cos(6 * $0) }
        case "cookie7Sided": return polar(in: rect) { 0.92 + 0.08 * cos(7 * $0) }
        case "cookie9Sided": return polar(in: rect) { 0.93 + 0.07 * cos(9 * $0) }
        case "cookie12Sided": return polar(in: rect) { 0.95 + 0.05 * cos(12 * $0) }
        case "softBurst": return polar(in: rect) { 0.90 + 0.10 * cos(10 * $0) }
        case "sunny": return polar(in: rect) { 0.88 + 0.12 * cos(8 * $0) }
        default:
            return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)
        }
    }

    /// A closed curve with radius `r(θ)`, normalized so its widest extent fills `rect`.
    private func polar(in rect: CGRect, steps: Int = 240, _ r: (Double) -> Double) -> Path {
        let samples = (0..<steps).map { i -> (Double, Double) in
            let theta = Double(i) / Double(steps) * 2 * .pi - .pi / 2
            return (theta, r(theta))
        }
        let peak = samples.map(\.1).max() ?? 1
        var path = Path()
        for (index, (theta, radius)) in samples.enumerated() {
            let scale = radius / peak
            let point = CGPoint(
                x: rect.midX + CGFloat(cos(theta) * scale) * rect.width / 2,
                y: rect.midY + CGFloat(sin(theta) * scale) * rect.height / 2)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func slanted(in rect: CGRect) -> Path {
        let inset = rect.width * 0.12
        let r = min(cornerRadius, rect.height / 4)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset + r, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - r * 0.4, y: rect.minY + r),
            control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset + r * 0.4, y: rect.maxY - r))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - inset - r, y: rect.maxY),
            control: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + r * 0.4, y: rect.maxY - r),
            control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset - r * 0.4, y: rect.minY + r))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + inset + r, y: rect.minY),
            control: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.closeSubpath()
        return path
    }

    private func ghostish(in rect: CGRect) -> Path {
        let r = rect.width / 2
        let waves = 3
        let waveWidth = rect.width / CGFloat(waves)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
            startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - waveWidth / 3))
        for i in (0..<waves).reversed() {
            let start = rect.minX + CGFloat(i + 1) * waveWidth
            path.addQuadCurve(
                to: CGPoint(x: start - waveWidth, y: rect.maxY - waveWidth / 3),
                control: CGPoint(x: start - waveWidth / 2, y: rect.maxY + waveWidth / 4))
        }
        path.closeSubpath()
        return path
    }
}
