import SwiftUI

struct BloomTreeGlass: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    var namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var content: AnyView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).child("content")
    }

    @ViewBuilder var body: some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                identifiedGlass
            } else {
                fallback
            }
        #else
            fallback
        #endif
    }

    @ViewBuilder private var fallback: some View {
        if node.string("material") == "identity" {
            content
        } else {
            switch node.string("shape") {
            case "circle": content.background(.ultraThinMaterial, in: Circle())
            case "capsule": content.background(.ultraThinMaterial, in: Capsule())
            default:
                content.background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: node.number("cornerRadius", 24)))
            }
        }
    }

    #if compiler(>=6.2)
        @available(iOS 26.0, *)
        private var material: Glass {
            let base: Glass
            switch node.string("material") {
            case "clear": base = .clear
            case "identity": base = .identity
            default: base = .regular
            }
            return base.tint(node.color("tint")).interactive(node.bool("interactive"))
        }
        @available(iOS 26.0, *)
        @ViewBuilder private var shapedGlass: some View {
            switch node.string("shape") {
            case "circle": content.glassEffect(material, in: .circle)
            case "capsule": content.glassEffect(material, in: .capsule)
            default:
                content.glassEffect(
                    material, in: .rect(cornerRadius: max(0, node.number("cornerRadius", 24))))
            }
        }
        @available(iOS 26.0, *)
        private var transition: GlassEffectTransition {
            switch node.string("transition") {
            case "materialize": return .materialize
            case "identity": return .identity
            default: return .matchedGeometry
            }
        }
        @available(iOS 26.0, *)
        @ViewBuilder private var identifiedGlass: some View {
            if let namespace {
                shapedGlass
                    .glassEffectID(node.props["effectId"] as? String, in: namespace)
                    .glassEffectUnion(id: node.props["unionId"] as? String, namespace: namespace)
                    .glassEffectTransition(reduceMotion ? .identity : transition)
            } else {
                shapedGlass
            }
        }
    #endif
}

struct BloomTreeGlassGroup: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var children: some View {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).children
    }
    @ViewBuilder private var layout: some View {
        if node.string("axis") == "vertical" {
            VStack(spacing: node.number("layoutSpacing", 12)) { children }
        } else {
            HStack(spacing: node.number("layoutSpacing", 12)) { children }
        }
    }
    @ViewBuilder private var container: some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: max(0, node.number("spacing", 20))) { layout }
            } else {
                layout
            }
        #else
            layout
        #endif
    }
    var body: some View {
        container.animation(
            node.bool("animate", true) && !reduceMotion
                ? .spring(response: 0.35, dampingFraction: 0.8) : nil,
            value: node.children.map(\.id))
    }
}
