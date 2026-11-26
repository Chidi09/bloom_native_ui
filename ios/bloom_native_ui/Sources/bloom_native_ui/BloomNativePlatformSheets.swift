import Contacts
import ContactsUI
import EventKit
import EventKitUI
import MessageUI
import SafariServices
import SwiftUI
import UIKit

/// Called by BloomTreeNodeView for modal iOS platform interfaces.
/// Returns nil for node types owned by other native view providers.
@MainActor
func bloomPlatformSheet(
    node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?
) -> AnyView? {
    switch node.type {
    case "platform.safariSheet":
        return AnyView(BloomPlatformSafariSheet(node: node, model: model, namespace: namespace))
    case "platform.contactPicker":
        return AnyView(BloomPlatformContactPicker(node: node, model: model, namespace: namespace))
    case "platform.mailComposer":
        return AnyView(BloomPlatformMailComposer(node: node, model: model, namespace: namespace))
    case "platform.messageComposer":
        return AnyView(BloomPlatformMessageComposer(node: node, model: model, namespace: namespace))
    case "platform.eventEditor":
        return AnyView(BloomPlatformEventEditor(node: node, model: model, namespace: namespace))
    case "platform.eventViewer":
        return AnyView(BloomPlatformEventViewer(node: node, model: model, namespace: namespace))
    default:
        return nil
    }
}

@MainActor
private final class BloomPlatformDismissTracker: ObservableObject {
    private var didDismiss = false
    func reset() { didDismiss = false }
    func emit(node: BloomTreeNode, model: BloomPropsModel) {
        guard !didDismiss else { return }
        didDismiss = true
        node.emit(model, "dismiss")
    }
}

private func platformError(
    _ node: BloomTreeNode, _ model: BloomPropsModel, _ code: String, _ message: String
) {
    node.emit(model, "error", ["code": code, "message": message])
}

private func platformURL(_ raw: String) -> URL? {
    guard let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
        ["http", "https"].contains(scheme), url.host != nil
    else { return nil }
    return url
}

private struct BloomPlatformSafariSheet: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()

    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
        }) {
            if let url = platformURL(node.string("url")) {
                BloomSafariController(
                    url: url, node: node, model: model, isPresented: $presented)
                .ignoresSafeArea()
            } else {
                Color.clear.onAppear {
                    platformError(
                        node, model, "unsafe_url", "Safari requires an absolute HTTP or HTTPS URL.")
                    presented = false
                }
            }
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }

    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else { presented = false; return }
        guard !presented else { return }
        dismissTracker.reset()
        pencilLease.acquire(model: model)
        presented = value
    }
}

private struct BloomSafariController: UIViewControllerRepresentable {
    let url: URL
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: SFSafariViewController, coordinator: Coordinator
    ) { coordinator.finish = nil }

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            finish?()
            finish = nil
        }
        func safariViewController(
            _ controller: SFSafariViewController, didCompleteInitialLoad didLoadSuccessfully: Bool
        ) { node.emit(model, "initialLoad", didLoadSuccessfully) }
        func safariViewController(
            _ controller: SFSafariViewController, initialLoadDidRedirectTo url: URL
        ) { node.emit(model, "redirect", url.absoluteString) }
    }
}

private struct BloomPlatformContactPicker: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
        }) {
            BloomContactsController(node: node, model: model, isPresented: $presented)
                .ignoresSafeArea()
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        if value { dismissTracker.reset() }
        if value { pencilLease.acquire(model: model) }
        presented = value
    }
}

private struct BloomContactsController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let controller = CNContactPickerViewController()
        controller.delegate = context.coordinator
        controller.displayedPropertyKeys = [
            CNContactPhoneNumbersKey,
            CNContactEmailAddressesKey,
        ]
        return controller
    }
    func updateUIViewController(_ controller: CNContactPickerViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: CNContactPickerViewController, coordinator: Coordinator
    ) { coordinator.finish = nil }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let phones = contact.phoneNumbers.map { $0.value.stringValue }
            let emails = contact.emailAddresses.map { String($0.value) }
            node.emit(model, "select", [
                "identifier": contact.identifier,
                "givenName": contact.givenName,
                "middleName": contact.middleName,
                "familyName": contact.familyName,
                "organizationName": contact.organizationName,
                "phoneNumbers": phones,
                "emailAddresses": emails,
            ])
            finish?()
            finish = nil
        }
        func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
            finish?()
            finish = nil
        }
    }
}

private struct BloomPlatformMailComposer: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
        }) {
            BloomMailController(node: node, model: model, isPresented: $presented)
                .ignoresSafeArea()
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else { presented = false; return }
        dismissTracker.reset()
        guard MFMailComposeViewController.canSendMail() else {
            platformError(
                node, model, "unavailable",
                "Mail is not configured on this device, so the composer cannot be shown.")
            presented = false
            dismissTracker.emit(node: node, model: model)
            return
        }
        pencilLease.acquire(model: model)
        presented = true
    }
}

private struct BloomMailController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> UIViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setSubject(node.string("subject"))
        controller.setMessageBody(node.string("body"), isHTML: node.bool("isHtml"))
        controller.setToRecipients(node.props["recipients"] as? [String] ?? [])
        let attachments = node.props["attachments"] as? [[String: Any]] ?? []
        do {
            for item in attachments {
                guard let path = item["path"] as? String,
                    let type = item["mimeType"] as? String,
                    let name = item["fileName"] as? String
                else { throw BloomComposerError.invalidAttachment }
                let data = try Data(contentsOf: URL(fileURLWithPath: path))
                controller.addAttachmentData(data, mimeType: type, fileName: name)
            }
            return controller
        } catch {
            platformError(
                node, model, "attachment_unavailable",
                "A mail attachment could not be read: \(error.localizedDescription)")
            DispatchQueue.main.async { isPresented = false }
            return UIViewController()
        }
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(_ controller: UIViewController, coordinator: Coordinator) {
        coordinator.finish = nil
    }
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func mailComposeController(
            _ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            let status: String
            switch result {
            case .sent: status = "sent"
            case .saved: status = "saved"
            case .cancelled: status = "cancelled"
            case .failed: status = "failed"
            @unknown default: status = "unknown"
            }
            if let error {
                platformError(node, model, "composer_failed", error.localizedDescription)
            }
            node.emit(model, "result", status)
            finish?()
            finish = nil
        }
    }
}

private enum BloomComposerError: LocalizedError {
    case invalidAttachment
    var errorDescription: String? { "The attachment entry is malformed." }
}

private struct BloomPlatformMessageComposer: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
        }) {
            BloomMessageController(node: node, model: model, isPresented: $presented)
                .ignoresSafeArea()
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else { presented = false; return }
        guard !presented else { return }
        dismissTracker.reset()
        guard MFMessageComposeViewController.canSendText() else {
            platformError(
                node, model, "unavailable",
                "Messaging is not available on this device, so the composer cannot be shown.")
            presented = false
            dismissTracker.emit(node: node, model: model)
            return
        }
        if node.props["subject"] != nil && !MFMessageComposeViewController.canSendSubject() {
            platformError(
                node, model, "subject_unavailable",
                "This device does not support a subject field in messages.")
            presented = false
            dismissTracker.emit(node: node, model: model)
            return
        }
        pencilLease.acquire(model: model)
        presented = true
    }
}

private struct BloomMessageController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.messageComposeDelegate = context.coordinator
        controller.body = node.string("body")
        controller.recipients = node.props["recipients"] as? [String] ?? []
        if node.props["subject"] != nil { controller.subject = node.string("subject") }
        return controller
    }
    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: MFMessageComposeViewController, coordinator: Coordinator
    ) { coordinator.finish = nil }
    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func messageComposeViewController(
            _ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult
        ) {
            let status: String
            switch result {
            case .sent: status = "sent"
            case .cancelled: status = "cancelled"
            case .failed: status = "failed"
            @unknown default: status = "unknown"
            }
            node.emit(model, "result", status)
            finish?()
            finish = nil
        }
    }
}

@MainActor
private final class BloomEventStoreHolder: ObservableObject {
    let store = EKEventStore()
    private var authorizationInFlight = false
    private var pending: [(Result<Void, Error>) -> Void] = []

    func authorizeForNewEvent(completion: @escaping (Result<Void, Error>) -> Void) {
        if #available(iOS 17.0, *) {
            // EventKitUI owns the save flow on iOS 17+. The editor can create
            // an event without granting the containing app calendar access.
            completion(.success(()))
        } else {
            guard Self.hasUsageDescription("NSCalendarsUsageDescription") else {
                completion(.failure(BloomCalendarError.missingUsageDescription(
                    "NSCalendarsUsageDescription")))
                return
            }
            let status = EKEventStore.authorizationStatus(for: .event)
            if status == .authorized {
                completion(.success(()))
                return
            }
            requestAccess(completion, request: { done in
                self.store.requestAccess(to: .event, completion: done)
            })
        }
    }

    func authorizeForEventReading(completion: @escaping (Result<Void, Error>) -> Void) {
        if #available(iOS 17.0, *) {
            guard Self.hasUsageDescription("NSCalendarsFullAccessUsageDescription") else {
                completion(.failure(BloomCalendarError.missingUsageDescription(
                    "NSCalendarsFullAccessUsageDescription")))
                return
            }
            if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
                completion(.success(()))
                return
            }
            requestAccess(completion, request: { done in
                self.store.requestFullAccessToEvents(completion: done)
            })
        } else {
            guard Self.hasUsageDescription("NSCalendarsUsageDescription") else {
                completion(.failure(BloomCalendarError.missingUsageDescription(
                    "NSCalendarsUsageDescription")))
                return
            }
            if EKEventStore.authorizationStatus(for: .event) == .authorized {
                completion(.success(()))
                return
            }
            requestAccess(completion, request: { done in
                self.store.requestAccess(to: .event, completion: done)
            })
        }
    }

    private func requestAccess(
        _ completion: @escaping (Result<Void, Error>) -> Void,
        request: (@escaping @Sendable (Bool, Error?) -> Void) -> Void
    ) {
        pending.append(completion)
        guard !authorizationInFlight else { return }
        authorizationInFlight = true
        request { [weak self] granted, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.authorizationInFlight = false
                let result: Result<Void, Error> = if let error {
                    .failure(error)
                } else if granted {
                    .success(())
                } else {
                    .failure(BloomCalendarError.accessDenied)
                }
                let callbacks = self.pending
                self.pending.removeAll()
                callbacks.forEach { $0(result) }
            }
        }
    }

    private static func hasUsageDescription(_ key: String) -> Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private enum BloomCalendarError: LocalizedError {
    case missingUsageDescription(String)
    case accessDenied
    case eventNotFound
    var errorDescription: String? {
        switch self {
        case .missingUsageDescription(let key):
            return "Add a nonempty \(key) string to the host app's Info.plist before requesting Calendar access."
        case .accessDenied:
            return "Calendar access was not granted."
        case .eventNotFound:
            return "The Calendar event could not be found."
        }
    }
    var code: String {
        switch self {
        case .missingUsageDescription: return "missing_usage_description"
        case .accessDenied: return "calendar_access_denied"
        case .eventNotFound: return "event_not_found"
        }
    }
}

private struct BloomPlatformEventEditor: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var eventStore = BloomEventStoreHolder()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()
    @State private var requestInProgress = false
    @State private var wantsPresentation = false
    @State private var presentationGeneration = 0
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
        }) {
            BloomEventEditController(
                node: node, model: model, store: eventStore.store, isPresented: $presented)
                .ignoresSafeArea()
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
        .onDisappear { invalidatePendingPresentation() }
    }
    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else {
            invalidatePendingPresentation()
            return
        }
        guard !wantsPresentation else { return }
        dismissTracker.reset()
        pencilLease.acquire(model: model)
        wantsPresentation = true
        requestInProgress = true
        presentationGeneration += 1
        let generation = presentationGeneration
        eventStore.authorizeForNewEvent { result in
            guard wantsPresentation, generation == presentationGeneration else { return }
            requestInProgress = false
            switch result {
            case .success: presented = true
            case .failure(let error):
                let calendarError = error as? BloomCalendarError
                platformError(
                    node, model, calendarError?.code ?? "calendar_access_failed",
                    error.localizedDescription)
                wantsPresentation = false
                pencilLease.release()
                dismissTracker.emit(node: node, model: model)
            }
        }
    }

    private func invalidatePendingPresentation() {
        let hadPresentedSheet = presented
        presentationGeneration += 1
        wantsPresentation = false
        requestInProgress = false
        presented = false
        // A presented sheet owns the suspension through its dismissal animation.
        // Its onDismiss callback releases the lease; only an unpresented request
        // can be safely released synchronously here.
        if !hadPresentedSheet { pencilLease.release() }
    }
}

private struct BloomEventEditController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let store: EKEventStore
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model, store: store) }
    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let event = EKEvent(eventStore: store)
        event.title = node.string("title")
        event.notes = node.string("notes")
        event.location = node.string("location")
        event.startDate = Date(timeIntervalSince1970: node.number("startDate") / 1000)
        event.endDate = Date(timeIntervalSince1970: node.number("endDate") / 1000)
        event.isAllDay = node.bool("isAllDay")
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: EKEventEditViewController, coordinator: Coordinator
    ) { coordinator.finish = nil }
    final class Coordinator: NSObject, EKEventEditViewDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        let store: EKEventStore
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel, store: EKEventStore) {
            self.node = node
            self.model = model
            self.store = store
        }
        func eventEditViewController(
            _ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction
        ) {
            let status: String
            switch action {
            case .saved: status = "saved"
            case .deleted: status = "deleted"
            case .canceled: status = "cancelled"
            @unknown default: status = "unknown"
            }
            let identifier = controller.event?.eventIdentifier
            node.emit(model, "result", [
                "status": status,
                "eventIdentifier": identifier as Any? ?? NSNull(),
            ])
            finish?()
            finish = nil
        }
    }
}

private struct BloomPlatformEventViewer: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var eventStore = BloomEventStoreHolder()
    @StateObject private var dismissTracker = BloomPlatformDismissTracker()
    @State private var requestInProgress = false
    @State private var wantsPresentation = false
    @State private var presentationGeneration = 0
    @State private var event: EKEvent?
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            dismissTracker.emit(node: node, model: model)
            event = nil
        }) {
            if let event {
                BloomEventViewController(
                    event: event, node: node, model: model, isPresented: $presented)
                    .ignoresSafeArea()
            } else {
                Color.clear
            }
        }
        .onAppear { setPresented(node.bool("presented")) }
        .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
        .onDisappear { invalidatePendingPresentation() }
    }
    private var child: AnyView {
        AnyView(BloomTreeNodeView(
            node: node.slots["content"] ?? BloomTreeNode([:]), model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else {
            invalidatePendingPresentation()
            return
        }
        guard !wantsPresentation else { return }
        dismissTracker.reset()
        pencilLease.acquire(model: model)
        wantsPresentation = true
        requestInProgress = true
        presentationGeneration += 1
        let generation = presentationGeneration
        eventStore.authorizeForEventReading { result in
            guard wantsPresentation, generation == presentationGeneration else { return }
            requestInProgress = false
            switch result {
            case .success:
                guard let found = eventStore.store.event(
                    withIdentifier: node.string("eventIdentifier")) else {
                    platformError(
                        node, model, "event_not_found",
                        BloomCalendarError.eventNotFound.localizedDescription)
                    wantsPresentation = false
                    pencilLease.release()
                    dismissTracker.emit(node: node, model: model)
                    return
                }
                event = found
                presented = true
            case .failure(let error):
                let calendarError = error as? BloomCalendarError
                platformError(
                    node, model, calendarError?.code ?? "calendar_access_failed",
                    error.localizedDescription)
                wantsPresentation = false
                pencilLease.release()
                dismissTracker.emit(node: node, model: model)
            }
        }
    }

    private func invalidatePendingPresentation() {
        let hadPresentedSheet = presented
        presentationGeneration += 1
        wantsPresentation = false
        requestInProgress = false
        presented = false
        event = nil
        if !hadPresentedSheet { pencilLease.release() }
    }
}

private struct BloomEventViewController: UIViewControllerRepresentable {
    let event: EKEvent
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> EKEventViewController {
        let controller = EKEventViewController()
        controller.event = event
        controller.delegate = context.coordinator
        controller.allowsEditing = false
        controller.allowsCalendarPreview = true
        return controller
    }
    func updateUIViewController(_ controller: EKEventViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finish = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: EKEventViewController, coordinator: Coordinator
    ) { coordinator.finish = nil }
    final class Coordinator: NSObject, EKEventViewDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finish: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func eventViewController(
            _ controller: EKEventViewController, didCompleteWith action: EKEventViewAction
        ) {
            finish?()
            finish = nil
        }
    }
}
