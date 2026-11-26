import Flutter
import UIKit

/// App-delegate integration for native iPadOS menu-bar commands.
///
/// Add `BloomNativeMenuBar` nodes to a native tree, then either subclass this
/// delegate or forward the menu hooks from the app's existing delegate. UIKit
/// does not ask embedded view controllers to build the app's main menu.
@MainActor
open class BloomNativeAppDelegate: FlutterAppDelegate {
    open override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        BloomNativeMenuSystem.buildMenu(with: builder)
    }

    open override var keyCommands: [UIKeyCommand]? {
        (super.keyCommands ?? []) + BloomNativeMenuSystem.keyCommands()
    }

    @objc open func handleBloomNativeMenuCommand(_ command: UICommand) {
        BloomNativeMenuSystem.perform(command: command)
    }
}

/// Use as the Flutter root controller when the app contributes keyboard
/// commands. UIKit queries and dispatches those commands through the active
/// responder chain; an application delegate alone is not part of that chain.
@objc
open class BloomNativeFlutterViewController: FlutterViewController {
    open override var canBecomeFirstResponder: Bool { true }

    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // UIKit needs a responder to receive hardware commands before any
        // editable control is focused. Preserve an already-focused input.
        func hasResponder(_ view: UIView) -> Bool {
            view.isFirstResponder || view.subviews.contains(where: hasResponder)
        }
        if let window = view.window, !hasResponder(window) {
            becomeFirstResponder()
        }
    }

    open override var keyCommands: [UIKeyCommand]? {
        (super.keyCommands ?? []) + BloomNativeMenuCoordinator.shared.keyCommands(
            action: #selector(handleBloomNativeMenuCommand(_:)))
    }

    open override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(handleBloomNativeMenuCommand(_:))
            || action == #selector(UIResponder.bloom_performNativeMenuCommand(_:)) {
            return !BloomNativeMenuSystem.keyCommands().isEmpty
        }
        return super.canPerformAction(action, withSender: sender)
    }

    @objc open func handleBloomNativeMenuCommand(_ command: UICommand) {
        BloomNativeMenuSystem.perform(command: command)
    }
}

/// Helpers for apps whose `AppDelegate` must keep a different superclass.
///
/// Call these from `UIApplicationDelegate.buildMenu(with:)` and `keyCommands`,
/// then forward the menu command selector to `perform(command:)`.
@MainActor
public enum BloomNativeMenuSystem {
    public static func buildMenu(with builder: UIMenuBuilder) {
        BloomNativeMenuCoordinator.shared.buildMenu(
            with: builder, action: #selector(UIResponder.bloom_performNativeMenuCommand(_:)))
    }

    public static func keyCommands() -> [UIKeyCommand] {
        BloomNativeMenuCoordinator.shared.keyCommands(
            action: #selector(UIResponder.bloom_performNativeMenuCommand(_:)))
    }

    @available(*, deprecated, message: "Use buildMenu(with:); commands route through the active responder automatically.")
    public static func buildMenu(with builder: UIMenuBuilder, action: Selector) {
        buildMenu(with: builder)
    }

    @available(*, deprecated, message: "Use keyCommands(); a custom selector is no longer required.")
    public static func keyCommands(action: Selector) -> [UIKeyCommand] {
        keyCommands()
    }

    public static func perform(command: UICommand) {
        guard let payload = command.propertyList as? [String: String],
            let namespace = payload["namespace"],
            let id = payload["id"]
        else { return }
        BloomNativeMenuCoordinator.shared.perform(namespace: namespace, id: id)
    }
}

// The app delegate is not guaranteed to be in Flutter's first-responder chain.
// A selector implemented by UIResponder is reachable from native text input,
// Flutter's responder, and the window without changing focus or delegates.
extension UIResponder {
    @objc fileprivate func bloom_performNativeMenuCommand(_ command: UICommand) {
        BloomNativeMenuSystem.perform(command: command)
    }
}

@MainActor
protocol BloomMenuHost: AnyObject {
    var bloomMenuWindow: UIWindow? { get }
    var bloomMenuContributors: [BloomMenuContributor] { get }
}

@MainActor
final class BloomNativeMenuCoordinator {
    static let shared = BloomNativeMenuCoordinator()

    private final class WeakHost {
        weak var value: BloomMenuHost?

        init(_ value: BloomMenuHost) {
            self.value = value
        }
    }

    private var hosts: [ObjectIdentifier: WeakHost] = [:]
    private var hostOrder: [ObjectIdentifier] = []
    private var insertedMenuIdentifiers: Set<UIMenu.Identifier> = []
    private var activationObservers: [NSObjectProtocol] = []

    private init() {
        for name in [UIScene.didActivateNotification, UIScene.willDeactivateNotification,
                     UIWindow.didBecomeKeyNotification, UIWindow.didResignKeyNotification] {
            activationObservers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.requestMenuRebuild() }
            })
        }
    }

    func register(host: BloomMenuHost) {
        pruneHosts()
        let identifier = ObjectIdentifier(host)
        if hosts[identifier] == nil {
            hostOrder.append(identifier)
        }
        hosts[identifier] = WeakHost(host)
        requestMenuRebuild()
    }

    func unregister(host: BloomMenuHost) {
        let identifier = ObjectIdentifier(host)
        hosts.removeValue(forKey: identifier)
        hostOrder.removeAll { $0 == identifier }
        pruneHosts()
        requestMenuRebuild()
    }

    func buildMenu(with builder: UIMenuBuilder, action: Selector) {
        guard builder.system === UIMenuSystem.main else { return }
        for identifier in insertedMenuIdentifiers {
            builder.remove(menu: identifier)
        }
        insertedMenuIdentifiers.removeAll(keepingCapacity: true)
        guard #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            return
        }

        // App-specific menus belong at the menu-bar level, after View when
        // present. A blank submenu under the application menu hides commands.
        var anchor: UIMenu.Identifier = builder.menu(for: .view) != nil ? .view : .application
        for contributor in uniqueContributors(in: activeHosts()) {
            for menu in contributor.bloomMenuElements(action: action) {
                insertedMenuIdentifiers.insert(menu.identifier)
                builder.insertSibling(menu, afterMenu: anchor)
                anchor = menu.identifier
            }
        }
    }

    func keyCommands(action: Selector) -> [UIKeyCommand] {
        guard #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            return []
        }
        return uniqueContributors(in: activeHosts()).flatMap {
            $0.bloomKeyCommands(action: action)
        }
    }

    func perform(namespace: String, id: String) {
        let matches = activeHosts()
            .flatMap(\.bloomMenuContributors)
            .filter { $0.bloomMenuNamespace == namespace }
        // A duplicate namespace can come from multiple hosts in the selected
        // scene. Refuse to guess which one owns the command.
        guard matches.count == 1 else { return }
        matches[0].performBloomCommand(id: id)
    }

    private func uniqueContributors(in hosts: [BloomMenuHost]) -> [BloomMenuContributor] {
        let contributors = hosts.flatMap(\.bloomMenuContributors)
            .filter { !$0.bloomMenuNamespace.isEmpty }
        var counts: [String: Int] = [:]
        contributors.forEach { counts[$0.bloomMenuNamespace, default: 0] += 1 }
        return contributors.filter { counts[$0.bloomMenuNamespace] == 1 }
    }

    private func activeHosts() -> [BloomMenuHost] {
        pruneHosts()
        let visibleHosts = hostOrder.compactMap { hosts[$0]?.value }.filter { host in
            guard let window = host.bloomMenuWindow,
                !window.isHidden,
                window.alpha > 0,
                window.windowScene?.activationState == .foregroundActive
            else { return false }
            return true
        }

        if let responderWindow = BloomActiveResponderProbe.currentWindow() {
            // The responder identifies the scene that currently owns keyboard
            // input. Only its window's menu hosts may contribute or receive a
            // command, even when multiple iPad scenes are foreground-active.
            return visibleHosts.filter { $0.bloomMenuWindow === responderWindow }
        }

        var windows: [ObjectIdentifier: UIWindow] = [:]
        for host in visibleHosts {
            guard let window = host.bloomMenuWindow else { continue }
            windows[ObjectIdentifier(window)] = window
        }
        guard windows.count == 1, let window = windows.values.first else {
            return []
        }
        return visibleHosts.filter { $0.bloomMenuWindow === window }
    }

    private func pruneHosts() {
        hosts = hosts.filter { $0.value.value != nil }
        hostOrder.removeAll { hosts[$0] == nil }
    }

    private func requestMenuRebuild() {
        guard #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            return
        }
        UIMenuSystem.main.setNeedsRebuild()
    }
}

@MainActor
private enum BloomActiveResponderProbe {
    private static weak var responder: UIResponder?

    static func currentWindow() -> UIWindow? {
        responder = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.bloom_captureMenuResponder(_:)),
            to: nil,
            from: nil,
            for: nil
        )
        var current = responder
        while let value = current {
            if let view = value as? UIView, let window = view.window {
                return window
            }
            if let controller = value as? UIViewController,
                let window = controller.viewIfLoaded?.window
            {
                return window
            }
            current = value.next
        }
        return nil
    }

    static func capture(_ responder: UIResponder) {
        self.responder = responder
    }
}

@MainActor
private extension UIResponder {
    @objc func bloom_captureMenuResponder(_ sender: Any?) {
        BloomActiveResponderProbe.capture(self)
    }
}
