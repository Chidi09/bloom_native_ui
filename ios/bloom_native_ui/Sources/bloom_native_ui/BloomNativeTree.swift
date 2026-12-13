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
                namespace: namespace)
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
        child.type == "scrollTarget" ? child.string("targetId") : child.id + ":" + child.type
    }

    var body: some View { rendered }

    private var rendered: AnyView {
        if let view = bloomNavigationView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomComponentView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomNativeMapsView(node: node, model: model) {
            return view
        }
        if let view = bloomNativeAuthenticationView(node: node, model: model) {
            return view
        }
        if let view = bloomNativeVisionView(node: node, model: model) {
            return view
        }
        if let view = bloomNativeRichTextEditorView(node: node, model: model) {
            return view
        }
        if let view = bloomChart3DView(node: node, model: model) {
            return view
        }
        if let view = bloomNativeGraphicsView(node: node, model: model) {
            return view
        }
        if let view = bloomCanvasView(node: node) {
            return view
        }
        if let view = bloomNativeLivePhotoView(node: node, model: model) {
            return view
        }
        if let view = bloomNativeTipsTranslationView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomNativeSystemToolsView(node: node, model: model) {
            return view
        }
        if let view = bloomSystemView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomNativeAppleIntelligenceView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomNativeRealityView(node: node, model: model) {
            return view
        }
        if let view = bloomDocumentView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomCommerceAuthView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomApplePayView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomPlatformSheet(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomInteractionView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomApplicationView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomEffectView(node: node, model: model, namespace: namespace) {
            return view
        }
        if let view = bloomMotionView(node: node, model: model, namespace: namespace) {
            return view
        }
        switch node.type {
        case "text":
            if let attr = BloomNativeRichTextHelper.buildAttributedString(
                props: node.props,
                defaultStyle: node.string("style", "body")
            ) {
                return AnyView(
                    Text(attr)
                        .foregroundStyle(
                            node.color("color")
                                ?? (node.bool("secondary") ? Color.secondary : Color.primary)
                        )
                        .lineLimit((node.props["maxLines"] as? Int).map { max(1, $0) }))
            }
            return AnyView(
                Text(node.string("text"))
                    .font(font).fontWeight(node.bool("bold") ? .bold : nil)
                    .foregroundStyle(
                        node.color("color")
                            ?? (node.bool("secondary") ? Color.secondary : Color.primary)
                    )
                    .lineLimit((node.props["maxLines"] as? Int).map { max(1, $0) }))
        case "symbol":
            return AnyView(
                Image(systemName: node.string("name"))
                    .font(.system(size: node.number("size", 24)))
                    .foregroundStyle(node.color("color") ?? Color.primary)
                    .accessibilityLabel(node.string("accessibilityLabel"))
                    .accessibilityHidden(node.props["accessibilityLabel"] == nil))
        case "column":
            return AnyView(
                VStack(alignment: node.horizontalAlignment, spacing: node.number("spacing", 12)) {
                    children
                })
        case "row": return AnyView(HStack(spacing: node.number("spacing", 12)) { children })
        case "stack": return AnyView(ZStack(alignment: node.stackAlignment) { children })
        case "spacer":
            return AnyView(
                Spacer(
                    minLength: (node.props["minLength"] as? NSNumber).map {
                        CGFloat($0.doubleValue)
                    }))
        case "divider": return AnyView(Divider())
        case "padding": return AnyView(child("content").padding(max(0, node.number("all", 16))))
        case "frame":
            return AnyView(
                child("content")
                    .frame(
                        width: (node.props["width"] as? NSNumber).map { max(0, $0.doubleValue) },
                        height: (node.props["height"] as? NSNumber).map { max(0, $0.doubleValue) }
                    )
                    .frame(
                        maxWidth: node.bool("expandWidth") ? .infinity : nil,
                        maxHeight: node.bool("expandHeight") ? .infinity : nil,
                        alignment: node.alignment))
        case "background":
            return AnyView(child("content").background(node.color("color") ?? .clear))
        case "tint": return AnyView(child("content").tint(node.color("color")))
        case "disabled": return AnyView(child("content").disabled(node.bool("value")))
        case "opacity":
            return AnyView(child("content").opacity(min(max(node.number("value", 1), 0), 1)))
        case "navigationTitle":
            return AnyView(
                child("content").navigationTitle(node.string("title"))
                    .navigationBarTitleDisplayMode(node.bool("largeTitle", true) ? .large : .inline)
            )
        case "accessibility":
            return AnyView(child("content").modifier(BloomTreeAccessibility(node: node, model: model)))
        case "scroll":
            return AnyView(BloomTreeScroll(node: node, model: model, namespace: namespace))
        case "scrollTarget":
            return AnyView(BloomTreeScrollTarget(node: node, model: model, namespace: namespace))
        case "list":
            return AnyView(
                BloomTreeList(node: node, model: model, namespace: namespace))
        case "form": return AnyView(BloomTreeForm(node: node, model: model, namespace: namespace))
        case "section":
            return AnyView(
                BloomTreeSection(node: node, model: model, namespace: namespace))
        case "searchSuggestion":
            return AnyView(child("content").searchCompletion(node.string("query")))
        case "searchSuggestions":
            return AnyView(Group { children })
        case "button", "toggle", "slider", "stepper", "textField", "textEditor", "picker",
            "datePicker", "progress", "menu":
            return AnyView(BloomTreeControl(node: node, model: model, namespace: namespace))
        case "glass": return AnyView(BloomTreeGlass(node: node, model: model, namespace: namespace))
        case "glassGroup": return AnyView(BloomTreeGlassGroup(node: node, model: model))
        case "navigation":
            return AnyView(BloomTreeNavigation(node: node, model: model, namespace: namespace))
        case "navigationLink":
            return AnyView(NavigationLink(destination: child("destination")) { child("label") })
        case "tabs": return AnyView(BloomTreeTabs(node: node, model: model, namespace: namespace))
        case "tab": return child("content")
        case "presentation":
            return AnyView(BloomTreePresentation(node: node, model: model, namespace: namespace))
        case "alert": return AnyView(BloomTreeAlert(node: node, model: model, namespace: namespace))
        default:
            if let custom = BloomNativeViewRegistry.builder(for: node.type) {
                return custom(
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
            }
            return AnyView(
                Color.clear.onAppear {
                    model.emit("error", "Unknown native view type: \(node.type)")
                })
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

    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }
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
                    renderer.child("content")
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
            renderer.child("content").scrollTargetLayout()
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

    private var content: AnyView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).child("content")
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
