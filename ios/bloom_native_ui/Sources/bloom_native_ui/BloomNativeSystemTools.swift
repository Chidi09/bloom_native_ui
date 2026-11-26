import MediaPlayer
import PassKit
import ReplayKit
import SwiftUI
import UIKit

@MainActor
func bloomNativeSystemToolsView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
    switch node.type {
    case "systemTools.print":
        return AnyView(BloomNativePrintButton(node: node, model: model))
    case "systemTools.addWalletPass":
        return AnyView(BloomNativeAddWalletPassButton(node: node, model: model))
    case "systemTools.mediaPicker":
        return AnyView(BloomNativeMediaPickerButton(node: node, model: model))
    case "systemTools.broadcastPicker":
        return AnyView(BloomNativeBroadcastPickerNode(node: node, model: model))
    default:
        return nil
    }
}

@MainActor
private func systemToolButton(title: String) -> UIButton {
    let button = UIButton(type: .system)
    button.setTitle(title, for: .normal)
    button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    button.backgroundColor = .secondarySystemBackground
    button.tintColor = .label
    button.layer.cornerRadius = 10
    button.layer.cornerCurve = .continuous
    button.accessibilityTraits.insert(.button)
    button.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
    ])
    return button
}

@MainActor
private func systemToolPresenter(from view: UIView) -> UIViewController? {
    guard let window = view.window else { return nil }
    var responder: UIResponder? = view
    while let current = responder {
        if let controller = current as? UIViewController,
            controller.viewIfLoaded?.window === window
        {
            return controller
        }
        responder = current.next
    }
    // The window is taken from this native control, so the fallback remains
    // within its owning scene instead of searching UIApplication windows.
    return window.rootViewController
}

private func systemToolError(
    _ node: BloomTreeNode, _ model: BloomPropsModel, _ requestId: String,
    _ code: String, _ message: String, cancelled: Bool = false
) {
    node.emit(model, "error", [
        "requestId": requestId,
        "code": code,
        "message": message,
        "cancelled": cancelled,
    ])
}

@MainActor
private struct BloomNativePrintButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> UIButton {
        let button = systemToolButton(title: node.string("title", "Print"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }
    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }
    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject, UIPrintInteractionControllerDelegate {
        private static weak var active: Coordinator?
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        weak var anchorWindow: UIWindow?
        private var requestID: String?
        private var controller: UIPrintInteractionController?
        private var scopedURL: URL?
        private var didEmitCompletion = false
        private var isActive = true
        private lazy var pencilLease = BloomNativePencilPresentationLease()

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title", "Print"), for: .normal)
            button.isEnabled = node.bool("enabled", true)
            button.accessibilityLabel = node.string("title", "Print")
            if requestID != nil &&
                (!button.isEnabled || requestID != node.string("requestId"))
            {
                cancel(report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            let id = node.string("requestId")
            guard requestID == nil else {
                systemToolError(node, model, id, "already_in_progress", "A print sheet is already open.")
                return
            }
            guard let button, let window = button.window else {
                systemToolError(node, model, id, "missing_presentation_window", "The print button is not attached to a window.")
                return
            }
            guard Self.active == nil else {
                systemToolError(node, model, id, "print_in_progress", "Another print sheet is already open.")
                return
            }
            let printController = UIPrintInteractionController.shared
            guard prepare(printController, requestId: id) else { return }

            requestID = id
            Self.active = self
            anchorWindow = window
            controller = printController
            didEmitCompletion = false
            pencilLease.acquire(model: model, window: window)
            printController.delegate = self
            let completion: UIPrintInteractionController.CompletionHandler = { [weak self] controller, completed, error in
                guard let self, self.requestID == id, !self.didEmitCompletion else { return }
                self.didEmitCompletion = true
                if let error {
                    let nsError = error as NSError
                    systemToolError(self.node, self.model, id, "print_failed", nsError.localizedDescription)
                } else {
                    self.node.emit(self.model, "finished", ["requestId": id, "completed": completed])
                }
                self.finish()
            }
            let presented: Bool
            if button.traitCollection.userInterfaceIdiom == .pad {
                presented = printController.present(from: button.bounds, in: button, animated: true, completionHandler: completion)
            } else {
                presented = printController.present(animated: true, completionHandler: completion)
            }
            if !presented {
                finish()
                systemToolError(node, model, id, "presentation_failed", "UIKit could not display the print options.")
            }
        }

        private func prepare(_ printController: UIPrintInteractionController, requestId: String) -> Bool {
            let source = node.props["source"] as? [String: Any] ?? [:]
            let jobName = node.string("jobName", "Document")
            let info = UIPrintInfo(dictionary: nil)
            info.jobName = jobName
            info.outputType = .general
            printController.printInfo = info
            printController.showsNumberOfCopies = true
            printController.printingItem = nil
            printController.printFormatter = nil
            if source["kind"] as? String == "file",
                let path = source["path"] as? String
            {
                let url = URL(fileURLWithPath: path)
                let ext = url.pathExtension.lowercased()
                guard ["pdf", "png", "jpg", "jpeg"].contains(ext),
                    FileManager.default.fileExists(atPath: path)
                else {
                    systemToolError(node, model, requestId, "invalid_print_file", "The local PDF or image file is missing or unsupported.")
                    return false
                }
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
                    let size = values.fileSize, size <= 100 * 1024 * 1024
                else {
                    systemToolError(node, model, requestId, "print_file_too_large", "Print files must be at most 100 MB.")
                    return false
                }
                if url.startAccessingSecurityScopedResource() { scopedURL = url }
                printController.printingItem = url
                if ext == "png" || ext == "jpg" || ext == "jpeg" {
                    info.outputType = .photo
                }
                return true
            }
            if source["kind"] as? String == "html",
                let html = source["html"] as? String,
                !html.isEmpty, html.utf8.count <= 1_000_000
            {
                let formatter = UIMarkupTextPrintFormatter(markupText: Self.safeHTML(html))
                formatter.perPageContentInsets = UIEdgeInsets(top: 36, left: 36, bottom: 36, right: 36)
                printController.printFormatter = formatter
                return true
            }
            systemToolError(node, model, requestId, "invalid_print_source", "Choose one supported local PDF/image or bounded HTML source.")
            return false
        }

        private static func safeHTML(_ input: String) -> String {
            var markup = input
            let blocked = ["script", "style", "iframe", "object", "embed", "svg", "math", "form"]
            for name in blocked {
                let pattern = "(?is)<" + name + "\\b[^>]*>.*?</" + name + "\\s*>"
                markup = markup.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
            }
            markup = markup.replacingOccurrences(of: "(?is)<!--.*?-->", with: "", options: .regularExpression)
            guard let regex = try? NSRegularExpression(pattern: "(?is)</?([a-z][a-z0-9]*)\\b[^>]*>") else {
                return "<html><body></body></html>"
            }
            let allowed: Set<String> = ["p", "br", "h1", "h2", "h3", "strong", "b", "em", "i", "u", "ul", "ol", "li", "blockquote", "hr", "div", "span", "table", "thead", "tbody", "tr", "th", "td"]
            let matches = regex.matches(in: markup, range: NSRange(markup.startIndex..., in: markup))
            for match in matches.reversed() {
                guard let fullRange = Range(match.range, in: markup),
                    let nameRange = Range(match.range(at: 1), in: markup)
                else { continue }
                let rawTag = String(markup[fullRange])
                let name = String(markup[nameRange]).lowercased()
                if allowed.contains(name) {
                    let closing = rawTag.hasPrefix("</")
                    markup.replaceSubrange(fullRange, with: closing ? "</\(name)>" : "<\(name)>")
                } else {
                    markup.replaceSubrange(fullRange, with: "")
                }
            }
            return "<html><head><meta charset=\"utf-8\"></head><body>\(markup)</body></html>"
        }

        func printInteractionControllerDidDismissPrinterOptions(_ printInteractionController: UIPrintInteractionController) {
            guard requestID != nil, !didEmitCompletion else { return }
            didEmitCompletion = true
            let id = requestID ?? ""
            node.emit(model, "finished", ["requestId": id, "completed": false])
            finish()
        }

        private func cancel(report: Bool) {
            guard let id = requestID else { return }
            didEmitCompletion = true
            controller?.dismiss(animated: false)
            finish()
            if report { systemToolError(node, model, id, "cancelled", "Printing was cancelled.", cancelled: true) }
        }

        private func finish() {
            controller?.delegate = nil
            controller?.printingItem = nil
            controller?.printFormatter = nil
            controller = nil
            if let scopedURL { scopedURL.stopAccessingSecurityScopedResource() }
            scopedURL = nil
            requestID = nil
            anchorWindow = nil
            pencilLease.release()
            if Self.active === self { Self.active = nil }
        }

        func deactivate() {
            isActive = false
            cancel(report: false)
        }
    }
}

@MainActor
private struct BloomNativeAddWalletPassButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> UIButton {
        let button = systemToolButton(title: node.string("title", "Add to Wallet"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }
    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }
    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency PKAddPassesViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        weak var presenter: UIViewController?
        private var presentedController: PKAddPassesViewController?
        private var requestID: String?
        private var scopedURL: URL?
        private var didFinish = false
        private var isActive = true
        private lazy var pencilLease = BloomNativePencilPresentationLease()

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title", "Add to Wallet"), for: .normal)
            button.accessibilityLabel = node.string("title", "Add to Wallet")
            button.isEnabled = node.bool("enabled", true)
            if requestID != nil && (!button.isEnabled || requestID != node.string("requestId")) {
                cancel(report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            let id = node.string("requestId")
            guard requestID == nil else {
                systemToolError(node, model, id, "already_in_progress", "The Wallet sheet is already open.")
                return
            }
            guard PKAddPassesViewController.canAddPasses() else {
                systemToolError(node, model, id, "wallet_unavailable", "This device can't add passes to Wallet.")
                return
            }
            guard let button, let window = button.window,
                let presenter = systemToolPresenter(from: button)
            else {
                systemToolError(node, model, id, "missing_presentation_window", "The Wallet button is not attached to a presentable window.")
                return
            }
            guard presenter.presentedViewController == nil else {
                systemToolError(node, model, id, "presentation_busy", "The current screen is already presenting another interface.")
                return
            }
            let url = URL(fileURLWithPath: node.string("path"))
            guard url.pathExtension.lowercased() == "pkpass",
                FileManager.default.fileExists(atPath: url.path)
            else {
                systemToolError(node, model, id, "invalid_pass_file", "The local .pkpass file is missing.")
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if !scoped { scopedURL = nil } }
            do {
                let values = try url.resourceValues(forKeys: [.fileSizeKey])
                guard let size = values.fileSize, size <= 50 * 1024 * 1024 else {
                    systemToolError(node, model, id, "pass_file_too_large", "Pass files must be at most 50 MB.")
                    if scoped { url.stopAccessingSecurityScopedResource() }
                    return
                }
                let data = try Data(contentsOf: url, options: [.mappedIfSafe])
                let pass = try PKPass(data: data)
                guard let controller = PKAddPassesViewController(pass: pass) else {
                    systemToolError(node, model, id, "pass_presentation_unavailable", "Wallet couldn't create an add-pass view for this pass.")
                    if scoped { url.stopAccessingSecurityScopedResource() }
                    return
                }
                requestID = id
                didFinish = false
                self.presenter = presenter
                presentedController = controller
                if scoped { scopedURL = url }
                controller.delegate = self
                pencilLease.acquire(model: model, window: window)
                presenter.present(controller, animated: true) { [weak self, weak controller] in
                    guard let self, let controller, self.requestID == id else { return }
                    controller.presentationController?.delegate = self
                }
            } catch {
                if scoped { url.stopAccessingSecurityScopedResource() }
                systemToolError(node, model, id, "invalid_pass_signature", error.localizedDescription)
            }
        }

        func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
            guard controller === presentedController, !didFinish else { return }
            let presentationHost = presenter
            guard let id = requestID else { return }
            didFinish = true
            node.emit(model, "dismissed", ["requestId": id])
            if let presentationHost {
                presentationHost.dismiss(animated: true) { [weak self] in self?.finish() }
            } else {
                controller.dismiss(animated: true) { [weak self] in self?.finish() }
            }
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            if !didFinish, let id = requestID {
                didFinish = true
                node.emit(model, "dismissed", ["requestId": id])
            }
            finish()
        }

        private func cancel(report: Bool) {
            guard let id = requestID else { return }
            didFinish = true
            presentedController?.dismiss(animated: false)
            finish()
            if report { systemToolError(node, model, id, "cancelled", "Adding the pass was cancelled.", cancelled: true) }
        }

        private func finish() {
            presentedController?.presentationController?.delegate = nil
            presentedController?.delegate = nil
            presentedController = nil
            presenter = nil
            requestID = nil
            if let scopedURL { scopedURL.stopAccessingSecurityScopedResource() }
            scopedURL = nil
            pencilLease.release()
        }

        func deactivate() {
            isActive = false
            cancel(report: false)
        }
    }
}

@MainActor
private struct BloomNativeMediaPickerButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> UIButton {
        let button = systemToolButton(title: node.string("title", "Choose music"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }
    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }
    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency MPMediaPickerControllerDelegate, UIAdaptivePresentationControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        weak var presenter: UIViewController?
        private var picker: MPMediaPickerController?
        private var requestID: String?
        private var generation = 0
        private var didSelect = false
        private var isActive = true
        private lazy var pencilLease = BloomNativePencilPresentationLease()

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title", "Choose music"), for: .normal)
            button.accessibilityLabel = node.string("title", "Choose music")
            button.isEnabled = node.bool("enabled", true)
            if requestID != nil && (!button.isEnabled || requestID != node.string("requestId")) {
                cancel(report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            let id = node.string("requestId")
            guard requestID == nil else {
                systemToolError(node, model, id, "already_in_progress", "The media picker is already open.")
                return
            }
            guard let usage = Bundle.main.object(forInfoDictionaryKey: "NSAppleMusicUsageDescription") as? String,
                !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                systemToolError(node, model, id, "missing_usage_description", "Add a nonempty NSAppleMusicUsageDescription to the containing app before using the media library.")
                return
            }
            guard let button, let window = button.window,
                let presenter = systemToolPresenter(from: button)
            else {
                systemToolError(node, model, id, "missing_presentation_window", "The media picker button is not attached to a presentable window.")
                return
            }
            guard presenter.presentedViewController == nil else {
                systemToolError(node, model, id, "presentation_busy", "The current screen is already presenting another interface.")
                return
            }
            requestID = id
            generation += 1
            let expectedGeneration = generation
            self.presenter = presenter
            let status = MPMediaLibrary.authorizationStatus()
            emitAuthorization(status, id: id)
            switch status {
            case .authorized:
                presentPicker(requestId: id, generation: expectedGeneration, window: window)
            case .notDetermined:
                MPMediaLibrary.requestAuthorization { [weak self, weak window] newStatus in
                    DispatchQueue.main.async {
                        guard let self, self.isActive, self.generation == expectedGeneration,
                            self.requestID == id, let window
                        else { return }
                        self.emitAuthorization(newStatus, id: id)
                        if newStatus == .authorized {
                            self.presentPicker(requestId: id, generation: expectedGeneration, window: window)
                        } else {
                            self.finish()
                            systemToolError(self.node, self.model, id, "media_permission_\(Self.statusName(newStatus))", "Access to the media library was not authorized.")
                        }
                    }
                }
            case .denied, .restricted:
                finish()
                systemToolError(node, model, id, "media_permission_\(Self.statusName(status))", "Access to the media library is not available.")
            @unknown default:
                finish()
                systemToolError(node, model, id, "media_permission_unknown", "The media library returned an unknown authorization status.")
            }
        }

        private func presentPicker(requestId: String, generation: Int, window: UIWindow) {
            guard self.generation == generation, requestID == requestId,
                let presenter, presenter.viewIfLoaded?.window === window
            else {
                finish()
                systemToolError(node, model, requestId, "presentation_unavailable", "The media picker presentation scene is no longer active.")
                return
            }
            let controller = MPMediaPickerController(mediaTypes: .anyAudio)
            controller.delegate = self
            controller.allowsPickingMultipleItems = node.bool("allowsPickingMultipleItems", true)
            controller.showsCloudItems = true
            controller.prompt = "Choose audio to use in this app"
            picker = controller
            didSelect = false
            pencilLease.acquire(model: model, window: window)
            presenter.present(controller, animated: true) { [weak self, weak controller] in
                guard let self, let controller, self.requestID == requestId else { return }
                controller.presentationController?.delegate = self
            }
        }

        func mediaPicker(_ mediaPicker: MPMediaPickerController, didPickMediaItems mediaItemCollection: MPMediaItemCollection) {
            guard mediaPicker === picker, let id = requestID, !didSelect else { return }
            didSelect = true
            let items: [[String: Any]] = mediaItemCollection.items.map { item in
                var value: [String: Any] = [
                    "persistentId": String(item.persistentID),
                    "mediaType": Self.mediaType(item.mediaType),
                ]
                if let title = item.title { value["title"] = title }
                if let artist = item.artist { value["artist"] = artist }
                if let album = item.albumTitle { value["albumTitle"] = album }
                value["durationSeconds"] = item.playbackDuration.isFinite ? item.playbackDuration : 0
                return value
            }
            node.emit(model, "selection", ["requestId": id, "items": items])
            picker?.dismiss(animated: true) { [weak self] in self?.finish() }
        }

        func mediaPickerDidCancel(_ mediaPicker: MPMediaPickerController) {
            guard mediaPicker === picker, let id = requestID else { return }
            didSelect = true
            systemToolError(node, model, id, "cancelled", "Media selection was cancelled.", cancelled: true)
            picker?.dismiss(animated: true) { [weak self] in self?.finish() }
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            if !didSelect, let id = requestID {
                didSelect = true
                systemToolError(node, model, id, "cancelled", "Media selection was cancelled.", cancelled: true)
            }
            finish()
        }

        private func emitAuthorization(_ status: MPMediaLibraryAuthorizationStatus, id: String) {
            node.emit(model, "authorization", ["requestId": id, "status": Self.statusName(status)])
        }

        private static func statusName(_ status: MPMediaLibraryAuthorizationStatus) -> String {
            switch status {
            case .notDetermined: return "notDetermined"
            case .restricted: return "restricted"
            case .denied: return "denied"
            case .authorized: return "authorized"
            @unknown default: return "unknown"
            }
        }

        private static func mediaType(_ type: MPMediaType) -> String {
            if type == .music { return "music" }
            if type == .podcast { return "podcast" }
            if type == .audioBook { return "audiobook" }
            return "otherAudio"
        }

        private func cancel(report: Bool) {
            guard let id = requestID else { return }
            generation += 1
            if report { systemToolError(node, model, id, "cancelled", "Media selection was cancelled.", cancelled: true) }
            picker?.dismiss(animated: false)
            finish()
        }

        private func finish() {
            picker?.presentationController?.delegate = nil
            picker?.delegate = nil
            picker = nil
            presenter = nil
            requestID = nil
            pencilLease.release()
        }

        func deactivate() {
            isActive = false
            cancel(report: false)
        }
    }
}

@MainActor
private struct BloomNativeBroadcastPickerNode: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 52, height: 52))
        context.coordinator.update(node: node, model: model, picker: picker)
        return picker
    }
    func updateUIView(_ picker: RPSystemBroadcastPickerView, context: Context) {
        context.coordinator.update(node: node, model: model, picker: picker)
    }
    static func dismantleUIView(_ picker: RPSystemBroadcastPickerView, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var picker: RPSystemBroadcastPickerView?
        weak var button: UIButton?
        private var isActive = true
        private var bindingScheduled = false
        private var bindingAttempts = 0
        private var captureObserver: NSObjectProtocol?
        private weak var observedScreen: UIScreen?
        private var lastCaptureState: Bool?
        private var lastCaptureRequestID: String?

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
            super.init()
            captureObserver = NotificationCenter.default.addObserver(
                forName: UIScreen.capturedDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.emitCaptureStateIfChanged()
                }
            }
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, picker: RPSystemBroadcastPickerView) {
            self.node = node
            self.model = model
            self.picker = picker
            picker.preferredExtension = node.string("preferredExtension").isEmpty
                ? nil : node.string("preferredExtension")
            picker.showsMicrophoneButton = node.bool("showsMicrophoneButton", true)
            picker.isUserInteractionEnabled = node.bool("enabled", true)
            picker.tintColor = .label
            bindButton(in: picker)
            emitCaptureStateIfChanged()
            if picker.window == nil {
                DispatchQueue.main.async { [weak self, weak picker] in
                    guard let self, self.isActive, picker != nil else { return }
                    self.emitCaptureStateIfChanged()
                }
            }
        }

        private func bindButton(in picker: UIView) {
            guard isActive else { return }
            if let control = findControl(in: picker) {
                if button !== control {
                    button?.removeTarget(self, action: #selector(didTapPicker), for: .touchUpInside)
                    button = control
                    control.addTarget(self, action: #selector(didTapPicker), for: .touchUpInside)
                }
                bindingAttempts = 0
                return
            }
            guard !bindingScheduled, bindingAttempts < 12 else { return }
            bindingScheduled = true
            DispatchQueue.main.async { [weak self, weak picker] in
                guard let self else { return }
                self.bindingScheduled = false
                guard let picker, self.isActive else { return }
                self.bindingAttempts += 1
                self.bindButton(in: picker)
            }
        }

        private func findControl(in view: UIView) -> UIButton? {
            if let button = view as? UIButton { return button }
            for child in view.subviews {
                if let button = findControl(in: child) { return button }
            }
            return nil
        }

        @objc private func didTapPicker() {
            guard isActive, node.bool("enabled", true) else { return }
            node.emit(model, "pickerTap", ["requestId": node.string("requestId")])
        }

        private func emitCaptureStateIfChanged() {
            guard isActive, let screen = picker?.window?.screen else { return }
            let isCaptured = screen.isCaptured
            let requestID = node.string("requestId")
            guard observedScreen !== screen || lastCaptureState != isCaptured ||
                lastCaptureRequestID != requestID else { return }
            observedScreen = screen
            lastCaptureState = isCaptured
            lastCaptureRequestID = requestID
            node.emit(model, "screenCaptureChanged", [
                "requestId": requestID,
                "isCaptured": isCaptured,
            ])
        }

        func deactivate() {
            isActive = false
            button?.removeTarget(self, action: #selector(didTapPicker), for: .touchUpInside)
            button = nil
            picker = nil
            if let captureObserver {
                NotificationCenter.default.removeObserver(captureObserver)
                self.captureObserver = nil
            }
            observedScreen = nil
            lastCaptureState = nil
            lastCaptureRequestID = nil
        }
    }
}
