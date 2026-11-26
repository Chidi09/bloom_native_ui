import Flutter
import HealthKit
import HealthKitUI
import SwiftUI
import UIKit

private let bloomSceneActivityType = "dev.bloom.native_ui.scene"
private let bloomSceneIdentifierKey = "dev.bloom.native_ui.identifier"
private let bloomSceneConfigurationKey = "dev.bloom.native_ui.configuration"
private let bloomSceneStateKey = "dev.bloom.native_ui.state"

/// Register quick actions, shortcut callbacks, and scene-session methods.
/// Call from the host plugin registration path alongside the native modules.
public func registerBloomNativeApplication(with registrar: FlutterPluginRegistrar) {
    let bridge = BloomNativeApplicationBridge()
    let methodChannel = FlutterMethodChannel(
        name: "dev.bloom.native_ui/application",
        binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(bridge, channel: methodChannel)
    registrar.addApplicationDelegate(bridge)
    if #available(iOS 13.0, *) {
        registrar.addSceneDelegate(bridge)
    }
    let eventChannel = FlutterEventChannel(
        name: "dev.bloom.native_ui/application/events",
        binaryMessenger: registrar.messenger()
    )
    eventChannel.setStreamHandler(bridge)
}

private final class BloomNativeApplicationBridge: NSObject, FlutterPlugin,
    FlutterStreamHandler, FlutterApplicationLifeCycleDelegate,
    FlutterSceneLifeCycleDelegate
{
    private var eventSink: FlutterEventSink?
    private var queuedEvents: [[String: Any]] = []

    static func register(with registrar: FlutterPluginRegistrar) {
        registerBloomNativeApplication(with: registrar)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "tips.configure":
            bloomConfigureTips(call.arguments, result: result)
        case "shortcut.set":
            guard let values = call.arguments as? [[String: Any]] else {
                result(
                    FlutterError(
                        code: "invalid_arguments", message: "Expected a list of quick actions.",
                        details: nil))
                return
            }
            do {
                guard values.count <= 4 else {
                    throw BloomApplicationError(
                        code: "invalid_arguments",
                        message: "iOS supports at most four dynamic quick actions.")
                }
                let types = values.compactMap { $0["type"] as? String }
                guard types.count == values.count, Set(types).count == types.count else {
                    throw BloomApplicationError(
                        code: "invalid_arguments",
                        message: "Quick action types must be present and unique.")
                }
                UIApplication.shared.shortcutItems = try values.map(makeShortcut)
                result(nil)
            } catch let error as BloomApplicationError {
                result(FlutterError(code: error.code, message: error.message, details: nil))
            } catch {
                result(
                    FlutterError(
                        code: "invalid_arguments", message: error.localizedDescription, details: nil
                    ))
            }
        case "shortcut.clear":
            UIApplication.shared.shortcutItems = []
            result(nil)
        case "scene.activate":
            activateScene(call.arguments, result: result)
        case "scene.destroy":
            destroyScene(call.arguments, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
        -> FlutterError?
    {
        eventSink = events
        let eventsToSend = queuedEvents
        queuedEvents.removeAll()
        eventsToSend.forEach(events)
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [AnyHashable: Any] = [:]
    ) -> Bool {
        let shortcutLaunchKey = UIApplication.LaunchOptionsKey(
            rawValue: "UIApplicationLaunchOptionsShortcutItemKey")
        if #unavailable(iOS 26.0),
            let shortcut = launchOptions[shortcutLaunchKey] as? UIApplicationShortcutItem
        {
            emitShortcut(shortcut, source: "application")
        }
        return true
    }

    func application(
        _ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) -> Bool {
        emitShortcut(shortcutItem, source: "application")
        completionHandler(true)
        return true
    }

    @available(iOS 13.0, *)
    func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions?
    ) -> Bool {
        if let connectionOptions, let shortcut = connectionOptions.shortcutItem {
            emitShortcut(shortcut, source: "scene")
        }
        if let activity = connectionOptions?.userActivities.first(where: {
            $0.activityType == bloomSceneActivityType
        }) {
            recordSceneIdentifier(
                activity.userInfo?[bloomSceneIdentifierKey] as? String, on: session)
        } else {
            recordSceneIdentifier(
                session.userInfo?[bloomSceneIdentifierKey] as? String, on: session)
        }
        return false
    }

    @available(iOS 13.0, *)
    func windowScene(
        _ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) -> Bool {
        emitShortcut(shortcutItem, source: "scene")
        completionHandler(true)
        return true
    }

    private func emitShortcut(_ item: UIApplicationShortcutItem, source: String) {
        var payload: [String: Any] = [
            "event": "shortcut",
            "type": item.type,
            "title": item.localizedTitle,
            "source": source,
            "userInfo": item.userInfo ?? [:],
        ]
        if let subtitle = item.localizedSubtitle { payload["subtitle"] = subtitle }
        if let eventSink {
            eventSink(payload)
        } else {
            queuedEvents.append(payload)
        }
    }

    private func makeShortcut(_ map: [String: Any]) throws -> UIApplicationShortcutItem {
        guard let type = map["type"] as? String,
            !type.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            let title = map["title"] as? String,
            !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            throw BloomApplicationError(
                code: "invalid_arguments", message: "Quick action type and title must not be empty."
            )
        }
        let subtitle = map["subtitle"] as? String
        let infoMap = map["userInfo"] as? [String: Any] ?? [:]
        var userInfo: [String: NSSecureCoding] = [:]
        for (key, value) in infoMap {
            guard !key.isEmpty, let secureValue = value as? NSSecureCoding,
                value is String || value is NSNumber
            else {
                throw BloomApplicationError(
                    code: "invalid_arguments",
                    message: "Quick action userInfo must contain scalar property-list values.")
            }
            userInfo[key] = secureValue
        }
        let icon: UIApplicationShortcutIcon?
        if let name = map["systemImageName"] as? String {
            guard !name.isEmpty, UIImage(systemName: name) != nil else {
                throw BloomApplicationError(
                    code: "invalid_arguments", message: "Unknown quick action SF Symbol: \(name).")
            }
            icon = UIApplicationShortcutIcon(systemImageName: name)
        } else {
            icon = nil
        }
        return UIApplicationShortcutItem(
            type: type,
            localizedTitle: title,
            localizedSubtitle: subtitle,
            icon: icon,
            userInfo: userInfo.isEmpty ? nil : userInfo
        )
    }

    private func activateScene(_ arguments: Any?, result: @escaping FlutterResult) {
        guard #available(iOS 13.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            result(
                FlutterError(
                    code: "native_unsupported",
                    message: "Scene activation is only available on iPadOS 13 and later.",
                    details: nil))
            return
        }
        guard supportsMultipleScenes else {
            result(
                FlutterError(
                    code: "host_not_configured",
                    message:
                        "Enable UIApplicationSupportsMultipleScenes and configure a Flutter-backed scene delegate in the host app.",
                    details: nil))
            return
        }
        guard let map = arguments as? [String: Any],
            let identifier = map["identifier"] as? String, !identifier.isEmpty,
            let configuration = map["configurationName"] as? String, !configuration.isEmpty
        else {
            result(
                FlutterError(
                    code: "invalid_arguments",
                    message: "A stable identifier and scene configuration name are required.",
                    details: nil))
            return
        }
        let sessions = UIApplication.shared.openSessions
        if let existing = sessions.first(where: { session in
            session.persistentIdentifier == identifier
                || session.userInfo?[bloomSceneIdentifierKey] as? String == identifier
        }) {
            UIApplication.shared.requestSceneSessionActivation(
                existing, userActivity: nil, options: nil
            ) { error in
                self.emitSceneError(
                    operation: "activate", code: "scene_activation_failed", error: error)
            }
            result(nil)
            return
        }
        let state = map["state"] as? [String: Any] ?? [:]
        let activity = NSUserActivity(activityType: bloomSceneActivityType)
        activity.title = identifier
        activity.userInfo = [
            bloomSceneIdentifierKey: identifier,
            bloomSceneConfigurationKey: configuration,
            bloomSceneStateKey: state,
        ]
        UIApplication.shared.requestSceneSessionActivation(
            nil, userActivity: activity, options: nil
        ) { error in
            self.emitSceneError(
                operation: "activate", code: "scene_activation_failed", error: error)
        }
        result(nil)
    }

    private func destroyScene(_ arguments: Any?, result: @escaping FlutterResult) {
        guard #available(iOS 13.0, *), UIDevice.current.userInterfaceIdiom == .pad else {
            result(
                FlutterError(
                    code: "native_unsupported",
                    message: "Scene destruction is only available on iPadOS 13 and later.",
                    details: nil))
            return
        }
        guard let identifier = (arguments as? [String: Any])?["identifier"] as? String,
            !identifier.isEmpty
        else {
            result(
                FlutterError(
                    code: "invalid_arguments", message: "A stable scene identifier is required.",
                    details: nil))
            return
        }
        guard
            let session = UIApplication.shared.openSessions.first(where: {
                $0.persistentIdentifier == identifier
                    || $0.userInfo?[bloomSceneIdentifierKey] as? String == identifier
            })
        else {
            result(
                FlutterError(
                    code: "scene_not_found", message: "No open scene has identifier \(identifier).",
                    details: nil))
            return
        }
        UIApplication.shared.requestSceneSessionDestruction(session, options: nil) { error in
            self.emitSceneError(
                operation: "destroy", code: "scene_destruction_failed", error: error)
        }
        result(nil)
    }

    private var supportsMultipleScenes: Bool {
        guard
            let manifest = Bundle.main.object(forInfoDictionaryKey: "UIApplicationSceneManifest")
                as? [String: Any]
        else { return false }
        return manifest["UIApplicationSupportsMultipleScenes"] as? Bool == true
    }

    private func emitSceneError(operation: String, code: String, error: Error) {
        let payload: [String: Any] = [
            "event": "sceneError",
            "operation": operation,
            "code": code,
            "message": error.localizedDescription,
        ]
        if let eventSink {
            eventSink(payload)
        } else {
            queuedEvents.append(payload)
        }
    }

    @available(iOS 13.0, *)
    private func recordSceneIdentifier(_ identifier: String?, on session: UISceneSession) {
        guard let identifier, !identifier.isEmpty else { return }
        var info = session.userInfo ?? [:]
        info[bloomSceneIdentifierKey] = identifier
        session.userInfo = info
    }
}

private struct BloomApplicationError: Error {
    let code: String
    let message: String
}

/// Native HealthKitUI Activity rings backed by an in-memory HKActivitySummary.
/// Values come from Dart; this view never reads a HealthKit store.
func bloomApplicationView(node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?)
    -> AnyView?
{
    guard node.type == "activityRings" else { return nil }
    guard #available(iOS 15.0, *),
        let move = validNonnegative(node.props["move"]),
        let moveGoal = validPositive(node.props["moveGoal"]),
        let exercise = validNonnegative(node.props["exercise"]),
        let exerciseGoal = validPositive(node.props["exerciseGoal"]),
        let stand = validNonnegative(node.props["stand"]),
        let standGoal = validPositive(node.props["standGoal"])
    else {
        return AnyView(
            Text("Activity rings need nonnegative values and positive goals.").foregroundStyle(.red)
        )
    }
    let summary = HKActivitySummary()
    summary.activeEnergyBurned = HKQuantity(unit: .kilocalorie(), doubleValue: move)
    summary.activeEnergyBurnedGoal = HKQuantity(unit: .kilocalorie(), doubleValue: moveGoal)
    summary.appleExerciseTime = HKQuantity(unit: .minute(), doubleValue: exercise)
    summary.appleExerciseTimeGoal = HKQuantity(unit: .minute(), doubleValue: exerciseGoal)
    summary.appleStandHours = HKQuantity(unit: .count(), doubleValue: stand)
    summary.appleStandHoursGoal = HKQuantity(unit: .count(), doubleValue: standGoal)
    let size = CGFloat(validPositive(node.props["size"]) ?? 160)
    return AnyView(
        BloomActivityRings(
            summary: summary,
            size: size,
            animated: node.bool("animated"),
            accessibilityLabel: node.string("accessibilityLabel", "Activity rings"))
    )
}

private func validNonnegative(_ value: Any?) -> Double? {
    guard let number = value as? NSNumber, number.doubleValue.isFinite, number.doubleValue >= 0
    else { return nil }
    return number.doubleValue
}

private func validPositive(_ value: Any?) -> Double? {
    guard let value = validNonnegative(value), value > 0 else { return nil }
    return value
}

private struct BloomActivityRings: View {
    let summary: HKActivitySummary
    let size: CGFloat
    let animated: Bool
    let accessibilityLabel: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BloomActivityRingRepresentable(
            summary: summary, animated: animated && !reduceMotion)
            .frame(width: size, height: size)
            .accessibilityLabel(accessibilityLabel)
    }
}

private struct BloomActivityRingRepresentable: UIViewRepresentable {
    let summary: HKActivitySummary
    let animated: Bool

    func makeUIView(context: Context) -> HKActivityRingView {
        HKActivityRingView()
    }

    func updateUIView(_ view: HKActivityRingView, context: Context) {
        view.setActivitySummary(summary, animated: animated)
    }
}
