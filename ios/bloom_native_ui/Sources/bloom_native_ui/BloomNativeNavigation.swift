import SwiftUI

/// Entry point used by the host renderer for native navigation-related nodes.
/// Returning nil leaves unrelated node types to the standard tree renderer.
func bloomNavigationView(
    node: BloomTreeNode,
    model: BloomPropsModel,
    namespace: Namespace.ID?
) -> AnyView? {
    switch node.type {
    case "navigation":
        return AnyView(BloomTreeNavigation(node: node, model: model, namespace: namespace))
    case "navigationLink":
        if #available(iOS 16.0, *), let route = node.props["value"] as? String {
            return AnyView(
                NavigationLink(value: route) {
                    nativeChild(node, "label", model, namespace)
                })
        }
        return AnyView(
            NavigationLink(destination: nativeChild(node, "destination", model, namespace)) {
                nativeChild(node, "label", model, namespace)
            })
    case "navigationStack":
        return AnyView(BloomTreeNavigationStack(node: node, model: model, namespace: namespace))
    case "navigationSplitView":
        if #available(iOS 16.0, *) {
            return AnyView(
                BloomTreeNavigationSplitView(node: node, model: model, namespace: namespace))
        }
        return AnyView(
            NavigationView {
                nativeChild(node, "sidebar", model, namespace)
                nativeChild(node, "detail", model, namespace)
            }.navigationViewStyle(.stack))
    case "tabs":
        return AnyView(BloomTreeTabs(node: node, model: model, namespace: namespace))
    case "tab":
        return AnyView(nativeChild(node, "content", model, namespace))
    case "tabSection":
        return AnyView(BloomTreeTabSectionFallback(node: node, model: model, namespace: namespace))
    case "toolbarGroup", "toolbarSpacer":
        return AnyView(EmptyView())
    default:
        return nil
    }
}

private func nativeChild(
    _ node: BloomTreeNode,
    _ name: String,
    _ model: BloomPropsModel,
    _ namespace: Namespace.ID?
) -> AnyView {
    guard let child = node.slots[name] else { return AnyView(EmptyView()) }
    return AnyView(
        BloomTreeNodeBoxView(
            box: model.box(for: child.id, fallback: child),
            model: model,
            namespace: namespace
        ).id(child.id + ":" + child.type))
}

private struct BloomTreeNavigationStack: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var localPath: [String]?
    @State private var pathRevision = 0

    private var routeIDs: [String] { node.props["routes"] as? [String] ?? [] }
    private var path: Binding<[String]> {
        Binding(
            get: { localPath ?? (node.props["path"] as? [String] ?? []) },
            set: {
                localPath = $0
                pathRevision = node.emit(model, "path", $0)
            }
        )
    }

    @ViewBuilder private var stack: some View {
        if #available(iOS 16.0, *) {
            NavigationStack(path: path) {
                nativeChild(node, "root", model, namespace)
                    .navigationDestination(for: String.self) { route in
                        if routeIDs.contains(route) {
                            nativeChild(node, "route:\(route)", model, namespace)
                        } else {
                            Text("Unknown destination")
                        }
                    }
            }
        } else {
            NavigationView { nativeChild(node, "root", model, namespace) }
                .navigationViewStyle(.stack)
        }
    }

    var body: some View {
        stack
            .modifier(BloomNavigationToolbarRole(role: node.string("toolbarRole")))
            .bloomOnChange(
                of: "\(node.acknowledged(by: model)):\(node.props["path"] as? [String] ?? [])"
            ) { _ in
                if node.acknowledged(by: model) >= pathRevision { localPath = nil }
            }
            .bloomOnChange(of: routeIDs) { _ in localPath = nil }
    }
}

struct BloomNavigationToolbarRole: ViewModifier {
    let role: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            switch role {
            case "navigationStack": content.toolbarRole(.navigationStack)
            case "browser": content.toolbarRole(.browser)
            case "editor": content.toolbarRole(.editor)
            default: content.toolbarRole(.automatic)
            }
        } else {
            content
        }
    }
}

@available(iOS 16.0, *)
private struct BloomTreeNavigationSplitView: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var localVisibility: String?
    @State private var visibilityRevision = 0
    @State private var localInspectorPresented: Bool?
    @State private var inspectorRevision = 0

    private var visibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: {
                switch localVisibility ?? node.string("visibility", "automatic") {
                case "all": .all
                case "doubleColumn": .doubleColumn
                case "detailOnly": .detailOnly
                default: .automatic
                }
            },
            set: { value in
                let name: String
                switch value {
                case .all: name = "all"
                case .doubleColumn: name = "doubleColumn"
                case .detailOnly: name = "detailOnly"
                default: name = "automatic"
                }
                localVisibility = name
                visibilityRevision = node.emit(model, "visibility", name)
            }
        )
    }
    private var inspectorPresented: Binding<Bool> {
        Binding(
            get: { localInspectorPresented ?? node.bool("inspectorPresented") },
            set: {
                localInspectorPresented = $0
                inspectorRevision = node.emit(model, "inspector", $0)
            }
        )
    }

    private var split: AnyView {
        let sidebar = nativeChild(node, "sidebar", model, namespace)
        let content = nativeChild(node, "content", model, namespace)
        let detail = nativeChild(node, "detail", model, namespace)
        let sidebarWidth = (node.props["sidebarWidth"] as? NSNumber)?.doubleValue
        if node.slots["content"] != nil {
            return AnyView(
                NavigationSplitView(columnVisibility: visibility) {
                    if let sidebarWidth {
                        sidebar.navigationSplitViewColumnWidth(CGFloat(sidebarWidth))
                    } else {
                        sidebar
                    }
                } content: {
                    content
                } detail: {
                    detail
                }
            )
        }
        return AnyView(
            NavigationSplitView(columnVisibility: visibility) {
                if let sidebarWidth {
                    sidebar.navigationSplitViewColumnWidth(CGFloat(sidebarWidth))
                } else {
                    sidebar
                }
            } detail: {
                detail
            }
        )
    }

    @ViewBuilder private var withInspector: some View {
        if #available(iOS 17.0, *), node.slots["inspector"] != nil {
            let width = (node.props["inspectorWidth"] as? NSNumber)?.doubleValue
            split.inspector(isPresented: inspectorPresented) {
                if let width {
                    nativeChild(node, "inspector", model, namespace).inspectorColumnWidth(
                        CGFloat(width))
                } else {
                    nativeChild(node, "inspector", model, namespace)
                }
            }
        } else {
            split
        }
    }

    var body: some View {
        withInspector
            .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.string("visibility"))") {
                _ in
                if node.acknowledged(by: model) >= visibilityRevision { localVisibility = nil }
            }
            .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.bool("inspectorPresented"))")
        { _ in
            if node.acknowledged(by: model) >= inspectorRevision { localInspectorPresented = nil }
        }
    }
}

private struct BloomTreeTabSectionFallback: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    var body: some View {
        VStack(alignment: .leading) {
            Text(node.string("title")).font(.headline)
            ForEach(node.children) { child in
                BloomTreeNodeBoxView(
                    box: model.box(for: child.id, fallback: child),
                    model: model,
                    namespace: namespace
                )
            }
        }
    }
}
