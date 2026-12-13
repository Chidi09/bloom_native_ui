import SwiftUI

struct BloomTreeNavigation: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil
    @State private var localSearch: String?
    @State private var searchRevision = 0
    @State private var localSearchPresented: Bool?
    @State private var searchPresentedRevision = 0
    @State private var localSearchScope: String?
    @State private var searchScopeRevision = 0
    @FocusState private var searchIsFocused: Bool
    @State private var searchFocusRevision = 0
    @State private var submittedSearch = false
    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }
    private var titleMenuItems: some View {
        ForEach(node.slot("titleMenu")?.children ?? []) { item in
            BloomTreeNodeBoxView(
                box: model.box(for: item.id, fallback: item),
                model: model,
                namespace: namespace
            )
        }
    }
    private var search: Binding<String> {
        Binding(
            get: { localSearch ?? node.string("searchText") },
            set: {
                localSearch = $0
                searchRevision = node.emit(model, "search", $0)
            })
    }
    private var searchPresented: Binding<Bool> {
        Binding(
            get: { localSearchPresented ?? node.bool("searchPresented") },
            set: {
                if $0 { submittedSearch = false }
                else if (localSearchPresented ?? node.bool("searchPresented")) && !submittedSearch {
                    node.emit(model, "searchCancelled")
                }
                localSearchPresented = $0
                searchPresentedRevision = node.emit(model, "searchPresented", $0)
            })
    }
    private var searchScope: Binding<String> {
        Binding(
            get: { localSearchScope ?? node.string("searchScope", searchScopes.first?.id ?? "") },
            set: {
                localSearchScope = $0
                searchScopeRevision = node.emit(model, "searchScope", $0)
            })
    }
    @ViewBuilder private func searchOptions<V: View>(_ view: V) -> some View {
        if #available(iOS 16.0, *) {
            if hasSearchScopes {
                view.searchScopes(searchScope) {
                    ForEach(searchScopes, id: \.id) { scope in
                        Text(scope.label).tag(scope.id)
                    }
                }
                .searchSuggestions { searchSuggestionContent }
            } else {
                view.searchSuggestions { searchSuggestionContent }
                }
        } else {
            view
        }
    }
    @ViewBuilder private var searchSuggestionContent: some View {
        if let suggestions = node.slot("searchSuggestions") {
            BloomTreeNodeBoxView(
                box: model.box(for: suggestions.id, fallback: suggestions),
                model: model,
                namespace: namespace
            )
        }
    }
    private var searchScopes: [(id: String, label: String)] {
        (node.props["searchScopes"] as? [[String: String]] ?? []).compactMap { item in
            guard let id = item["id"], let label = item["label"] else { return nil }
            return (id, label)
        }
    }
    private var hasSearchScopes: Bool { !searchScopes.isEmpty }
    private func configuredSearch<V: View>(_ view: V) -> some View {
        let withOptions: AnyView
        if hasSearchScopes || node.hasSlot("searchSuggestions") {
            withOptions = AnyView(searchOptions(view))
        } else {
            withOptions = AnyView(view)
        }
        if #available(iOS 18.0, *) {
            return AnyView(withOptions.searchFocused($searchIsFocused).onSubmit(of: .search) {
                submittedSearch = true
                node.emit(model, "searchSubmit", search.wrappedValue)
            })
        }
        return AnyView(withOptions.onSubmit(of: .search) {
            submittedSearch = true
            node.emit(model, "searchSubmit", search.wrappedValue)
        })
    }
    @ViewBuilder private var content: some View {
        let titled = renderer.child("content")
            .navigationTitle(node.string("title"))
            .navigationBarTitleDisplayMode(node.bool("largeTitle", true) ? .large : .inline)
            .modifier(BloomTreeNavigationSubtitle(subtitle: node.props["subtitle"] as? String))
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarLeading) { renderer.child("leading") }
                ToolbarItemGroup(placement: .navigationBarTrailing) { renderer.child("trailing") }
                ToolbarItemGroup(placement: .bottomBar) { renderer.child("bottomBar") }
            }
            .modifier(
                BloomTreeAvailableToolbarItems(
                    node: node, model: model, namespace: namespace))
            .modifier(
                BloomTreeToolbarMinimizeModifier(
                    behavior: node.string("toolbarMinimizeBehavior")))
        if #available(iOS 16.0, *), node.hasSlot("titleMenu") {
            titled.toolbarTitleMenu { titleMenuItems }
        } else {
            titled
        }
    }
    @ViewBuilder private var searchableContent: some View {
        if node.props["searchText"] != nil {
            if #available(iOS 18.0, *) {
                configuredSearch(
                    content.searchable(
                        text: search, isPresented: searchPresented,
                        prompt: node.string("searchPrompt", "Search")))
                    .modifier(
                        BloomSearchToolbarBehavior(value: node.string("searchToolbarBehavior")))
            } else if #available(iOS 17.0, *) {
                configuredSearch(
                    content.searchable(
                        text: search, isPresented: searchPresented,
                        prompt: node.string("searchPrompt", "Search")))
            } else {
                configuredSearch(
                    content.searchable(text: search, prompt: node.string("searchPrompt", "Search")))
            }
        } else {
            content
        }
    }
    @ViewBuilder var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack { searchableContent }
                .modifier(BloomNavigationToolbarRole(role: node.string("toolbarRole")))
                .modifier(BloomTreeNavigationBarOptions(node: node))
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.string("searchText"))") {
                    _ in
                    if node.acknowledged(by: model) >= searchRevision { localSearch = nil }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchPresented"] ?? NSNull()))") {
                    _ in
                    if node.props["searchPresented"] is Bool
                        && node.acknowledged(by: model) >= searchPresentedRevision {
                        localSearchPresented = nil
                    }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchScope"] ?? NSNull()))") {
                    _ in
                    if node.props["searchScope"] is String
                        && node.acknowledged(by: model) >= searchScopeRevision {
                        localSearchScope = nil
                    }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchFocused"] ?? NSNull()))") {
                    _ in
                    if node.props["searchFocused"] is Bool
                        && node.acknowledged(by: model) >= searchFocusRevision {
                        searchIsFocused = node.bool("searchFocused")
                    }
                }
                .bloomOnChange(of: searchIsFocused) { focused in
                    searchFocusRevision = node.emit(model, "searchFocused", focused)
                }
                .onAppear {
                    if #available(iOS 18.0, *), node.props["searchFocused"] is Bool {
                        searchIsFocused = node.bool("searchFocused")
                    }
                }
        } else {
            NavigationView { searchableContent }.navigationViewStyle(.stack)
                .modifier(BloomTreeNavigationBarOptions(node: node))
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.string("searchText"))") {
                    _ in
                    if node.acknowledged(by: model) >= searchRevision { localSearch = nil }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchPresented"] ?? NSNull()))") {
                    _ in
                    if node.props["searchPresented"] is Bool
                        && node.acknowledged(by: model) >= searchPresentedRevision {
                        localSearchPresented = nil
                    }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchScope"] ?? NSNull()))") {
                    _ in
                    if node.props["searchScope"] is String
                        && node.acknowledged(by: model) >= searchScopeRevision {
                        localSearchScope = nil
                    }
                }
                .bloomOnChange(of: "\(node.acknowledged(by: model)):\(String(describing: node.props["searchFocused"] ?? NSNull()))") {
                    _ in
                    if node.props["searchFocused"] is Bool
                        && node.acknowledged(by: model) >= searchFocusRevision {
                        searchIsFocused = node.bool("searchFocused")
                    }
                }
                .bloomOnChange(of: searchIsFocused) { focused in
                    searchFocusRevision = node.emit(model, "searchFocused", focused)
                }
                .onAppear {
                    if #available(iOS 18.0, *), node.props["searchFocused"] is Bool {
                        searchIsFocused = node.bool("searchFocused")
                    }
                }
        }
    }
}

private struct BloomTreeNavigationBarOptions: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .toolbarVisibility(visibility(node.string("toolbarVisibility")), for: .navigationBar)
                .toolbarBackgroundVisibility(
                    backgroundVisibility(node.string("toolbarBackgroundVisibility")),
                    for: .navigationBar)
        } else if #available(iOS 16.0, *) {
            content
                .toolbar(visibility(node.string("toolbarVisibility")), for: .navigationBar)
                .toolbarBackground(
                    backgroundVisibility(node.string("toolbarBackgroundVisibility")),
                    for: .navigationBar)
        } else {
            content.navigationBarHidden(node.string("toolbarVisibility") == "hidden")
        }
    }

    private func visibility(_ value: String) -> Visibility {
        switch value {
        case "visible": .visible
        case "hidden": .hidden
        default: .automatic
        }
    }

    private func backgroundVisibility(_ value: String) -> Visibility {
        switch value {
        case "visible": .visible
        case "hidden": .hidden
        default: .automatic
        }
    }
}

private struct BloomTreeNavigationSubtitle: ViewModifier {
    let subtitle: String?

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), let subtitle, !subtitle.isEmpty {
            content.navigationSubtitle(subtitle)
        } else {
            content
        }
    }
}

private struct BloomTreeAvailableToolbarItems: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        var result = AnyView(content)
        for item in node.children {
            if item.type == "toolbarGroup" {
                // Branch here rather than inside the ToolbarContentBuilder:
                // builder if/else needs iOS 16, and the package targets iOS 15.
                #if compiler(>=6.2)
                    if #available(iOS 26.0, *),
                        let visibility = sharedBackgroundVisibility(item)
                    {
                        result = AnyView(
                            result.toolbar {
                                toolbarGroupItem(for: item)
                                    .sharedBackgroundVisibility(visibility)
                            })
                        continue
                    }
                #endif
                result = AnyView(
                    result.toolbar {
                        toolbarGroupItem(for: item)
                    })
            } else if item.type == "toolbarSpacer" {
                if #available(iOS 26.0, *) {
                    result = AnyView(
                        result.toolbar {
                            ToolbarSpacer(
                                item.string("sizing") == "fixed" ? .fixed : .flexible,
                                placement: placement(item.string("placement")))
                        })
                }
            }
        }
        return result
    }

    @ToolbarContentBuilder
    private func toolbarGroupItem(for item: BloomTreeNode) -> some ToolbarContent {
        ToolbarItemGroup(placement: placement(item.string("placement"))) {
            ForEach(item.children) { child in
                if child.type == "toolbarSpacer" {
                    Spacer(minLength: child.string("sizing") == "fixed" ? 0 : nil)
                } else {
                    BloomTreeNodeBoxView(
                        box: model.box(for: child.id, fallback: child),
                        model: model,
                        namespace: namespace
                    )
                }
            }
        }
    }

    private func sharedBackgroundVisibility(_ item: BloomTreeNode) -> Visibility? {
        switch item.string("sharedBackgroundVisibility") {
        case "hidden": return .hidden
        case "visible": return .visible
        default: return nil
        }
    }

    private func placement(_ name: String) -> ToolbarItemPlacement {
        switch name {
        case "leading", "navigationBarLeading", "topBarLeading": return .navigationBarLeading
        case "trailing", "navigationBarTrailing", "topBarTrailing": return .navigationBarTrailing
        case "pinnedTrailing":
            #if compiler(>=6.4)  // iOS 27 SDK; Swift 6.3 still ships the iOS 26 SDK
                if #available(iOS 27.0, *) { return .topBarPinnedTrailing }
            #endif
            return .navigationBarTrailing
        case "principal", "title": return .principal
        case "bottomBar": return .bottomBar
        default: return .automatic
        }
    }
}

private struct BloomTreeToolbarMinimizeModifier: ViewModifier {
    let behavior: String

    #if compiler(>=6.4)
        @available(iOS 27.0, *)
        private var minimization: ToolbarMinimizationBehavior? {
            switch behavior {
            case "never": return .never
            case "onScrollDown": return .onScrollDown
            case "onScrollUp": return .onScrollUp
            default: return nil
            }
        }
    #endif

    @ViewBuilder func body(content: Content) -> some View {
        // toolbarMinimizationBehavior(_:for:) is iOS 27 (Xcode 27 / Swift 6.4).
        // Apple documents .navigationBar as the only supported placement.
        #if compiler(>=6.4)
            if #available(iOS 27.0, *), let value = minimization {
                content.toolbarMinimizationBehavior(value, for: .navigationBar)
            } else {
                content
            }
        #else
            content
        #endif
    }
}

struct BloomTreeTabs: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil
    @State private var localSelection: String?
    @State private var selectionRevision = 0
    private var selection: Binding<String> {
        Binding(
            get: { localSelection ?? node.string("value") },
            set: {
                BloomHaptics.selection()
                localSelection = $0
                selectionRevision = node.emit(model, "select", $0)
            })
    }
    @ViewBuilder private var tabs: some View {
        if #available(iOS 18.0, *) {
            if node.bool("sidebarAdaptable") {
                modernTabs
                    .tabViewStyle(.sidebarAdaptable)
            } else {
                modernTabs
            }
        } else {
            TabView(selection: selection) {
                ForEach(legacyTabNodes) { tab in
                    BloomTreeNodeBoxView(
                        box: model.box(for: tab.id, fallback: tab),
                        model: model,
                        namespace: namespace
                    )
                        .tabItem {
                            if let icon = tab.props["icon"] as? String {
                                Image(systemName: icon)
                            }
                            Text(tab.string("label"))
                        }
                        .badge(Int(tab.number("badge")))
                        .tag(tab.string("value"))
                }
            }
        }
    }

    /// TabSection is an iOS 18 sidebar feature. Earlier TabView versions have
    /// no section API, so expose its actual tab children as ordinary tabs.
    private var legacyTabNodes: [BloomTreeNode] {
        node.children.flatMap { child in
            child.type == "tabSection" ? child.children : [child]
        }.filter { $0.type == "tab" }
    }

    @available(iOS 18.0, *)
    private var modernTabs: some View {
        TabView(selection: selection) {
            ForEach(node.children) { child in
                tabContent(child)
            }
        }
        .tabViewCustomization(tabCustomizationBinding())
        .modifier(BloomTreeTabBarOptions(node: node))
        .modifier(BloomTreeTabSidebarChrome(node: node, model: model, namespace: namespace))
        .modifier(BloomTreeAvailableBottomAccessory(node: node, model: model, namespace: namespace))
        .modifier(BloomTreeAvailableSearchActivation(value: node.string("searchActivation")))
    }

    @available(iOS 18.0, *)
    private func tabContent(_ child: BloomTreeNode) -> AnyTabContent<String> {
        if child.type == "tabSection" {
            let section = TabSection(child.string("title")) {
                ForEach(child.children) { tab in tabContent(tab) }
            }
            if let id = child.props["customizationId"] as? String,
                child.bool("customizable", true) {
                return AnyTabContent(section.customizationID(id))
            }
            if !child.bool("customizable", true) {
                return AnyTabContent(
                    section.customizationBehavior(.disabled, for: .sidebar, .tabBar))
            }
            return AnyTabContent(section)
        }
        let role: TabRole? = child.string("role") == "search" ? .search : nil
        let tab = Tab(value: child.string("value"), role: role) {
            BloomTreeNodeBoxView(
                box: model.box(for: child.id, fallback: child),
                model: model,
                namespace: namespace
            )
        } label: {
            if let icon = child.props["icon"] as? String {
                Label(child.string("label"), systemImage: icon)
            } else {
                Text(child.string("label"))
            }
        }
        let badged = tab.badge(Int(child.number("badge")))
        if child.bool("customizable", true) {
            return AnyTabContent(badged.customizationID(child.string("value")))
        }
        return AnyTabContent(badged.customizationBehavior(.disabled, for: .sidebar, .tabBar))
    }

    @available(iOS 18.0, *)
    private func tabCustomizationBinding() -> Binding<TabViewCustomization>? {
        guard node.bool("sidebarAdaptable"),
            let key = node.props["customizationKey"] as? String,
            !key.isEmpty
        else { return nil }
        return Binding(
            get: { BloomTabCustomizationStore.load(key) },
            set: { BloomTabCustomizationStore.save($0, key) })
    }

    var body: some View {
        tabs
            .modifier(BloomTreeTabMinimizeBehavior(value: node.string("minimizeBehavior")))
            .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.string("value"))") { _ in
                if node.acknowledged(by: model) >= selectionRevision { localSelection = nil }
            }
            .bloomOnChange(of: node.childIds) { _ in localSelection = nil }
    }
}

/// Saved tab customizations, decoded once per key. SwiftUI reads the
/// customization binding on every TabView update, so it must not decode
/// UserDefaults each time.
@available(iOS 18.0, *)
@MainActor
private enum BloomTabCustomizationStore {
    private static var cache: [String: TabViewCustomization] = [:]

    static func load(_ key: String) -> TabViewCustomization {
        if let cached = cache[key] { return cached }
        let decoded = UserDefaults.standard.data(forKey: key).flatMap {
            try? JSONDecoder().decode(TabViewCustomization.self, from: $0)
        } ?? TabViewCustomization()
        cache[key] = decoded
        return decoded
    }

    static func save(_ customization: TabViewCustomization, _ key: String) {
        cache[key] = customization
        guard let data = try? JSONEncoder().encode(customization) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

private struct BloomSearchToolbarBehavior: ViewModifier {
    let value: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            switch value {
            case "minimize": content.searchToolbarBehavior(.minimize)
            default: content.searchToolbarBehavior(.automatic)
            }
        } else {
            content
        }
    }
}

private struct BloomTreeAvailableBottomAccessory: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *),
            node.hasSlot("bottomAccessory") || node.hasSlot("inlineAccessory")
        {
            content.modifier(
                BloomTreeBottomAccessory(node: node, model: model, namespace: namespace))
        } else {
            content
        }
    }
}

private struct BloomTreeAvailableSearchActivation: ViewModifier {
    let value: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if value == "searchTabSelection" {
                content.tabViewSearchActivation(.searchTabSelection)
            } else {
                content.tabViewSearchActivation(.automatic)
            }
        } else {
            content
        }
    }
}

private struct BloomTreeTabMinimizeBehavior: ViewModifier {
    let value: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            switch value {
            case "never": content.tabBarMinimizeBehavior(.never)
            case "onScrollDown": content.tabBarMinimizeBehavior(.onScrollDown)
            case "onScrollUp": content.tabBarMinimizeBehavior(.onScrollUp)
            default: content.tabBarMinimizeBehavior(.automatic)
            }
        } else {
            content
        }
    }
}

private struct BloomTreeTabBarOptions: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .toolbarVisibility(visibility(node.string("tabBarVisibility")), for: .tabBar)
                .toolbarBackgroundVisibility(
                    visibility(node.string("tabBarBackgroundVisibility")), for: .tabBar)
        } else if #available(iOS 16.0, *) {
            content
                .toolbar(visibility(node.string("tabBarVisibility")), for: .tabBar)
                .toolbarBackground(
                    visibility(node.string("tabBarBackgroundVisibility")), for: .tabBar)
        } else {
            content
        }
    }

    private func visibility(_ value: String) -> Visibility {
        switch value {
        case "visible": .visible
        case "hidden": .hidden
        default: .automatic
        }
    }
}

@available(iOS 18.0, *)
private struct BloomTreeTabSidebarChrome: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    func body(content: Content) -> AnyView {
        var result = AnyView(content)
        if let header = node.slot("sidebarHeader") {
            result = AnyView(
                result.tabViewSidebarHeader {
                    BloomTreeNodeBoxView(
                        box: model.box(for: header.id, fallback: header),
                        model: model,
                        namespace: namespace
                    )
                })
        }
        if let footer = node.slot("sidebarFooter") {
            result = AnyView(
                result.tabViewSidebarFooter {
                    BloomTreeNodeBoxView(
                        box: model.box(for: footer.id, fallback: footer),
                        model: model,
                        namespace: namespace
                    )
                })
        }
        if let bottom = node.slot("sidebarBottomBar") {
            result = AnyView(
                result.tabViewSidebarBottomBar {
                    BloomTreeNodeBoxView(
                        box: model.box(for: bottom.id, fallback: bottom),
                        model: model,
                        namespace: namespace
                    )
                })
        }
        return result
    }
}

@available(iOS 26.0, *)
private struct BloomTreeBottomAccessory: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    func body(content: Content) -> some View {
        content.tabViewBottomAccessory {
            let slot = placement == .inline ? "inlineAccessory" : "bottomAccessory"
            if let accessory = node.slot(slot) ?? node.slot("bottomAccessory") {
                BloomTreeNodeBoxView(
                    box: model.box(for: accessory.id, fallback: accessory),
                    model: model,
                    namespace: namespace
                )
            } else {
                EmptyView()
            }
        }
    }
}

struct BloomTreePresentation: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil
    @State private var localPresented: Bool?
    @State private var pencilLease = BloomNativePencilPresentationLease()
    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }
    private var presented: Binding<Bool> {
        Binding(get: { localPresented ?? false }, set: { setPresented($0) })
    }
    private func setPresented(_ value: Bool) {
        if value {
            pencilLease.acquire(model: model)
        }
        localPresented = value
    }
    private func dismissed() {
        localPresented = false
        pencilLease.release()
        node.emit(model, "dismiss")
    }
    @ViewBuilder private var sheetContent: some View {
        if #available(iOS 16.0, *) {
            renderer.child("presented")
                .modifier(BloomTreePresentationOptions(node: node, model: model))
                .presentationDragIndicator(
                    node.bool("showDragIndicator", true) ? .visible : .hidden
                )
                .interactiveDismissDisabled(!node.bool("dismissible", true))
        } else {
            renderer.child("presented").interactiveDismissDisabled(!node.bool("dismissible", true))
        }
    }
    @ViewBuilder private var content: some View {
        switch node.string("style") {
        case "fullScreen":
            renderer.child("content").fullScreenCover(isPresented: presented, onDismiss: dismissed)
            { sheetContent }
        case "popover":
            renderer.child("content").popover(
                isPresented: Binding(
                    get: { presented.wrappedValue },
                    set: { value in
                        setPresented(value)
                        if !value {
                            localPresented = false
                            node.emit(model, "dismiss")
                        }
                    })
            ) { sheetContent.onDisappear { pencilLease.release() } }
        default:
            renderer.child("content").sheet(isPresented: presented, onDismiss: dismissed) {
                sheetContent
            }
        }
    }
    var body: some View {
        content
            .onAppear { setPresented(node.bool("presented")) }
            .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
}

struct BloomTreeAlert: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID? = nil
    @State private var localPresented: Bool?
    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }
    private var presented: Binding<Bool> {
        Binding(
            get: { localPresented ?? node.bool("presented") },
            set: {
                localPresented = $0
                if !$0 { node.emit(model, "dismiss") }
            })
    }
    @ViewBuilder private var content: some View {
        if node.bool("confirmationDialog") {
            renderer.child("content").confirmationDialog(
                node.string("title"), isPresented: presented,
                titleVisibility: .visible
            ) {
                renderer.children
            } message: {
                if let message = node.props["message"] as? String { Text(message) }
            }
        } else {
            renderer.child("content").alert(node.string("title"), isPresented: presented) {
                renderer.children
            } message: {
                if let message = node.props["message"] as? String { Text(message) }
            }
        }
    }
    var body: some View {
        content.bloomOnChange(of: node.bool("presented")) { _ in localPresented = nil }
    }
}

@available(iOS 16.0, *)
private struct BloomTreePresentationOptions: ViewModifier {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @State private var localDetent: PresentationDetent?
    @State private var detentRevision = 0

    private var descriptors: [[String: Any]] {
        if let configured = node.props["detents"] as? [[String: Any]], !configured.isEmpty {
            return configured
        }
        var result: [[String: Any]] = []
        if node.bool("mediumDetent", true) { result.append(["type": "medium"]) }
        if node.bool("largeDetent", true) { result.append(["type": "large"]) }
        return result.isEmpty ? [["type": "large"]] : result
    }

    private func detent(_ descriptor: [String: Any]) -> PresentationDetent {
        switch descriptor["type"] as? String {
        case "medium": .medium
        case "fraction": .fraction(CGFloat((descriptor["value"] as? NSNumber)?.doubleValue ?? 0.5))
        case "height": .height(CGFloat((descriptor["value"] as? NSNumber)?.doubleValue ?? 500))
        default: .large
        }
    }

    private func descriptor(for value: PresentationDetent) -> [String: Any]? {
        descriptors.first { detent($0) == value }
    }

    private var selected: Binding<PresentationDetent> {
        Binding(
            get: {
                if let localDetent { return localDetent }
                if let selected = node.props["selectedDetent"] as? [String: Any] {
                    return detent(selected)
                }
                return detent(descriptors.first ?? ["type": "large"])
            },
            set: { value in
                localDetent = value
                if let descriptor = descriptor(for: value) {
                    detentRevision = node.emit(model, "detent", descriptor)
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .presentationDetents(Set(descriptors.map(detent)), selection: selected)
            .modifier(BloomTreePresentationAdvancedOptions(node: node))
            .bloomOnChange(
                of:
                    "\(node.acknowledged(by: model)):\(detentsKey):\(String(describing: node.props["selectedDetent"]))"
            ) { _ in
                if node.acknowledged(by: model) >= detentRevision { localDetent = nil }
            }
    }

    private var detentsKey: String {
        descriptors.map { "\($0["type"] ?? ""):\($0["value"] ?? "")" }.joined(separator: ",")
    }
}

@available(iOS 16.0, *)
private struct BloomTreePresentationAdvancedOptions: ViewModifier {
    let node: BloomTreeNode

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            advanced(content)
        } else {
            content
        }
    }

    @available(iOS 16.4, *)
    private func advanced<V: View>(_ content: V) -> AnyView {
        let interaction: PresentationBackgroundInteraction
        switch node.string("backgroundInteraction") {
        case "enabled": interaction = .enabled
        case "disabled": interaction = .disabled
        default: interaction = .automatic
        }
        let adaptation: PresentationAdaptation
        switch node.string("compactAdaptation") {
        case "none": adaptation = .none
        case "sheet": adaptation = .sheet
        case "popover": adaptation = .popover
        case "fullScreenCover": adaptation = .fullScreenCover
        default: adaptation = .automatic
        }
        return AnyView(
            content
                .presentationBackgroundInteraction(interaction)
                .presentationCompactAdaptation(adaptation)
                .presentationCornerRadius(
                    (node.props["cornerRadius"] as? NSNumber).map { CGFloat($0.doubleValue) }
                )
                .modifier(BloomTreePresentationBackground(node: node))
                .modifier(BloomTreePresentationSizingModifier(value: node.string("sizing"))))
    }
}

@available(iOS 16.4, *)
private struct BloomTreePresentationBackground: ViewModifier {
    let node: BloomTreeNode
    @ViewBuilder func body(content: Content) -> some View {
        if let color = node.color("backgroundColor") {
            content.presentationBackground(color)
        } else {
            switch node.string("background") {
            case "clear": content.presentationBackground(.clear)
            case "ultraThinMaterial": content.presentationBackground(.ultraThinMaterial)
            case "thinMaterial": content.presentationBackground(.thinMaterial)
            case "regularMaterial": content.presentationBackground(.regularMaterial)
            case "thickMaterial": content.presentationBackground(.thickMaterial)
            case "ultraThickMaterial": content.presentationBackground(.ultraThickMaterial)
            default: content
            }
        }
    }
}

private struct BloomTreePresentationSizingModifier: ViewModifier {
    let value: String
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            switch value {
            case "form": content.presentationSizing(.form)
            case "page": content.presentationSizing(.page)
            case "fitted": content.presentationSizing(.fitted)
            default: content.presentationSizing(.automatic)
            }
        } else {
            content
        }
    }
}
