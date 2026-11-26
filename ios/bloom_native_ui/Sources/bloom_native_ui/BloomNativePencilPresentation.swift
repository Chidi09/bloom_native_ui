import SwiftUI
import UIKit

@MainActor
protocol BloomNativePencilResponder: AnyObject {
    var pencilWindow: UIWindow? { get }
    func suspendForModalPresentation()
    func resumeAfterModalPresentation()
}

@MainActor
private final class BloomWeakPencilResponder {
    weak var value: (any BloomNativePencilResponder)?

    init(_ value: any BloomNativePencilResponder) {
        self.value = value
    }
}

@MainActor
private final class BloomWeakPencilWindow {
    weak var value: UIWindow?

    init(_ value: UIWindow) {
        self.value = value
    }
}

/// Tracks PencilKit responders by native tree identity. A caller may optionally
/// scope a presentation to the exact window that owns it; no global window lookup
/// is performed.
@MainActor
enum BloomNativePencilResponders {
    private static var responders: [ObjectIdentifier: [BloomWeakPencilResponder]] = [:]
    @MainActor
    private final class Suspension {
        let modelKey: ObjectIdentifier
        let window: BloomWeakPencilWindow?
        var responders: [BloomWeakPencilResponder] = []

        init(modelKey: ObjectIdentifier, window: UIWindow?) {
            self.modelKey = modelKey
            if let window {
                self.window = BloomWeakPencilWindow(window)
            } else {
                self.window = nil
            }
        }

        func matches(_ responder: any BloomNativePencilResponder) -> Bool {
            guard let window else { return true }
            guard let targetWindow = window.value, let responderWindow = responder.pencilWindow
            else { return false }
            return targetWindow === responderWindow
        }
    }
    private static var suspensions: [UUID: Suspension] = [:]

    static func register(
        model: BloomPropsModel,
        responder: any BloomNativePencilResponder
    ) {
        let key = ObjectIdentifier(model)
        var entries = responders[key] ?? []
        entries.removeAll { $0.value == nil || $0.value === responder }
        entries.append(BloomWeakPencilResponder(responder))
        responders[key] = entries
        refresh(model: model, responder: responder)
    }

    static func unregister(
        model: BloomPropsModel,
        responder: any BloomNativePencilResponder
    ) {
        let key = ObjectIdentifier(model)
        responders[key]?.removeAll { $0.value == nil || $0.value === responder }
        if responders[key]?.isEmpty == true { responders.removeValue(forKey: key) }
    }

    fileprivate static func suspend(model: BloomPropsModel, window: UIWindow?) -> UUID {
        let token = UUID()
        let suspension = Suspension(modelKey: ObjectIdentifier(model), window: window)
        suspensions[token] = suspension
        for entry in responders[suspension.modelKey] ?? [] {
            guard let responder = entry.value, suspension.matches(responder) else { continue }
            responder.suspendForModalPresentation()
            suspension.responders.append(BloomWeakPencilResponder(responder))
        }
        return token
    }

    fileprivate static func resume(_ token: UUID) {
        guard let suspension = suspensions.removeValue(forKey: token) else { return }
        suspension.responders.forEach { $0.value?.resumeAfterModalPresentation() }
    }

    /// Reconciles active modal scopes when a Pencil canvas is inserted or moves
    /// between windows while another presentation is still on screen.
    static func refresh(model: BloomPropsModel, responder: any BloomNativePencilResponder) {
        let key = ObjectIdentifier(model)
        for suspension in suspensions.values where suspension.modelKey == key {
            let index = suspension.responders.firstIndex { $0.value === responder }
            if suspension.matches(responder) {
                guard index == nil else { continue }
                responder.suspendForModalPresentation()
                suspension.responders.append(BloomWeakPencilResponder(responder))
            } else if let index {
                suspension.responders.remove(at: index)
                responder.resumeAfterModalPresentation()
            }
        }
    }
}

/// A per-presentation, idempotent lease. Repeated acquire/release calls do not
/// alter responder suspension counts, which keeps nested dismiss paths safe.
@MainActor
final class BloomNativePencilPresentationLease {
    private var token: UUID?

    deinit {
        guard let token else { return }
        Task { @MainActor in BloomNativePencilResponders.resume(token) }
    }

    func acquire(model: BloomPropsModel, window: UIWindow? = nil) {
        guard token == nil else { return }
        token = BloomNativePencilResponders.suspend(model: model, window: window)
    }

    func release() {
        guard let token else { return }
        self.token = nil
        BloomNativePencilResponders.resume(token)
    }
}
