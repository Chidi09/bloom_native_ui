import SwiftUI
import UIKit

func bloomEffectView(node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?)
    -> AnyView?
{
    guard
        [
            "backgroundExtension", "scrollEdge", "safeAreaBar", "transitionSource", "zoomTransition",
            "colorScheme", "locale", "direction", "safeArea", "clip", "drag", "drop",
            "windowActivity", "tap",
        ]
        .contains(where: { node.type == "effect." + $0 })
    else { return nil }
    return AnyView(BloomNativeEffect(node: node, model: model, namespace: namespace))
}

struct BloomNativeEffect: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var content: BloomTreeSlotView {
        BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace)
    }
    /// For helpers that take erased content.
    private var erasedContent: AnyView { AnyView(content) }
    private var edges: Edge.Set {
        switch node.string("edges") {
        case "top": return .top
        case "bottom": return .bottom
        case "leading": return .leading
        case "trailing": return .trailing
        case "horizontal": return .horizontal
        case "vertical": return .vertical
        default: return .all
        }
    }
    @ViewBuilder var body: some View {
        switch node.type {
        case "effect.drag":
            if #available(iOS 16.0, *) {
                dragContent
            } else { content }
        case "effect.drop":
            if #available(iOS 16.0, *), node.bool("enabled", true) {
                dropContent
            } else { content }
        case "effect.backgroundExtension":
            #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    content.backgroundExtensionEffect(isEnabled: node.bool("enabled", true))
                } else {
                    content
                }
            #else
                content
            #endif
        case "effect.scrollEdge":
            #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    content.scrollEdgeEffectStyle(edgeStyle, for: edges)
                        .scrollEdgeEffectHidden(node.bool("hidden"), for: edges)
                } else {
                    content
                }
            #else
                content
            #endif
        case "effect.safeAreaBar":
            #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    safeAreaBarContent(erasedContent)
                } else {
                    content
                }
            #else
                content
            #endif
        case "effect.transitionSource":
            if #available(iOS 18.0, *), let namespace {
                content.matchedTransitionSource(id: node.string("id"), in: namespace)
            } else {
                content
            }
        case "effect.zoomTransition":
            if reduceMotion {
                content
            } else if #available(iOS 18.0, *), let namespace {
                content.navigationTransition(.zoom(sourceID: node.string("id"), in: namespace))
            } else {
                content
            }
        case "effect.colorScheme":
            content.preferredColorScheme(
                node.string("value") == "dark"
                    ? .dark : node.string("value") == "light" ? .light : nil)
        case "effect.locale":
            content.environment(\.locale, Locale(identifier: node.string("value")))
        case "effect.direction":
            content.environment(
                \.layoutDirection, node.string("value") == "rtl" ? .rightToLeft : .leftToRight)
        case "effect.safeArea":
            if node.bool("ignore", true) {
                content.ignoresSafeArea(.container, edges: edges)
            } else {
                content
            }
        case "effect.clip":
            content.clipShape(
                RoundedRectangle(cornerRadius: max(0, node.number("cornerRadius", 16))))
        case "effect.windowActivity":
            BloomWindowActivityEffect(node: node, model: model, content: erasedContent)
        case "effect.tap":
            BloomTapEffect(node: node, model: model, content: erasedContent)
        default: content
        }
    }
    @available(iOS 16.0, *)
    @ViewBuilder private var dragContent: some View {
        if node.string("kind") == "url", let url = URL(string: node.string("value")),
            url.scheme != nil {
            if node.hasSlot("preview") {
                content.draggable(url) { dragPreview }
            } else { content.draggable(url) }
        } else if node.string("kind") == "text" {
            if node.hasSlot("preview") {
                content.draggable(node.string("value")) { dragPreview }
            } else { content.draggable(node.string("value")) }
        } else { content }
    }

    private var dragPreview: AnyView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).child("preview")
    }

    @available(iOS 16.0, *)
    @ViewBuilder private var dropContent: some View {
        if node.string("kind") == "url" {
            content.dropDestination(for: URL.self) { items, location in
                emitDrop(items.map(\.absoluteString), at: location)
            } isTargeted: { targeted in
                node.emit(model, "targeted", targeted)
            }
        } else {
            content.dropDestination(for: String.self) { items, location in
                emitDrop(items, at: location)
            } isTargeted: { targeted in
                node.emit(model, "targeted", targeted)
            }
        }
    }

    private func emitDrop(_ items: [String], at location: CGPoint) -> Bool {
        guard !items.isEmpty else { return false }
        node.emit(model, "drop", ["items": items, "x": location.x, "y": location.y])
        return true
    }

    #if compiler(>=6.2)
        @available(iOS 26.0, *)
        private var edgeStyle: ScrollEdgeEffectStyle {
            switch node.string("style") {
            case "soft": return .soft
            case "hard": return .hard
            default: return .automatic
            }
        }

        @available(iOS 26.0, *)
        @ViewBuilder private func safeAreaBarContent(_ base: AnyView) -> some View {
            let bar = BloomTreeSlotView(parent: node, slot: "bar", model: model, namespace: namespace)
            let spacing = (node.props["spacing"] as? NSNumber).map { CGFloat($0.doubleValue) }
            if node.string("axis") == "horizontal" {
                switch node.string("edge") {
                case "trailing":
                    base.safeAreaBar(edge: .trailing, spacing: spacing) { bar }
                default:
                    base.safeAreaBar(edge: .leading, spacing: spacing) { bar }
                }
            } else {
                switch node.string("edge") {
                case "bottom":
                    base.safeAreaBar(edge: .bottom, spacing: spacing) { bar }
                default:
                    base.safeAreaBar(edge: .top, spacing: spacing) { bar }
                }
            }
        }
    #endif
}

private struct BloomWindowActivityEffect: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let content: AnyView
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // EnvironmentValues.appearsActive is iOS 18.0 (iOS 18 SDK / Swift 6.0).
        #if compiler(>=6.0)
            if #available(iOS 18.0, *) {
                AppearsActiveReader(node: node, model: model, content: content)
            } else {
                fallbackBody
            }
        #else
            fallbackBody
        #endif
    }

    private var fallbackBody: some View {
        content
            .onAppear { node.emit(model, "active", scenePhase == .active) }
            .bloomOnChange(of: scenePhase) { phase in
                node.emit(model, "active", phase == .active)
            }
    }

    #if compiler(>=6.0)
        @available(iOS 18.0, *)
        private struct AppearsActiveReader: View {
            let node: BloomTreeNode
            let model: BloomPropsModel
            let content: AnyView
            @Environment(\.appearsActive) private var appearsActive

            var body: some View {
                content
                    .onAppear { node.emit(model, "active", appearsActive) }
                    .onChange(of: appearsActive) { _, value in
                        node.emit(model, "active", value)
                    }
            }
        }
    #endif
}

/// iOS side of Dart's `onTap`: a plain button around the content with a
/// press-scale and an optional light haptic, matching the Android effect.
private struct BloomTapEffect: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let content: AnyView

    var body: some View {
        Button {
            if node.bool("haptics", true) {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            node.emit(model, "tap")
        } label: {
            content.contentShape(Rectangle())
        }
        .buttonStyle(BloomPressScaleButtonStyle())
    }
}

private struct BloomPressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
