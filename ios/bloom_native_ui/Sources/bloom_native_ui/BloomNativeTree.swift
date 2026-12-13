import SwiftUI
import UIKit

/// Resolves child and slot ids to the current nodes of one host.
final class BloomNodeResolver {
    weak var model: BloomPropsModel?

    func node(_ id: String) -> BloomTreeNode? { model?.existingBox(for: id)?.node }
}

/// One native tree node. Children and slots are stored as ids and resolved
/// through the host's node table when read, so a parent always sees the
/// current version of a child that was patched on its own.
struct BloomTreeNode: Identifiable {
    let id: String
    let type: String
    let props: [String: Any]
    let childIds: [String]
    let slotIds: [String: String]
    let resolver: BloomNodeResolver?

    /// Parses one node of a nested tree map, keeping only its child ids.
    init(_ map: [String: Any], resolver: BloomNodeResolver? = nil) {
        id = map["id"] as? String ?? "root"
        type = map["type"] as? String ?? "empty"
        props = map["props"] as? [String: Any] ?? [:]
        childIds = (map["children"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }
        slotIds = (map["slots"] as? [String: [String: Any]] ?? [:]).compactMapValues { $0["id"] as? String }
        self.resolver = resolver
    }

    /// Parses one flattened node from a `patchTree` update.
    init(flat map: [String: Any], resolver: BloomNodeResolver?) {
        id = map["id"] as? String ?? "root"
        type = map["type"] as? String ?? "empty"
        props = map["props"] as? [String: Any] ?? [:]
        childIds = map["childIds"] as? [String] ?? []
        slotIds = map["slotIds"] as? [String: String] ?? [:]
        self.resolver = resolver
    }

    var children: [BloomTreeNode] { childIds.compactMap { resolver?.node($0) } }

    var slots: [String: BloomTreeNode] {
        slotIds.compactMapValues { resolver?.node($0) }
    }

    /// One slot's current node, without resolving the other slots.
    func slot(_ name: String) -> BloomTreeNode? {
        slotIds[name].flatMap { resolver?.node($0) }
    }

    func hasSlot(_ name: String) -> Bool { slotIds[name] != nil }

    func isStructurallyEqual(to other: BloomTreeNode) -> Bool {
        id == other.id
            && type == other.type
            && childIds == other.childIds
            && slotIds == other.slotIds
            && NSDictionary(dictionary: props).isEqual(to: other.props)
    }

    func string(_ key: String, _ fallback: String = "") -> String {
        props[key] as? String ?? fallback
    }
    func bool(_ key: String, _ fallback: Bool = false) -> Bool { props[key] as? Bool ?? fallback }
    func number(_ key: String, _ fallback: Double = 0) -> Double {
        let value = (props[key] as? NSNumber)?.doubleValue ?? fallback
        return value.isFinite ? value : fallback
    }
    func color(_ key: String) -> Color? {
        guard let n = props[key] as? NSNumber else { return nil }
        let v = UInt32(truncating: n)
        return Color(
            .sRGB, red: Double((v >> 16) & 255) / 255,
            green: Double((v >> 8) & 255) / 255,
            blue: Double(v & 255) / 255, opacity: Double((v >> 24) & 255) / 255)
    }
    var horizontalAlignment: HorizontalAlignment {
        switch string("alignment") {
        case "center": return .center
        case "trailing": return .trailing
        default: return .leading
        }
    }
    /// `BloomNativeStack` alignment names, shared with Android's Box mapping.
    var stackAlignment: Alignment {
        switch string("alignment") {
        case "topLeading", "topStart": return .topLeading
        case "topCenter", "top": return .top
        case "topTrailing", "topEnd": return .topTrailing
        case "leading", "centerStart": return .leading
        case "trailing", "centerEnd": return .trailing
        case "bottomLeading", "bottomStart": return .bottomLeading
        case "bottomCenter", "bottom": return .bottom
        case "bottomTrailing", "bottomEnd": return .bottomTrailing
        default: return .center
        }
    }
    var alignment: Alignment {
        switch string("alignment") {
        case "leading": return .leading
        case "trailing": return .trailing
        default: return .center
        }
    }
    @discardableResult
    func emit(_ model: BloomPropsModel, _ name: String, _ value: Any? = nil) -> Int {
        model.emitTreeEvent(id: id, name: name, value: value)
    }
    func acknowledged(by model: BloomPropsModel) -> Int {
        model.acknowledged(for: id)
    }
}

struct BloomNativeTreeView: View {
    @ObservedObject var model: BloomPropsModel
    @Namespace private var namespace
    @Environment(\.layoutDirection) private var systemLayoutDirection
    @Environment(\.locale) private var systemLocale
    var body: some View {
        let box = model.existingBox(for: model.rootId) ?? {
            let rootNode = BloomTreeNode(model.props["root"] as? [String: Any] ?? [:], resolver: model.resolver)
            return model.box(for: rootNode.id, fallback: rootNode)
        }()
        BloomTreeNodeBoxView(
            box: box,
            model: model,
            namespace: namespace
        )
        .environment(\.layoutDirection, layoutDirection)
        .environment(\.locale, locale)
    }

    private var layoutDirection: LayoutDirection {
        switch model.layoutDirectionProp ?? (model.props["layoutDirection"] as? String) {
        case "rtl": return .rightToLeft
        case "ltr": return .leftToRight
        default: return systemLayoutDirection
        }
    }

    private var locale: Locale {
        let identifier = model.localeProp ?? (model.props["locale"] as? String)
        guard let identifier, !identifier.isEmpty else {
            return systemLocale
        }
        return Locale(identifier: identifier)
    }
}

struct BloomTreeNodeBoxView: View {
    @ObservedObject var box: BloomNodeBox
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil

    var body: some View {
        let _ = box.acknowledgedRevision
        BloomTreeNodeView(node: box.node, model: model, namespace: namespace)
    }
}

/// A node no built-in renderer handles: an app-registered custom view, or an
/// error reported to Dart.
struct BloomUnhandledNodeView: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil

    var body: some View {
        if let custom = BloomNativeViewRegistry.builder(for: node.type) {
            custom(
                BloomNativeViewContext(
                    props: node.props,
                    children: node.children.map {
                        AnyView(BloomTreeNodeBoxView(box: model.box(for: $0.id, fallback: $0), model: model, namespace: namespace))
                    },
                    slots: node.slots.mapValues {
                        AnyView(BloomTreeNodeBoxView(box: model.box(for: $0.id, fallback: $0), model: model, namespace: namespace))
                    },
                    emit: { name, value in node.emit(model, name, value) }
                ))
        } else {
            Color.clear.onAppear {
                model.emit("error", "Unknown native view type: \(node.type)")
            }
        }
    }
}

/// SwiftUI identity of a rendered child: a scroll target's id, so scroll
/// positions can address it, otherwise its node id and type, so a slot whose
/// node changes type starts with fresh state.
func bloomSwiftUIIdentity(for child: BloomTreeNode) -> String {
    child.type == "scrollTarget" ? child.string("targetId") : child.id + ":" + child.type
}

/// Children of a lazy container, iterated by id. Each item looks up its own
/// box, and as it appears it prefetches the images of the next few items at
/// the display scale this view is rendered at.
struct BloomPrefetchingChildren: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil
    let identity: (BloomTreeNode) -> String
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ForEach(node.childIds, id: \.self) { childId in
            if let box = model.existingBox(for: childId) {
                BloomTreeNodeBoxView(box: box, model: model, namespace: namespace)
                    .id(identity(box.node))
                    .onAppear {
                        guard let index = node.childIds.firstIndex(of: childId) else { return }
                        BloomImagePrefetcher.prefetch(
                            after: index, in: node.childIds, resolver: model.resolver,
                            scale: displayScale)
                    }
            }
        }
    }
}

/// Renders one slot of [parent] through its observed box, so the slot
/// refreshes when only its own node is patched.
struct BloomTreeSlotView: View {
    let parent: BloomTreeNode
    let slot: String
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil

    var body: some View {
        if let child = parent.slot(slot) {
            BloomTreeNodeBoxView(
                box: model.box(for: child.id, fallback: child),
                model: model,
                namespace: namespace
            ).id(bloomSwiftUIIdentity(for: child))
        }
    }
}

struct BloomTreeNodeView: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil

    func child(_ name: String) -> AnyView {
        guard let child = node.slot(name) else { return AnyView(EmptyView()) }
        return AnyView(
            BloomTreeNodeBoxView(
                box: model.box(for: child.id, fallback: child),
                model: model,
                namespace: namespace
            ).id(swiftUIIdentity(for: child)))
    }
    /// Children, iterated by id: each row looks up its own box, so no array
    /// of child nodes is built for the whole container.
    var children: some View {
        ForEach(node.childIds, id: \.self) { childId in
            if let box = model.existingBox(for: childId) {
                BloomTreeNodeBoxView(box: box, model: model, namespace: namespace)
                    .id(swiftUIIdentity(for: box.node))
            }
        }
    }

    /// Children of a lazy container: each item, as it appears, prefetches
    /// the images of the next few items.
    var prefetchingChildren: some View {
        BloomPrefetchingChildren(node: node, model: model, namespace: namespace) { child in
            swiftUIIdentity(for: child)
        }
    }

    private func swiftUIIdentity(for child: BloomTreeNode) -> String {
        bloomSwiftUIIdentity(for: child)
    }

    /// Hot node families render as typed views; the rest are erased behind
    /// one `AnyView` branch, so the body's type stays small.
    var body: some View {
        switch BloomNodeDispatch.family(for: node) {
        case .core: coreBody
        case .feed: BloomFeedNodeView(node: node, model: model, namespace: namespace)
        case .motion: BloomNativeMotionEffect(node: node, model: model, namespace: namespace)
        case .effect: BloomNativeEffect(node: node, model: model, namespace: namespace)
        case let family:
            if let view = erasedFamilyView(family) {
                view
            } else {
                // A family declined the node (a `graphics` node with an
                // unknown shape): report it like any unknown type.
                BloomUnhandledNodeView(node: node, model: model, namespace: namespace)
            }
        }
    }

    private func erasedFamilyView(_ family: BloomNodeFamily) -> AnyView? {
        switch family {
        case .core, .feed, .motion, .effect: return nil
        case .navigation: return bloomNavigationView(node: node, model: model, namespace: namespace)
        case .component: return bloomComponentView(node: node, model: model, namespace: namespace)
        case .maps: return bloomNativeMapsView(node: node, model: model)
        case .authentication: return bloomNativeAuthenticationView(node: node, model: model)
        case .vision: return bloomNativeVisionView(node: node, model: model)
        case .richTextEditor: return bloomNativeRichTextEditorView(node: node, model: model)
        case .chart3D: return bloomChart3DView(node: node, model: model)
        case .graphics: return bloomNativeGraphicsView(node: node, model: model)
        case .canvas: return bloomCanvasView(node: node)
        case .livePhoto: return bloomNativeLivePhotoView(node: node, model: model)
        case .tipsTranslation:
            return bloomNativeTipsTranslationView(node: node, model: model, namespace: namespace)
        case .systemTools: return bloomNativeSystemToolsView(node: node, model: model)
        case .system: return bloomSystemView(node: node, model: model, namespace: namespace)
        case .appleIntelligence:
            return bloomNativeAppleIntelligenceView(node: node, model: model, namespace: namespace)
        case .reality: return bloomNativeRealityView(node: node, model: model)
        case .document: return bloomDocumentView(node: node, model: model, namespace: namespace)
        case .commerceAuth: return bloomCommerceAuthView(node: node, model: model, namespace: namespace)
        case .applePay: return bloomApplePayView(node: node, model: model, namespace: namespace)
        case .platformSheet: return bloomPlatformSheet(node: node, model: model, namespace: namespace)
        case .interaction: return bloomInteractionView(node: node, model: model, namespace: namespace)
        case .application: return bloomApplicationView(node: node, model: model, namespace: namespace)
        }
    }

    /// A slot rendered through its observed box, without type erasure.
    @ViewBuilder private func slotContent(_ name: String) -> some View {
        if let slot = node.slot(name) {
            BloomTreeNodeBoxView(
                box: model.box(for: slot.id, fallback: slot),
                model: model,
                namespace: namespace
            ).id(swiftUIIdentity(for: slot))
        }
    }



    /// Built-in layout, text and control nodes, rendered without `AnyView`.
    @ViewBuilder private var coreBody: some View {
        switch node.type {
        case "text":
            if let attr = BloomNativeRichTextHelper.buildAttributedString(
                props: node.props,
                defaultStyle: node.string("style", "body")
            ) {
                Text(attr)
                    .foregroundStyle(
                        node.color("color")
                            ?? (node.bool("secondary") ? Color.secondary : Color.primary)
                    )
                    .lineLimit((node.props["maxLines"] as? Int).map { max(1, $0) })
            } else {
                Text(node.string("text"))
                    .font(font).fontWeight(node.bool("bold") ? .bold : nil)
                    .foregroundStyle(
                        node.color("color")
                            ?? (node.bool("secondary") ? Color.secondary : Color.primary)
                    )
                    .lineLimit((node.props["maxLines"] as? Int).map { max(1, $0) })
            }
        case "symbol":
            Image(systemName: node.string("name"))
                .font(.system(size: node.number("size", 24)))
                .foregroundStyle(node.color("color") ?? Color.primary)
                .accessibilityLabel(node.string("accessibilityLabel"))
                .accessibilityHidden(node.props["accessibilityLabel"] == nil)
        case "column":
            VStack(alignment: node.horizontalAlignment, spacing: node.number("spacing", 12)) {
                children
            }
        case "row": HStack(spacing: node.number("spacing", 12)) { children }
        case "stack": ZStack(alignment: node.stackAlignment) { children }
        case "spacer":
            Spacer(
                minLength: (node.props["minLength"] as? NSNumber).map {
                    CGFloat($0.doubleValue)
                })
        case "divider": Divider()
        case "padding": slotContent("content").padding(max(0, node.number("all", 16)))
        case "frame":
            slotContent("content")
                .frame(
                    width: (node.props["width"] as? NSNumber).map { max(0, $0.doubleValue) },
                    height: (node.props["height"] as? NSNumber).map { max(0, $0.doubleValue) }
                )
                .frame(
                    maxWidth: node.bool("expandWidth") ? .infinity : nil,
                    maxHeight: node.bool("expandHeight") ? .infinity : nil,
                    alignment: node.alignment)
        case "background":
            slotContent("content").background(node.color("color") ?? .clear)
        case "tint": slotContent("content").tint(node.color("color"))
        case "disabled": slotContent("content").disabled(node.bool("value"))
        case "opacity":
            slotContent("content").opacity(min(max(node.number("value", 1), 0), 1))
        case "navigationTitle":
            slotContent("content").navigationTitle(node.string("title"))
                .navigationBarTitleDisplayMode(node.bool("largeTitle", true) ? .large : .inline)
        case "accessibility":
            slotContent("content").modifier(BloomTreeAccessibility(node: node, model: model))
        case "scroll":
            BloomTreeScroll(node: node, model: model, namespace: namespace)
        case "scrollTarget":
            BloomTreeScrollTarget(node: node, model: model, namespace: namespace)
        case "list":
            BloomTreeList(node: node, model: model, namespace: namespace)
        case "form": BloomTreeForm(node: node, model: model, namespace: namespace)
        case "section":
            BloomTreeSection(node: node, model: model, namespace: namespace)
        case "searchSuggestion":
            slotContent("content").searchCompletion(node.string("query"))
        case "searchSuggestions":
            Group { children }
        case "button", "toggle", "slider", "stepper", "textField", "textEditor", "picker",
            "datePicker", "progress", "menu":
            BloomTreeControl(node: node, model: model, namespace: namespace)
        case "glass": BloomTreeGlass(node: node, model: model, namespace: namespace)
        case "glassGroup": BloomTreeGlassGroup(node: node, model: model)
        case "presentation":
            BloomTreePresentation(node: node, model: model, namespace: namespace)
        case "alert": BloomTreeAlert(node: node, model: model, namespace: namespace)
        default:
            BloomUnhandledNodeView(node: node, model: model, namespace: namespace)
        }
    }

    private var font: Font {
        switch node.string("style") {
        case "largeTitle": return .largeTitle
        case "title": return .title
        case "title2": return .title2
        case "title3": return .title3
        case "headline": return .headline
        case "subheadline": return .subheadline
        case "callout": return .callout
        case "footnote": return .footnote
        case "caption": return .caption
        case "caption2": return .caption2
        default: return .body
        }
    }
}

private struct BloomTreeScroll: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var localTarget: String?
    @State private var hasLocalTarget = false
    @State private var targetRevision = 0

    private var targetSignature: String {
        "\(node.acknowledged(by: model)):\(String(describing: node.props["targetId"] ?? NSNull()))"
    }
    private var target: Binding<String?> {
        Binding(
            get: { hasLocalTarget ? localTarget : node.props["targetId"] as? String },
            set: {
                localTarget = $0
                hasLocalTarget = true
                targetRevision = node.emit(model, "target", $0)
            })
    }
    private var axis: Axis.Set {
        node.string("axis") == "horizontal" ? .horizontal : .vertical
    }

    var body: some View {
        Group {
            if #available(iOS 17.0, *) {
                scrollViewWithTargets
            } else {
                ScrollView(axis, showsIndicators: node.bool("showsIndicators", true)) {
                    BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace)
                }
            }
        }
        .bloomOnChange(of: targetSignature) { _ in
            if node.acknowledged(by: model) >= targetRevision { hasLocalTarget = false }
        }
    }

    @available(iOS 17.0, *)
    @ViewBuilder private var scrollViewWithTargets: some View {
        let scroll = ScrollView(axis, showsIndicators: node.bool("showsIndicators", true)) {
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace)
                .scrollTargetLayout()
        }.scrollPosition(id: target, anchor: anchor)

        switch node.string("targetBehavior") {
        case "paging": scroll.scrollTargetBehavior(.paging)
        case "viewAligned": scroll.scrollTargetBehavior(.viewAligned)
        default: scroll
        }
    }

    private var anchor: UnitPoint? {
        switch node.string("anchor") {
        case "leading": .leading
        case "center": .center
        case "trailing": .trailing
        case "top": .top
        case "bottom": .bottom
        default: nil
        }
    }
}

private struct BloomTreeScrollTarget: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?

    private var content: BloomTreeSlotView {
        BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace)
    }

    @ViewBuilder var body: some View {
        if #available(iOS 18.0, *) {
            content
                .id(node.string("targetId"))
                .onScrollVisibilityChange(
                    threshold: min(max(node.number("visibilityThreshold", 0.5), 0), 1)) {
                        node.emit(model, "visibility", $0)
                    }
        } else {
            content.id(node.string("targetId"))
        }
    }
}

private struct BloomTreeList: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?

    var body: some View {
        list
            .modifier(BloomTreeListSectionSpacing(node: node))
            .modifier(BloomTreeListSectionIndex(node: node))
    }

    private var list: some View {
        List {
            BloomPrefetchingChildren(node: node, model: model, namespace: namespace) { child in
                child.id + ":" + child.type
            }
        }
    }
}

private struct BloomTreeListSectionSpacing: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            switch node.string("sectionSpacing") {
            case "compact":
                content.listSectionSpacing(.compact)
            case "custom":
                content.listSectionSpacing(
                    CGFloat(node.number("sectionSpacingPoints", 0)))
            default:
                content
            }
        } else {
            content
        }
    }
}

private struct BloomTreeListSectionIndex: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            switch node.string("sectionIndexVisibility") {
            case "visible": content.listSectionIndexVisibility(.visible)
            case "hidden": content.listSectionIndexVisibility(.hidden)
            default: content
            }
        } else {
            content
        }
    }
}

private struct BloomTreeSection: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?

    var body: some View {
        section
            .modifier(BloomTreeSectionIndexLabel(label: node.props["indexLabel"] as? String))
            .modifier(BloomTreeSectionMargins(node: node))
            .modifier(BloomTreeSectionSpacing(node: node))
    }

    @ViewBuilder private var section: some View {
        if node.props["title"] != nil || node.props["footer"] != nil {
            Section {
                children
            } header: {
                if node.props["title"] != nil { Text(node.string("title")) }
            } footer: {
                if node.props["footer"] != nil { Text(node.string("footer")) }
            }
        } else {
            Section { children }
        }
    }

    private var children: some View {
        BloomPrefetchingChildren(node: node, model: model, namespace: namespace) { child in
            child.id + ":" + child.type
        }
    }
}

private struct BloomTreeSectionIndexLabel: ViewModifier {
    let label: String?

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), let label, !label.isEmpty {
            content.sectionIndexLabel(Text(label))
        } else {
            content
        }
    }
}

private struct BloomTreeSectionMargins: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), let margins = node.props["margins"] as? [String: Any] {
            content
                .listSectionMargins(.leading, cgFloat(margins["leading"]))
                .listSectionMargins(.trailing, cgFloat(margins["trailing"]))
                .listSectionMargins(.top, cgFloat(margins["top"]))
                .listSectionMargins(.bottom, cgFloat(margins["bottom"]))
        } else {
            content
        }
    }

    private func cgFloat(_ value: Any?) -> CGFloat? {
        guard let number = value as? NSNumber else { return nil }
        let result = number.doubleValue
        return result.isFinite && result >= 0 ? CGFloat(result) : nil
    }
}

private struct BloomTreeSectionSpacing: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 17.0, *),
            let value = (node.props["sectionSpacing"] as? NSNumber)?.doubleValue,
            value.isFinite, value >= 0
        {
            content.listSectionSpacing(CGFloat(value))
        } else {
            content
        }
    }
}

private struct BloomTreeAccessibility: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @AccessibilityFocusState private var accessibilityFocused: Bool
    @State private var lastAccessibilityFocusProp: Bool?
    @State private var suppressAccessibilityFocusEvent = false

    private var accessibilityFocusSignature: String {
        "\(node.acknowledged(by: model)):\(String(describing: node.props["accessibilityFocused"] ?? NSNull()))"
    }

    func body(content: Content) -> some View {
        var view = AnyView(content)
        switch node.string("children") {
        case "combine": view = AnyView(view.accessibilityElement(children: .combine))
        case "contain": view = AnyView(view.accessibilityElement(children: .contain))
        case "ignore": view = AnyView(view.accessibilityElement(children: .ignore))
        default: break
        }
        if let label = node.props["label"] as? String {
            view = AnyView(view.accessibilityLabel(label))
        }
        if let value = node.props["value"] as? String {
            view = AnyView(view.accessibilityValue(value))
        }
        if let hint = node.props["hint"] as? String {
            view = AnyView(view.accessibilityHint(hint))
        }
        if let identifier = node.props["identifier"] as? String {
            view = AnyView(view.accessibilityIdentifier(identifier))
        }
        let names = Set(node.props["traits"] as? [String] ?? [])
        var traits: AccessibilityTraits = []
        if names.contains("button") { _ = traits.insert(.isButton) }
        if names.contains("header") { _ = traits.insert(.isHeader) }
        if names.contains("selected") { _ = traits.insert(.isSelected) }
        if names.contains("link") { _ = traits.insert(.isLink) }
        if names.contains("image") { _ = traits.insert(.isImage) }
        if names.contains("staticText") { _ = traits.insert(.isStaticText) }
        view = AnyView(view.accessibilityAddTraits(traits))
        for action in node.props["actions"] as? [[String: Any]] ?? [] {
            guard let id = action["id"] as? String, let title = action["label"] as? String else { continue }
            view = AnyView(view.accessibilityAction(named: Text(title)) {
                node.emit(model, "action", id)
            })
        }
        if node.bool("adjustable") {
            view = AnyView(view.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: node.emit(model, "adjust", "increment")
                case .decrement: node.emit(model, "adjust", "decrement")
                @unknown default: break
                }
            })
        }
        view = AnyView(view.accessibilityFocused($accessibilityFocused))
        return view
            .accessibilityHidden(node.bool("hidden"))
            .onAppear(perform: synchronizeAccessibilityFocus)
            .bloomOnChange(of: accessibilityFocusSignature) { _ in
                synchronizeAccessibilityFocus()
            }
            .bloomOnChange(of: accessibilityFocused) { value in
                guard node.bool("hasAccessibilityFocusHandler") else { return }
                if suppressAccessibilityFocusEvent {
                    suppressAccessibilityFocusEvent = false
                    return
                }
                node.emit(model, "accessibilityFocus", value)
            }
    }

    private func synchronizeAccessibilityFocus() {
        guard let requested = node.props["accessibilityFocused"] as? Bool else { return }
        let propChanged = lastAccessibilityFocusProp.map { $0 != requested } ?? true
        lastAccessibilityFocusProp = requested
        guard propChanged, accessibilityFocused != requested else { return }
        suppressAccessibilityFocusEvent = true
        accessibilityFocused = requested
    }
}


private struct BloomTreeForm: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    private var form: some View {
        Form { BloomTreeNodeView(node: node, model: model, namespace: namespace).children }
    }
    @ViewBuilder var body: some View {
        if #available(iOS 16.0, *) {
            switch node.string("style") {
            case "grouped": form.formStyle(.grouped)
            case "columns": form.formStyle(.columns)
            default: form.formStyle(.automatic)
            }
        } else if node.string("style", "automatic") == "automatic" {
            form
        } else {
            bloomUnsupportedComponent(node: node, model: model,
                feature: "SwiftUI Form styles", minimumIOSVersion: 16, content: AnyView(form))
        }
    }
}

/// Renderer family for each node type, so a node is dispatched with one
/// dictionary lookup instead of asking every family in turn.
enum BloomNodeFamily {
    case core, feed, navigation, component, maps, authentication, vision, richTextEditor, chart3D, graphics, canvas, livePhoto, tipsTranslation, systemTools, system, appleIntelligence, reality, document, commerceAuth, applePay, platformSheet, interaction, application, effect, motion
}

enum BloomNodeDispatch {
    /// Built from each family's `node.type` cases. `.feed` holds the scrolling
    /// feed primitives that render as typed views. Where two families list a
    /// type, the one that came first in the old lookup order keeps it
    /// (`system.map` stays with Maps).
    static let table: [String: BloomNodeFamily] = [
        "activityRings": .application,
        "applePayAuthorization": .applePay,
        "applePayButton": .commerceAuth,
        "asyncImage": .feed,
        "authentication.local": .authentication,
        "authentication.passkey": .authentication,
        "authentication.webSession": .authentication,
        "canvas": .canvas,
        "chart": .component,
        "chart3d": .chart3D,
        "collectionRow": .component,
        "colorPicker": .component,
        "contentUnavailable": .component,
        "contextMenu": .component,
        "controlGroup": .component,
        "disclosureGroup": .component,
        "editableList": .component,
        "effect.backgroundExtension": .effect,
        "effect.blur": .motion,
        "effect.clip": .effect,
        "effect.clipShape": .motion,
        "effect.colorScheme": .effect,
        "effect.direction": .effect,
        "effect.drag": .effect,
        "effect.drop": .effect,
        "effect.locale": .effect,
        "effect.offset": .motion,
        "effect.rotation": .motion,
        "effect.safeArea": .effect,
        "effect.safeAreaBar": .effect,
        "effect.scale": .motion,
        "effect.scrollEdge": .effect,
        "effect.tap": .effect,
        "effect.transitionSource": .effect,
        "effect.windowActivity": .effect,
        "effect.zoomTransition": .effect,
        "gauge": .component,
        "graphics": .graphics,
        "grid": .component,
        "gridRow": .component,
        "groupBox": .component,
        "label": .feed,
        "labeledContent": .component,
        "lazyGrid": .feed,
        "lazyHStack": .feed,
        "lazyVStack": .feed,
        "link": .component,
        "multiDatePicker": .component,
        "nativeMenuBar": .interaction,
        "nativeStatusBar": .interaction,
        "nativeTextView": .interaction,
        "navigation": .navigation,
        "navigationLink": .navigation,
        "navigationSplitView": .navigation,
        "navigationStack": .navigation,
        "outlineGroup": .component,
        "pageView": .component,
        "platform.contactPicker": .platformSheet,
        "platform.eventEditor": .platformSheet,
        "platform.eventViewer": .platformSheet,
        "platform.mailComposer": .platformSheet,
        "platform.messageComposer": .platformSheet,
        "platform.safariSheet": .platformSheet,
        "popoverTip": .tipsTranslation,
        "refreshable": .component,
        "requestReview": .commerceAuth,
        "richTextEditor": .richTextEditor,
        "signInWithApple": .commerceAuth,
        "store": .commerceAuth,
        "storeProduct": .commerceAuth,
        "subscriptionStore": .commerceAuth,
        "swipeActions": .component,
        "system.camera": .system,
        "system.documentExporter": .system,
        "system.documentPicker": .system,
        "system.documentScanner": .document,
        "system.imagePlayground": .appleIntelligence,
        "system.livePhoto": .livePhoto,
        "system.lookAround": .maps,
        "system.map": .maps,
        "system.pdf": .document,
        "system.pencilCanvas": .document,
        "system.photoPicker": .system,
        "system.quickLook": .system,
        "system.realityView": .reality,
        "system.shareSheet": .system,
        "system.video": .system,
        "system.webView": .system,
        "systemTools.addWalletPass": .systemTools,
        "systemTools.broadcastPicker": .systemTools,
        "systemTools.mediaPicker": .systemTools,
        "systemTools.print": .systemTools,
        "tab": .navigation,
        "tabSection": .navigation,
        "table": .component,
        "tabs": .navigation,
        "tipView": .tipsTranslation,
        "toolbarGroup": .navigation,
        "toolbarSpacer": .navigation,
        "translationPresentation": .tipsTranslation,
        "viewThatFits": .component,
        "vision.dataScanner": .vision,
        "vision.imageAnalysis": .vision,
    ]

    static func family(for node: BloomTreeNode) -> BloomNodeFamily {
        // Motion animates opacity only when the node carries an animation.
        if node.type == "opacity" {
            return node.props["animation"] != nil ? .motion : .core
        }
        return table[node.type] ?? .core
    }
}

