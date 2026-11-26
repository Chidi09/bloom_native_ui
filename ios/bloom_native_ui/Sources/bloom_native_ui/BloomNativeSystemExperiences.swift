import ActivityKit
import CoreFoundation
import Flutter
import Foundation
import UIKit
import UserNotifications
import WidgetKit

/// Register `dev.bloom.native_ui/system` and its event stream from the plugin.
/// The root plugin should call this once during `register(with:)`.
public func registerBloomNativeSystemExperiences(with registrar: FlutterPluginRegistrar) {
    let methodChannel = FlutterMethodChannel(
        name: "dev.bloom.native_ui/system",
        binaryMessenger: registrar.messenger()
    )
    let eventChannel = FlutterEventChannel(
        name: "dev.bloom.native_ui/system/events",
        binaryMessenger: registrar.messenger()
    )
    let service = BloomNativeSystemExperienceService()
    registrar.addMethodCallDelegate(service, channel: methodChannel)
    registrar.addApplicationDelegate(service)
    eventChannel.setStreamHandler(service)
}

/// Multiplexes the process-wide UserNotifications delegate across the plugin's
/// per-engine services while preserving the host app's delegate.
private final class BloomNativeNotificationDelegateHub: NSObject, UNUserNotificationCenterDelegate {
    static let shared = BloomNativeNotificationDelegateHub()

    private final class Listener {
        weak var service: BloomNativeSystemExperienceService?
        var presentationOptions: UNNotificationPresentationOptions

        init(service: BloomNativeSystemExperienceService, presentationOptions: UNNotificationPresentationOptions) {
            self.service = service
            self.presentationOptions = presentationOptions
        }
    }

    private struct Snapshot {
        let services: [BloomNativeSystemExperienceService]
        let externalDelegate: UNUserNotificationCenterDelegate?
        let presentationOptions: UNNotificationPresentationOptions
    }

    private let center = UNUserNotificationCenter.current()
    private let lock = NSRecursiveLock()
    private var listeners: [ObjectIdentifier: Listener] = [:]
    // UNUserNotificationCenter.delegate is weak. Hold the host's delegate
    // strongly for as long as the hub is installed so it can be restored.
    private var externalDelegate: UNUserNotificationCenterDelegate?

    func addListener(
        _ service: BloomNativeSystemExperienceService,
        presentationOptions: UNNotificationPresentationOptions
    ) {
        lock.lock()
        pruneListeners()
        if center.delegate !== self {
            // If the host changed its delegate while Bloom listeners were
            // active, adopt the current delegate as the external delegate.
            // If all weak listeners disappeared without an explicit cancel
            // while the hub remains installed, preserve its saved delegate.
            externalDelegate = center.delegate
        }
        listeners[ObjectIdentifier(service)] = Listener(
            service: service,
            presentationOptions: presentationOptions
        )
        center.delegate = self
        lock.unlock()
    }

    func updatePresentationOptions(
        for service: BloomNativeSystemExperienceService,
        options: UNNotificationPresentationOptions
    ) {
        lock.lock()
        pruneListeners()
        listeners[ObjectIdentifier(service)]?.presentationOptions = options
        lock.unlock()
    }

    func removeListener(_ service: BloomNativeSystemExperienceService) {
        lock.lock()
        listeners.removeValue(forKey: ObjectIdentifier(service))
        pruneListeners()
        if listeners.isEmpty {
            if center.delegate === self {
                center.delegate = externalDelegate
            }
            externalDelegate = nil
        }
        lock.unlock()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let state = snapshot()
        state.services.forEach { $0.receiveNotification(notification) }
        let once = BloomNativeNotificationCompletion(completionHandler)
        if let delegate = state.externalDelegate,
            delegate.responds(
                to: #selector(
                    UNUserNotificationCenterDelegate.userNotificationCenter(
                        _:willPresent:withCompletionHandler:)))
        {
            delegate.userNotificationCenter?(center, willPresent: notification) { options in
                once.call(options.union(state.presentationOptions))
            }
        } else {
            once.call(state.presentationOptions)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let state = snapshot()
        state.services.forEach { $0.receiveNotificationResponse(response) }
        let once = BloomNativeNotificationCompletion<Void> { _ in completionHandler() }
        if let delegate = state.externalDelegate,
            delegate.responds(
                to: #selector(
                    UNUserNotificationCenterDelegate.userNotificationCenter(
                        _:didReceive:withCompletionHandler:)))
        {
            delegate.userNotificationCenter?(
                center, didReceive: response, withCompletionHandler: { once.call(()) })
        } else {
            once.call(())
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        openSettingsFor notification: UNNotification?
    ) {
        let delegate = snapshot().externalDelegate
        guard let delegate,
            delegate.responds(
                to: #selector(
                    UNUserNotificationCenterDelegate.userNotificationCenter(_:openSettingsFor:)))
        else {
            return
        }
        delegate.userNotificationCenter?(center, openSettingsFor: notification)
    }

    private func snapshot() -> Snapshot {
        lock.lock()
        defer { lock.unlock() }
        pruneListeners()
        let services = listeners.values.compactMap(\.service)
        let options = listeners.values.reduce(into: UNNotificationPresentationOptions()) {
            $0.formUnion($1.presentationOptions)
        }
        return Snapshot(
            services: services,
            externalDelegate: externalDelegate,
            presentationOptions: options
        )
    }

    private func pruneListeners() {
        listeners = listeners.filter { $0.value.service != nil }
    }
}

private final class BloomNativeNotificationCompletion<Value> {
    private let lock = NSLock()
    private var completed = false
    private let completion: (Value) -> Void

    init(_ completion: @escaping (Value) -> Void) {
        self.completion = completion
    }

    func call(_ value: Value) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        lock.unlock()
        completion(value)
    }
}

private final class BloomNativeSystemExperienceService: NSObject, FlutterPlugin,
    FlutterStreamHandler, FlutterApplicationLifeCycleDelegate
{
    private let notificationCenter = UNUserNotificationCenter.current()
    private var eventSink: FlutterEventSink?
    private var queuedEvents: [[String: Any]] = []
    private var activityTasks: [String: Task<Void, Never>] = [:]
    private var activityPushTokenTasks: [String: Task<Void, Never>] = [:]
    private var pushToStartTokenTask: Task<Void, Never>?
    private var foregroundPresentationOptions: UNNotificationPresentationOptions = []

    deinit {
        BloomNativeNotificationDelegateHub.shared.removeListener(self)
    }

    static func register(with registrar: FlutterPluginRegistrar) {
        registerBloomNativeSystemExperiences(with: registrar)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "notification.requestAuthorization":
            requestNotificationAuthorization(arguments, result)
        case "notification.settings": readNotificationSettings(result)
        case "notification.categories": registerNotificationCategories(arguments, result)
        case "notification.foregroundPresentation":
            setForegroundPresentationOptions(arguments, result)
        case "notification.schedule": scheduleNotification(arguments, result)
        case "notification.pending": readPendingNotifications(result)
        case "notification.delivered": readDeliveredNotifications(result)
        case "notification.cancel":
            guard let identifier = nonEmptyString(arguments["identifier"]) else {
                return badArguments("identifier is required", result)
            }
            notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
            result(nil)
        case "notification.cancelAll":
            notificationCenter.removeAllPendingNotificationRequests()
            result(nil)
        case "notification.removeDelivered":
            guard let identifiers = arguments["identifiers"] as? [String] else {
                return badArguments("identifiers must be a list of strings", result)
            }
            notificationCenter.removeDeliveredNotifications(withIdentifiers: identifiers)
            result(nil)
        case "notification.removeAllDelivered":
            notificationCenter.removeAllDeliveredNotifications()
            result(nil)
        case "notification.apns.register":
            UIApplication.shared.registerForRemoteNotifications()
            result(nil)
        case "notification.apns.unregister":
            UIApplication.shared.unregisterForRemoteNotifications()
            result(nil)
        case "appGroup.validate":
            guard let identifier = nonEmptyString(arguments["appGroupIdentifier"]) else {
                return badArguments("appGroupIdentifier is required", result)
            }
            result(appGroupContainer(identifier) != nil)
        case "widget.update": updateWidget(arguments, result)
        case "widget.reload": reloadWidget(arguments, result)
        case "widget.state.readBoolean": widgetBoolean(arguments, update: false, result)
        case "widget.state.updateBoolean": widgetBoolean(arguments, update: true, result)
        case "control.reload": reloadControls(result)
        case "control.read": controlValue(arguments, update: false, result)
        case "control.update": controlValue(arguments, update: true, result)
        case "activity.start": startActivity(arguments, result)
        case "activity.update": updateActivity(arguments, result)
        case "activity.end": endActivity(arguments, result)
        case "activity.list": listActivities(result)
        case "activity.pushToStartTokenUpdates.start": startPushToStartTokenUpdates(result)
        case "activity.pushToStartTokenUpdates.stop":
            pushToStartTokenTask?.cancel()
            pushToStartTokenTask = nil
            result(nil)
        default: result(FlutterMethodNotImplemented)
        }
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
        -> FlutterError?
    {
        eventSink = events
        BloomNativeNotificationDelegateHub.shared.addListener(
            self,
            presentationOptions: foregroundPresentationOptions
        )
        if #available(iOS 16.1, *) {
            Activity<BloomNativeActivityAttributes>.activities.forEach(watchActivity)
        }
        let queued = queuedEvents
        queuedEvents.removeAll(keepingCapacity: true)
        queued.forEach(events)
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        BloomNativeNotificationDelegateHub.shared.removeListener(self)
        return nil
    }

    private func requestNotificationAuthorization(
        _ args: [String: Any], _ result: @escaping FlutterResult
    ) {
        var options: UNAuthorizationOptions = []
        if args["alerts"] as? Bool ?? true { options.insert(.alert) }
        if args["badges"] as? Bool ?? false { options.insert(.badge) }
        if args["sounds"] as? Bool ?? true { options.insert(.sound) }
        if args["provisional"] as? Bool ?? false { options.insert(.provisional) }
        notificationCenter.requestAuthorization(options: options) { granted, error in
            DispatchQueue.main.async {
                if let error {
                    result(
                        self.flutterError(
                            "notification_authorization_failed", error.localizedDescription))
                } else {
                    result(granted)
                }
            }
        }
    }

    private func registerNotificationCategories(
        _ args: [String: Any], _ result: @escaping FlutterResult
    ) {
        guard let rawCategories = args["categories"] as? [[String: Any]] else {
            return badArguments("categories must be a list of notification categories", result)
        }
        do {
            let categories = try rawCategories.map(makeNotificationCategory)
            let identifiers = categories.map(\.identifier)
            guard Set(identifiers).count == identifiers.count else {
                return badArguments("category identifiers must be unique", result)
            }
            notificationCenter.getNotificationCategories { [weak self] existing in
                guard let self else { return }
                let replaced = Set(identifiers)
                let merged = existing.filter { !replaced.contains($0.identifier) }.union(categories)
                self.notificationCenter.setNotificationCategories(merged)
                DispatchQueue.main.async { result(nil) }
            }
        } catch {
            badArguments(error.localizedDescription, result)
        }
    }

    private func makeNotificationCategory(_ value: [String: Any]) throws -> UNNotificationCategory {
        guard let identifier = nonEmptyString(value["identifier"]),
            let rawActions = value["actions"] as? [[String: Any]]
        else {
            throw notificationError("Each category requires an identifier and an actions list.")
        }
        var actionIDs = Set<String>()
        let actions = try rawActions.map { raw -> UNNotificationAction in
            guard let actionID = nonEmptyString(raw["identifier"]),
                let title = nonEmptyString(raw["title"]),
                let style = raw["style"] as? String
            else {
                throw notificationError("Each action requires an identifier, title, and style.")
            }
            guard actionIDs.insert(actionID).inserted else {
                throw notificationError("Action identifiers must be unique within a category.")
            }
            var options: UNNotificationActionOptions = []
            switch style {
            case "normal": break
            case "destructive": options.insert(.destructive)
            case "foreground": options.insert(.foreground)
            case "authenticationRequired": options.insert(.authenticationRequired)
            default: throw notificationError("Unsupported notification action style: \(style).")
            }
            if let buttonTitle = raw["textInputButtonTitle"] as? String,
                let placeholder = raw["textInputPlaceholder"] as? String
            {
                return UNTextInputNotificationAction(
                    identifier: actionID,
                    title: title,
                    options: options,
                    textInputButtonTitle: buttonTitle,
                    textInputPlaceholder: placeholder
                )
            }
            if raw["textInputButtonTitle"] != nil || raw["textInputPlaceholder"] != nil {
                throw notificationError(
                    "Text input actions require both button title and placeholder.")
            }
            return UNNotificationAction(identifier: actionID, title: title, options: options)
        }
        let intentIdentifiers = value["intentIdentifiers"] as? [String] ?? []
        var options: UNNotificationCategoryOptions = []
        if value["customDismissAction"] as? Bool == true { options.insert(.customDismissAction) }
        if value["allowInCarPlay"] as? Bool == true { options.insert(.allowInCarPlay) }
        return UNNotificationCategory(
            identifier: identifier,
            actions: actions,
            intentIdentifiers: intentIdentifiers,
            options: options
        )
    }

    private func setForegroundPresentationOptions(
        _ args: [String: Any], _ result: @escaping FlutterResult
    ) {
        var options: UNNotificationPresentationOptions = []
        if args["banner"] as? Bool == true { options.insert(.banner) }
        if args["list"] as? Bool == true { options.insert(.list) }
        if args["sound"] as? Bool == true { options.insert(.sound) }
        if args["badge"] as? Bool == true { options.insert(.badge) }
        foregroundPresentationOptions = options
        BloomNativeNotificationDelegateHub.shared.updatePresentationOptions(for: self, options: options)
        result(nil)
    }

    private func readNotificationSettings(_ result: @escaping FlutterResult) {
        notificationCenter.getNotificationSettings { settings in
            result([
                "authorization": Self.authorizationName(settings.authorizationStatus),
                "alertsEnabled": settings.alertSetting == .enabled,
                "badgesEnabled": settings.badgeSetting == .enabled,
                "soundsEnabled": settings.soundSetting == .enabled,
            ])
        }
    }

    private func scheduleNotification(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard let identifier = nonEmptyString(args["identifier"]),
            let fireDateMillis = (args["fireDate"] as? NSNumber)?.doubleValue,
            fireDateMillis.isFinite
        else { return badArguments("identifier and a finite fireDate are required", result) }
        let fireDate = Date(timeIntervalSince1970: fireDateMillis / 1000)
        let delay = fireDate.timeIntervalSinceNow
        guard delay >= 1 else {
            return badArguments("fireDate must be at least one second in the future", result)
        }
        notificationCenter.getNotificationSettings { settings in
            guard Self.notificationsAllowed(settings.authorizationStatus) else {
                result(
                    self.flutterError(
                        "notifications_not_authorized",
                        "Request and receive notification authorization before scheduling local notifications."
                    ))
                return
            }
            let content = UNMutableNotificationContent()
            content.title = args["title"] as? String ?? ""
            content.subtitle = args["subtitle"] as? String ?? ""
            content.body = args["body"] as? String ?? ""
            if args["playSound"] as? Bool ?? true { content.sound = .default }
            if let badge = args["badge"] as? Int, badge >= 0 {
                content.badge = NSNumber(value: badge)
            }
            if let category = args["categoryIdentifier"] as? String {
                content.categoryIdentifier = category
            }
            if let thread = args["threadIdentifier"] as? String {
                content.threadIdentifier = thread
            }
            if let userInfo = args["userInfo"] as? [String: Any],
                JSONSerialization.isValidJSONObject(userInfo)
            {
                content.userInfo = userInfo
            } else if args["userInfo"] != nil {
                result(
                    self.flutterError(
                        "bad_arguments",
                        "userInfo must contain JSON-compatible values with string keys."))
                return
            }
            if let level = args["interruptionLevel"] as? String {
                switch level {
                case "passive": content.interruptionLevel = .passive
                case "active": content.interruptionLevel = .active
                case "timeSensitive": content.interruptionLevel = .timeSensitive
                case "critical": content.interruptionLevel = .critical
                default:
                    result(
                        self.flutterError(
                            "bad_arguments", "Unsupported interruption level: \(level)."))
                    return
                }
            }
            if let relevance = (args["relevanceScore"] as? NSNumber)?.doubleValue {
                guard relevance.isFinite, (0...1).contains(relevance) else {
                    result(
                        self.flutterError(
                            "bad_arguments", "relevanceScore must be finite and between 0 and 1."))
                    return
                }
                content.relevanceScore = relevance
            }
            let attachmentValues = args["attachments"] as? [[String: Any]] ?? []
            let staging = FileManager.default.temporaryDirectory
                .appendingPathComponent("bloom-notification-" + UUID().uuidString, isDirectory: true)
            do {
                if !attachmentValues.isEmpty {
                    try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
                }
                content.attachments = try attachmentValues.map {
                    try self.makeNotificationAttachment($0, staging: staging)
                }
            } catch {
                try? FileManager.default.removeItem(at: staging)
                result(
                    self.flutterError("notification_attachment_failed", error.localizedDescription))
                return
            }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let request = UNNotificationRequest(
                identifier: identifier, content: content, trigger: trigger)
            self.notificationCenter.add(request) { error in
                // UserNotifications may move attachments into its data store.
                // Only our staging copies are ever handed to that API.
                try? FileManager.default.removeItem(at: staging)
                if let error {
                    result(
                        self.flutterError(
                            "notification_schedule_failed", error.localizedDescription))
                } else {
                    result(identifier)
                }
            }
        }
    }

    private func readPendingNotifications(_ result: @escaping FlutterResult) {
        notificationCenter.getPendingNotificationRequests { requests in
            result(requests.map { self.notificationSummary($0) })
        }
    }

    private func readDeliveredNotifications(_ result: @escaping FlutterResult) {
        notificationCenter.getDeliveredNotifications { notifications in
            result(notifications.map { self.notificationSummary($0.request) })
        }
    }

    private func notificationSummary(_ request: UNNotificationRequest) -> [String: Any] {
        let content = request.content
        let trigger = request.trigger as? UNTimeIntervalNotificationTrigger
        let next = trigger?.nextTriggerDate().map { $0.timeIntervalSince1970 * 1000 }
        let userInfo = content.userInfo as? [String: Any] ?? [:]
        let attachments = content.attachments.map { attachment in
            [
                "identifier": attachment.identifier, "url": attachment.url.absoluteString,
                "type": attachment.type,
            ]
        }
        return [
            "identifier": request.identifier,
            "title": content.title,
            "subtitle": content.subtitle,
            "body": content.body,
            "userInfo": JSONSerialization.isValidJSONObject(userInfo) ? userInfo : [:],
            "categoryIdentifier": content.categoryIdentifier,
            "threadIdentifier": content.threadIdentifier,
            "interruptionLevel": Self.interruptionLevelName(content.interruptionLevel),
            "relevanceScore": content.relevanceScore,
            "attachments": attachments,
            "nextFireDate": next as Any? ?? NSNull(),
        ]
    }

    private func makeNotificationAttachment(_ value: [String: Any], staging: URL) throws
        -> UNNotificationAttachment
    {
        guard let rawURL = value["url"] as? String,
            let url = URL(string: rawURL), url.isFileURL,
            url.host == nil || url.host?.isEmpty == true, url.path.hasPrefix("/"),
            FileManager.default.fileExists(atPath: url.path)
        else {
            throw notificationError("Each attachment must be an existing absolute local file URL.")
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw notificationError("Notification attachments must be regular files.")
        }
        let identifier = value["identifier"] as? String ?? url.lastPathComponent
        var copy = staging.appendingPathComponent(UUID().uuidString)
        if !url.pathExtension.isEmpty { copy.appendPathExtension(url.pathExtension) }
        try FileManager.default.copyItem(at: url, to: copy)
        return try UNNotificationAttachment(identifier: identifier, url: copy, options: nil)
    }

    private func updateWidget(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard let group = nonEmptyString(args["appGroupIdentifier"]),
            let kind = nonEmptyString(args["kind"]),
            let snapshot = args["snapshot"] as? [String: Any]
        else { return badArguments("appGroupIdentifier, kind, and snapshot are required", result) }
        guard let container = appGroupContainer(group),
            let defaults = UserDefaults(suiteName: group)
        else {
            return result(
                flutterError(
                    "invalid_app_group",
                    "App Group \(group) is unavailable. Add the same App Groups entitlement to the host app and extension targets."
                ))
        }
        guard JSONSerialization.isValidJSONObject(snapshot),
            let data = try? JSONSerialization.data(withJSONObject: snapshot)
        else {
            return badArguments("snapshot must contain JSON-compatible values", result)
        }
        guard data.count <= 1_000_000 else {
            return badArguments("Widget snapshot exceeds the 1 MB storage limit", result)
        }
        // Access the resolved container as well as the suite to reject missing entitlements.
        guard FileManager.default.fileExists(atPath: container.path) else {
            return result(
                flutterError(
                    "invalid_app_group", "The App Group container is unavailable to this app."))
        }
        defaults.set(data, forKey: BloomNativeWidgetSnapshotStore.key(for: kind))
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
        result(nil)
    }

    private func reloadWidget(_ args: [String: Any], _ result: @escaping FlutterResult) {
        if let kind = args["kind"] as? String, !kind.isEmpty {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        } else {
            WidgetCenter.shared.reloadAllTimelines()
        }
        result(nil)
    }

    private func widgetBoolean(
        _ args: [String: Any], update: Bool, _ result: @escaping FlutterResult
    ) {
        guard let group = nonEmptyString(args["appGroupIdentifier"]),
            let key = nonEmptyString(args["key"]), key.count <= 256
        else { return badArguments("appGroupIdentifier and a key of up to 256 characters are required", result) }
        guard appGroupContainer(group) != nil, let defaults = UserDefaults(suiteName: group) else {
            return result(flutterError("invalid_app_group", "The shared App Group is unavailable."))
        }
        if update {
            guard let value = args["value"] as? Bool else {
                return badArguments("value must be a boolean", result)
            }
            defaults.set(value, forKey: key)
            WidgetCenter.shared.reloadAllTimelines()
            if #available(iOS 18.0, *) { ControlCenter.shared.reloadAllControls() }
            result(nil)
        } else {
            result(defaults.bool(forKey: key))
        }
    }

    private func controlValue(
        _ args: [String: Any], update: Bool, _ result: @escaping FlutterResult
    ) {
        guard #available(iOS 18.0, *) else {
            return result(flutterError("unsupported_os", "Control Widgets require iOS 18 or later."))
        }
        guard let group = nonEmptyString(args["appGroupIdentifier"]),
            let key = nonEmptyString(args["key"])
        else { return badArguments("appGroupIdentifier and key are required", result) }
        guard appGroupContainer(group) != nil, let defaults = UserDefaults(suiteName: group) else {
            return result(flutterError("invalid_app_group", "The shared App Group is unavailable."))
        }
        if update {
            guard let value = args["value"] as? Bool else {
                return badArguments("value must be a boolean", result)
            }
            defaults.set(value, forKey: key)
            ControlCenter.shared.reloadAllControls()
            result(nil)
        } else {
            result(defaults.bool(forKey: key))
        }
    }

    private func reloadControls(_ result: @escaping FlutterResult) {
        guard #available(iOS 18.0, *) else {
            return result(
                flutterError(
                    "unsupported_os", "Control Center controls can be reloaded on iOS 18 and later."
                ))
        }
        ControlCenter.shared.reloadAllControls()
        result(nil)
    }

    private func startActivity(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else {
            return result(
                flutterError("unsupported_os", "Live Activities require iOS 16.1 or later."))
        }
        guard let identifier = nonEmptyString(args["identifier"]),
            let snapshot = args["snapshot"] as? [String: Any],
            let payload = try? JSONSerialization.data(withJSONObject: snapshot)
        else {
            return badArguments("identifier and a JSON-compatible snapshot are required", result)
        }
        guard let options = activityOptions(args, result: result) else { return }
        if args["requestPushToken"] != nil && !(args["requestPushToken"] is Bool) {
            return badArguments("requestPushToken must be a boolean", result)
        }
        let requestPushToken = args["requestPushToken"] as? Bool ?? false
        if #unavailable(iOS 16.2),
            options.staleDate != nil || options.relevanceScore != 0
        {
            return result(
                flutterError(
                    "unsupported_os",
                    "Live Activity stale dates and relevance scores require iOS 16.2 or later."))
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return result(
                flutterError(
                    "activities_disabled", "Live Activities are disabled for this app or device."))
        }
        guard activityPayloadFits(payload) else {
            return badArguments(
                "Encoded Live Activity content state exceeds ActivityKit's 4 KB limit", result)
        }
        do {
            let attributes = BloomNativeActivityAttributes(identifier: identifier)
            let state = BloomNativeActivityAttributes.ContentState(payload: payload)
            let activity: Activity<BloomNativeActivityAttributes>
            if #available(iOS 16.2, *) {
                activity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(
                        state: state,
                        staleDate: options.staleDate,
                        relevanceScore: options.relevanceScore),
                    pushType: requestPushToken ? .token : nil
                )
            } else {
                activity = try Activity.request(
                    attributes: attributes,
                    contentState: state,
                    pushType: requestPushToken ? .token : nil)
            }
            emit("activity.started", ["id": activity.id, "identifier": identifier])
            watchActivity(activity)
            result(activity.id)
        } catch {
            result(flutterError("activity_start_failed", error.localizedDescription))
        }
    }

    private func updateActivity(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else {
            return result(
                flutterError("unsupported_os", "Live Activities require iOS 16.1 or later."))
        }
        guard let id = nonEmptyString(args["id"]),
            let snapshot = args["snapshot"] as? [String: Any],
            let payload = try? JSONSerialization.data(withJSONObject: snapshot)
        else { return badArguments("id and a JSON-compatible snapshot are required", result) }
        guard let options = activityOptions(args, result: result) else { return }
        if #unavailable(iOS 16.2),
            options.staleDate != nil || options.relevanceScore != 0
        {
            return result(
                flutterError(
                    "unsupported_os",
                    "Live Activity stale dates and relevance scores require iOS 16.2 or later."))
        }
        guard activityPayloadFits(payload) else {
            return badArguments(
                "Encoded Live Activity content state exceeds ActivityKit's 4 KB limit", result)
        }
        guard
            let activity = Activity<BloomNativeActivityAttributes>.activities.first(where: {
                $0.id == id
            })
        else {
            return result(
                flutterError("activity_not_found", "No active Bloom Live Activity has id \(id)."))
        }
        Task {
            let state = BloomNativeActivityAttributes.ContentState(payload: payload)
            if #available(iOS 16.2, *) {
                await activity.update(
                    ActivityContent(
                        state: state,
                        staleDate: options.staleDate,
                        relevanceScore: options.relevanceScore))
            } else {
                await activity.update(using: state)
            }
            self.emit("activity.updated", ["id": id])
            result(nil)
        }
    }

    private func endActivity(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else {
            return result(
                flutterError("unsupported_os", "Live Activities require iOS 16.1 or later."))
        }
        guard let id = nonEmptyString(args["id"]) else {
            return badArguments("id is required", result)
        }
        guard let dismissalPolicy = activityDismissalPolicy(args, result: result) else { return }
        guard
            let activity = Activity<BloomNativeActivityAttributes>.activities.first(where: {
                $0.id == id
            })
        else {
            return result(
                flutterError("activity_not_found", "No active Bloom Live Activity has id \(id)."))
        }
        let payload: Data?
        if let snapshot = args["snapshot"] as? [String: Any] {
            guard let data = try? JSONSerialization.data(withJSONObject: snapshot),
                activityPayloadFits(data)
            else {
                return badArguments(
                    "final snapshot must be JSON-compatible and at most 4 KB", result)
            }
            payload = data
        } else {
            payload = nil
        }
        Task {
            let finalState = payload.map(BloomNativeActivityAttributes.ContentState.init(payload:))
            if #available(iOS 16.2, *) {
                let content = finalState.map { ActivityContent(state: $0, staleDate: nil) }
                await activity.end(content, dismissalPolicy: dismissalPolicy)
            } else {
                await activity.end(using: finalState, dismissalPolicy: dismissalPolicy)
            }
            self.activityTasks.removeValue(forKey: id)?.cancel()
            self.activityPushTokenTasks.removeValue(forKey: id)?.cancel()
            self.emit("activity.ended", ["id": id])
            result(nil)
        }
    }

    private func listActivities(_ result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else {
            return result(
                flutterError("unsupported_os", "Live Activities require iOS 16.1 or later."))
        }
        result(
            Activity<BloomNativeActivityAttributes>.activities.map { activity in
                let data: Data
                if #available(iOS 16.2, *) {
                    data = activity.content.state.payload
                } else {
                    data = activity.contentState.payload
                }
                let snapshot =
                    (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
                return [
                    "id": activity.id,
                    "identifier": activity.attributes.identifier,
                    "state": Self.activityStateName(activity.activityState),
                    "snapshot": snapshot,
                ] as [String: Any]
            })
    }

    @available(iOS 16.1, *)
    private func watchActivity(_ activity: Activity<BloomNativeActivityAttributes>) {
        activityTasks[activity.id]?.cancel()
        activityPushTokenTasks[activity.id]?.cancel()
        if let token = activity.pushToken {
            emitActivityPushToken(token, for: activity)
        }
        var lastToken = activity.pushToken
        activityPushTokenTasks[activity.id] = Task { [weak self] in
            for await token in activity.pushTokenUpdates {
                guard let self else { return }
                guard token != lastToken else { continue }
                lastToken = token
                self.emitActivityPushToken(token, for: activity)
            }
        }
        activityTasks[activity.id] = Task { [weak self] in
            for await state in activity.activityStateUpdates {
                guard let self else { return }
                self.emit(
                    "activity.state",
                    [
                        "id": activity.id,
                        "identifier": activity.attributes.identifier,
                        "state": Self.activityStateName(state),
                    ])
                if state == .ended || state == .dismissed {
                    self.activityTasks.removeValue(forKey: activity.id)
                    self.activityPushTokenTasks.removeValue(forKey: activity.id)?.cancel()
                    return
                }
            }
        }
    }

    @available(iOS 16.1, *)
    private func emitActivityPushToken(
        _ token: Data,
        for activity: Activity<BloomNativeActivityAttributes>
    ) {
        emit(
            "activity.pushToken",
            [
                "id": activity.id,
                "identifier": activity.attributes.identifier,
                "token": token.map { String(format: "%02x", $0) }.joined(),
            ])
    }

    private func startPushToStartTokenUpdates(_ result: @escaping FlutterResult) {
        guard #available(iOS 17.2, *) else {
            return result(
                flutterError(
                    "unsupported_os", "ActivityKit push-to-start tokens require iOS 17.2 or later.")
            )
        }
        if pushToStartTokenTask != nil { return result(nil) }
        if let token = Activity<BloomNativeActivityAttributes>.pushToStartToken {
            emitPushToStartToken(token)
        }
        pushToStartTokenTask = Task { [weak self] in
            var lastToken = Activity<BloomNativeActivityAttributes>.pushToStartToken
            for await token in Activity<BloomNativeActivityAttributes>.pushToStartTokenUpdates {
                guard let self else { return }
                guard token != lastToken else { continue }
                lastToken = token
                self.emitPushToStartToken(token)
            }
        }
        result(nil)
    }

    @available(iOS 17.2, *)
    private func emitPushToStartToken(_ token: Data) {
        emit(
            "activity.pushToStartToken",
            [
                "token": token.map { String(format: "%02x", $0) }.joined()
            ])
    }

    private func activityOptions(
        _ args: [String: Any],
        result: @escaping FlutterResult
    ) -> (staleDate: Date?, relevanceScore: Double)? {
        var staleDate: Date?
        if let raw = args["staleDate"] {
            guard let milliseconds = finiteNumber(raw) else {
                badArguments("staleDate must be a finite Unix time in milliseconds", result)
                return nil
            }
            staleDate = Date(timeIntervalSince1970: milliseconds / 1_000)
        }
        let relevanceScore: Double
        if let raw = args["relevanceScore"] {
            guard let score = finiteNumber(raw) else {
                badArguments("relevanceScore must be a finite number", result)
                return nil
            }
            relevanceScore = score
        } else {
            relevanceScore = 0
        }
        return (staleDate, relevanceScore)
    }

    @available(iOS 16.1, *)
    private func activityDismissalPolicy(
        _ args: [String: Any],
        result: @escaping FlutterResult
    ) -> ActivityUIDismissalPolicy? {
        let name = args["dismissalPolicy"] as? String ?? "defaultPolicy"
        switch name {
        case "defaultPolicy":
            guard args["dismissalDate"] == nil else {
                badArguments("dismissalDate is only valid with afterDate", result)
                return nil
            }
            return .default
        case "immediate":
            guard args["dismissalDate"] == nil else {
                badArguments("dismissalDate is only valid with afterDate", result)
                return nil
            }
            return .immediate
        case "afterDate":
            guard let milliseconds = args["dismissalDate"].flatMap(finiteNumber) else {
                badArguments("afterDate dismissal requires a finite dismissalDate", result)
                return nil
            }
            return .after(Date(timeIntervalSince1970: milliseconds / 1_000))
        default:
            badArguments("dismissalPolicy must be defaultPolicy, immediate, or afterDate", result)
            return nil
        }
    }

    private func finiteNumber(_ value: Any) -> Double? {
        guard let number = value as? NSNumber,
            CFGetTypeID(number) != CFBooleanGetTypeID()
        else { return nil }
        let result = number.doubleValue
        return result.isFinite ? result : nil
    }

    fileprivate func receiveNotification(_ notification: UNNotification) {
        emit("notification.received", notificationSummary(notification.request))
    }

    fileprivate func receiveNotificationResponse(_ response: UNNotificationResponse) {
        let content = response.notification.request.content
        emit(
            "notification.opened",
            [
                "identifier": response.notification.request.identifier,
                "actionIdentifier": response.actionIdentifier,
                "title": content.title,
                "subtitle": content.subtitle,
                "body": content.body,
                "categoryIdentifier": content.categoryIdentifier,
                "threadIdentifier": content.threadIdentifier,
                "userInfo": JSONSerialization.isValidJSONObject(
                    content.userInfo as? [String: Any] ?? [:])
                    ? (content.userInfo as? [String: Any] ?? [:]) : [:],
                "textInput": (response as? UNTextInputNotificationResponse)?.userText as Any?
                    ?? NSNull(),
            ])
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        emit("notification.apnsToken", ["token": token])
    }

    func application(
        _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        let value = error as NSError
        emit(
            "notification.apnsRegistrationFailed",
            [
                "domain": value.domain,
                "code": value.code,
                "message": value.localizedDescription,
            ])
    }

    private func emit(_ type: String, _ payload: [String: Any]) {
        DispatchQueue.main.async {
            let event: [String: Any] = ["type": type, "payload": payload]
            if let eventSink = self.eventSink {
                eventSink(event)
            } else {
                self.queuedEvents.append(event)
                if self.queuedEvents.count > 32 {
                    self.queuedEvents.removeFirst(self.queuedEvents.count - 32)
                }
            }
        }
    }

    private func badArguments(_ message: String, _ result: @escaping FlutterResult) {
        result(flutterError("bad_arguments", message))
    }
    private func flutterError(_ code: String, _ message: String) -> FlutterError {
        FlutterError(code: code, message: message, details: nil)
    }
    private func notificationError(_ message: String) -> NSError {
        NSError(
            domain: "BloomNativeNotifications", code: 1,
            userInfo: [NSLocalizedDescriptionKey: message])
    }
    private func nonEmptyString(_ value: Any?) -> String? {
        guard let value = value as? String,
            !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return value
    }

    private func appGroupContainer(_ identifier: String) -> URL? {
        guard identifier.hasPrefix("group."), identifier.count > "group.".count else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    private func activityPayloadFits(_ payload: Data) -> Bool {
        guard #available(iOS 16.1, *) else { return false }
        guard
            let encodedState = try? JSONEncoder().encode(
                BloomNativeActivityAttributes.ContentState(payload: payload))
        else { return false }
        return encodedState.count <= 4_000
    }

    private static func notificationsAllowed(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    private static func authorizationName(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "notDetermined"
        case .denied: return "denied"
        case .authorized: return "authorized"
        case .provisional: return "provisional"
        case .ephemeral: return "ephemeral"
        @unknown default: return "unknown"
        }
    }

    private static func interruptionLevelName(_ level: UNNotificationInterruptionLevel) -> String {
        switch level {
        case .passive: return "passive"
        case .active: return "active"
        case .timeSensitive: return "timeSensitive"
        case .critical: return "critical"
        @unknown default: return "active"
        }
    }

    @available(iOS 16.1, *)
    private static func activityStateName(_ state: ActivityState) -> String {
        switch state {
        case .pending: return "pending"
        case .active: return "active"
        case .ended: return "ended"
        case .dismissed: return "dismissed"
        case .stale: return "stale"
        @unknown default: return "unknown"
        }
    }
}
