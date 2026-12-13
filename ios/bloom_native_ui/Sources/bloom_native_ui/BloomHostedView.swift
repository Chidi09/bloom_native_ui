import Flutter
import SwiftUI
import UIKit

final class BloomNodeBox: ObservableObject {
    @Published var node: BloomTreeNode
    @Published var acknowledgedRevision: Int

    init(node: BloomTreeNode, acknowledgedRevision: Int = 0) {
        self.node = node
        self.acknowledgedRevision = acknowledgedRevision
    }
}

final class BloomPropsModel: ObservableObject {
    @Published var props: [String: Any]
    @Published var rootId: String = "root"
    @Published var layoutDirectionProp: String?
    @Published var localeProp: String?
    let isTreeHost: Bool
    let emit: (String, Any?) -> Void
    private var treeSequences: [String: Int] = [:]
    private var nodeBoxes: [String: BloomNodeBox] = [:]
    private var acknowledgedMap: [String: Int] = [:]
    /// Parent id of every child or slot id, so a parent that reads its
    /// children's props can be refreshed when only a child is patched.
    private var parentIds: [String: String] = [:]
    let resolver = BloomNodeResolver()

    /// Container types that render their children only through
    /// `BloomTreeNodeBoxView` and never read a child's props, so a child's own
    /// update does not need to refresh them.
    private static let boxOnlyContainers: Set<String> = [
        "column", "row", "stack", "scroll", "list", "form", "section",
        "lazyVStack", "lazyHStack", "lazyGrid",
        "padding", "frame", "background", "tint", "disabled", "opacity",
    ]

    func emitTreeEvent(id: String, name: String, value: Any?) -> Int {
        let revision = (treeSequences[id] ?? 0) + 1
        treeSequences[id] = revision
        emit("event", ["id": id, "name": name, "value": value ?? NSNull(), "revision": revision])
        return revision
    }

    init(props: [String: Any], isTreeHost: Bool = false, emit: @escaping (String, Any?) -> Void) {
        self.props = props
        self.isTreeHost = isTreeHost
        self.layoutDirectionProp = props["layoutDirection"] as? String
        self.localeProp = props["locale"] as? String
        self.emit = emit
        resolver.model = self
        if isTreeHost {
            applyFullTree(props, notifyEnvironment: false)
        }
    }

    func existingBox(for id: String) -> BloomNodeBox? {
        nodeBoxes[id]
    }

    func box(for id: String, fallback: BloomTreeNode) -> BloomNodeBox {
        if let existing = nodeBoxes[id] {
            return existing
        }
        let created = BloomNodeBox(node: fallback, acknowledgedRevision: acknowledged(for: id))
        nodeBoxes[id] = created
        return created
    }

    func acknowledged(for id: String) -> Int {
        acknowledgedMap[id] ?? (props["acknowledged"] as? [String: Any])?[id] as? Int ?? 0
    }

    /// Refreshes the parents of nodes that changed on their own. Some
    /// renderers read props two levels down (tabs inside a section, menu bar
    /// commands), so the refresh climbs through ancestors that are not
    /// box-only containers, up to 3 levels. `force` marks a child whose
    /// identity (type or scroll target id) changed, which even a box-only
    /// parent must re-render for. Ancestors that changed themselves are
    /// skipped; their own update already re-renders them.
    private func refreshAncestors(_ parents: [String: Bool], skipping changed: (String) -> Bool) {
        var refreshed = Set<String>()
        for (parentId, force) in parents {
            var currentId: String? = parentId
            var level = 0
            while let id = currentId, level < 3, !changed(id), let box = nodeBoxes[id] {
                let boxOnly = Self.boxOnlyContainers.contains(box.node.type)
                if boxOnly && !(force && level == 0) { break }
                if refreshed.insert(id).inserted { box.objectWillChange.send() }
                if boxOnly { break }
                currentId = parentIds[id]
                level += 1
            }
        }
    }

    private static func identityChanged(_ old: BloomTreeNode, _ new: BloomTreeNode) -> Bool {
        old.type != new.type
            || (new.type == "scrollTarget" && old.string("targetId") != new.string("targetId"))
    }

    func applyFullTree(_ newProps: [String: Any], notifyEnvironment: Bool = true) {
        guard isTreeHost else {
            props = newProps
            return
        }
        if notifyEnvironment {
            let nextDir = newProps["layoutDirection"] as? String
            if nextDir != layoutDirectionProp { layoutDirectionProp = nextDir }
            let nextLocale = newProps["locale"] as? String
            if nextLocale != localeProp { localeProp = nextLocale }
        }
        let ack = newProps["acknowledged"] as? [String: Int]
            ?? (newProps["acknowledged"] as? [String: Any])?.compactMapValues { ($0 as? NSNumber)?.intValue }
            ?? [:]
        acknowledgedMap = ack

        guard let rootMap = newProps["root"] as? [String: Any] else {
            props = newProps
            return
        }
        let nextRootId = rootMap["id"] as? String ?? "root"
        if nextRootId != rootId { rootId = nextRootId }
        var visitedIds = Set<String>()
        var changedIds = Set<String>()
        var changedParents: [String: Bool] = [:]
        parentIds.removeAll(keepingCapacity: true)
        func visit(_ map: [String: Any]) {
            let parsed = BloomTreeNode(map, resolver: resolver)
            visitedIds.insert(parsed.id)
            for childId in parsed.childIds { parentIds[childId] = parsed.id }
            for slotId in parsed.slotIds.values { parentIds[slotId] = parsed.id }
            let rev = ack[parsed.id] ?? 0
            if let box = nodeBoxes[parsed.id] {
                if !box.node.isStructurallyEqual(to: parsed) {
                    changedIds.insert(parsed.id)
                    if let parentId = parentIds[parsed.id] {
                        changedParents[parentId] =
                            (changedParents[parentId] ?? false) || Self.identityChanged(box.node, parsed)
                    }
                    box.node = parsed
                }
                if box.acknowledgedRevision != rev {
                    box.acknowledgedRevision = rev
                }
            } else {
                nodeBoxes[parsed.id] = BloomNodeBox(node: parsed, acknowledgedRevision: rev)
            }
            for childMap in map["children"] as? [[String: Any]] ?? [] {
                visit(childMap)
            }
            for (_, slotMap) in map["slots"] as? [String: [String: Any]] ?? [:] {
                visit(slotMap)
            }
        }
        visit(rootMap)
        for staleId in nodeBoxes.keys where !visitedIds.contains(staleId) {
            nodeBoxes.removeValue(forKey: staleId)
        }
        refreshAncestors(changedParents, skipping: { changedIds.contains($0) })
        if nodeBoxes["root"] == nil {
            props = newProps
        }
    }

    func applyPatch(_ patch: [String: Any]) {
        if let nextRootId = patch["rootId"] as? String, nextRootId != rootId {
            rootId = nextRootId
        }
        if let nextDir = patch["layoutDirection"] as? String, nextDir != layoutDirectionProp {
            layoutDirectionProp = nextDir
        }
        if let nextLocale = patch["locale"] as? String {
            let normalized = nextLocale.isEmpty ? nil : nextLocale
            if normalized != localeProp { localeProp = normalized }
        }
        if let ackDelta = patch["acknowledged"] as? [String: Any] {
            for (id, rawRev) in ackDelta {
                guard let rev = (rawRev as? NSNumber)?.intValue else { continue }
                acknowledgedMap[id] = rev
                if let box = nodeBoxes[id], box.acknowledgedRevision != rev {
                    box.acknowledgedRevision = rev
                }
            }
        }
        if let removed = patch["removed"] as? [String] {
            for id in removed {
                nodeBoxes.removeValue(forKey: id)
                acknowledgedMap.removeValue(forKey: id)
                parentIds.removeValue(forKey: id)
            }
        }
        guard let updated = patch["updated"] as? [String: [String: Any]] else { return }
        // Dart's differ only sends nodes that changed, so each one is parsed
        // once and stored without comparing it to the previous version.
        // Parent id -> whether it must refresh even if it is a box-only
        // container (containers key children by type and scroll target id).
        var parentsToRefresh: [String: Bool] = [:]
        for (id, flatMap) in updated {
            let parsed = BloomTreeNode(flat: flatMap, resolver: resolver)
            for childId in parsed.childIds { parentIds[childId] = id }
            for slotId in parsed.slotIds.values { parentIds[slotId] = id }
            let rev = acknowledgedMap[id] ?? 0
            if let box = nodeBoxes[id] {
                let identityChanged = Self.identityChanged(box.node, parsed)
                box.node = parsed
                if box.acknowledgedRevision != rev {
                    box.acknowledgedRevision = rev
                }
                if let parentId = parentIds[id], updated[parentId] == nil {
                    parentsToRefresh[parentId] = (parentsToRefresh[parentId] ?? false) || identityChanged
                }
            } else {
                nodeBoxes[id] = BloomNodeBox(node: parsed, acknowledgedRevision: rev)
            }
        }
        refreshAncestors(parentsToRefresh, skipping: { updated[$0] != nil })
    }
}

private struct BloomHostedEnvironment: View {
    @ObservedObject var model: BloomPropsModel
    let content: AnyView
    @Environment(\.layoutDirection) private var systemDirection
    @Environment(\.locale) private var systemLocale

    var body: some View {
        content.environment(\.layoutDirection, direction).environment(\.locale, locale)
    }
    private var direction: LayoutDirection {
        switch model.layoutDirectionProp ?? (model.props["layoutDirection"] as? String) {
        case "rtl": return .rightToLeft
        case "ltr": return .leftToRight
        default: return systemDirection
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

final class BloomViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    private let viewType: String
    private let builder: (BloomPropsModel) -> AnyView

    init(
        messenger: FlutterBinaryMessenger,
        viewType: String,
        builder: @escaping (BloomPropsModel) -> AnyView
    ) {
        self.messenger = messenger
        self.viewType = viewType
        self.builder = builder
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        BloomHostedView(
            frame: frame,
            viewId: viewId,
            viewType: viewType,
            arguments: args,
            messenger: messenger,
            builder: builder
        )
    }
}

final class BloomHostedView: NSObject, FlutterPlatformView {
    private let hostingController: BloomHostingController
    private let channel: FlutterMethodChannel
    private let container: BloomHostingContainer

    init(
        frame: CGRect,
        viewId: Int64,
        viewType: String,
        arguments: Any?,
        messenger: FlutterBinaryMessenger,
        builder: (BloomPropsModel) -> AnyView
    ) {
        let initialProps = arguments as? [String: Any] ?? [:]
        let channel = FlutterMethodChannel(
            name: "dev.bloom.views/\(viewType)_\(viewId)",
            binaryMessenger: messenger
        )
        self.channel = channel
        let model = BloomPropsModel(
            props: initialProps,
            isTreeHost: viewType == "dev.bloom.native_ui/native_tree"
        ) { name, payload in
            if Thread.isMainThread {
                channel.invokeMethod(name, arguments: payload)
            } else {
                DispatchQueue.main.async {
                    channel.invokeMethod(name, arguments: payload)
                }
            }
        }
        hostingController = BloomHostingController(rootView: AnyView(
            BloomHostedEnvironment(model: model, content: builder(model))))
        container = BloomHostingContainer(controller: hostingController, frame: frame)
        super.init()

        hostingController.view.backgroundColor = .clear
        hostingController.view.frame = frame
        hostingController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        channel.setMethodCallHandler { [weak model] call, result in
            let apply: () -> Void = {
                guard let model else {
                    result(nil)
                    return
                }
                if call.method == "updateProps" {
                    if let newProps = call.arguments as? [String: Any] {
                        model.applyFullTree(newProps)
                    }
                    result(nil)
                } else if call.method == "patchTree" {
                    if let patch = call.arguments as? [String: Any] {
                        model.applyPatch(patch)
                    }
                    result(nil)
                } else {
                    result(FlutterMethodNotImplemented)
                }
            }
            if Thread.isMainThread {
                apply()
            } else {
                DispatchQueue.main.async(execute: apply)
            }
        }

    }

    func view() -> UIView {
        container
    }

    deinit {
        container.detachController()
        channel.setMethodCallHandler(nil)
    }
}

/// Resolve containment from this platform view's responder chain. Choosing an
/// application's first key window attaches views to the wrong scene in iPad apps.
private final class BloomHostingContainer: UIView {
    private let controller: UIViewController

    init(controller: UIViewController, frame: CGRect) {
        self.controller = controller
        super.init(frame: frame)
        backgroundColor = .clear
        controller.view.frame = bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(controller.view)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else {
            detachController()
            return
        }
        var responder: UIResponder? = next
        while let current = responder {
            if let parent = current as? UIViewController {
                if controller.parent !== parent {
                    detachController()
                    parent.addChild(controller)
                    controller.didMove(toParent: parent)
                }
                if let host = controller as? BloomMenuHost {
                    BloomNativeMenuCoordinator.shared.register(host: host)
                }
                return
            }
            responder = current.next
        }
    }

    func detachController() {
        if let host = controller as? BloomMenuHost {
            BloomNativeMenuCoordinator.shared.unregister(host: host)
        }
        guard controller.parent != nil else { return }
        controller.willMove(toParent: nil)
        controller.removeFromParent()
    }
}

/// Supplies commands while native text input owns the responder chain.
/// BloomNativeAppDelegate supplies the main menu and commands when Flutter's
/// root view is first responder.
private final class BloomHostingController: UIHostingController<AnyView>, BloomMenuHost {
    var bloomMenuWindow: UIWindow? { viewIfLoaded?.window }
    var bloomMenuContributors: [BloomMenuContributor] { menuContributors }

    private var menuContributors: [BloomMenuContributor] {
        func collect(_ controller: UIViewController) -> [BloomMenuContributor] {
            var result: [BloomMenuContributor] = []
            if let contributor = controller as? BloomMenuContributor { result.append(contributor) }
            for child in controller.children { result.append(contentsOf: collect(child)) }
            return result
        }
        return children.flatMap(collect)
    }

    override var keyCommands: [UIKeyCommand]? {
        guard #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            return super.keyCommands
        }
        return (super.keyCommands ?? []) + BloomNativeMenuSystem.keyCommands()
    }
}
