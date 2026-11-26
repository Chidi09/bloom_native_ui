import ActivityKit
import AppIntents
import Foundation
import WidgetKit
#if canImport(bloom_native_ui)
import bloom_native_ui
#endif

enum BloomNativeWidgetActionConfiguration {
    static let appGroupIdentifier = "group.com.example.bloom"
}

/// Widget buttons use an AppIntent in the WidgetKit extension process.
@available(iOS 17.0, *)
struct BloomNativeWidgetActionIntent: AppIntent {
    static var title: LocalizedStringResource = "Bloom Widget Action"
    static var openAppWhenRun = false

    @Parameter(title: "Action Identifier")
    var actionID: String

    @Parameter(title: "Payload JSON")
    var payloadJSON: String

    init() {
        actionID = ""
        payloadJSON = "{}"
    }

    init(actionID: String, payloadJSON: String) {
        self.actionID = actionID
        self.payloadJSON = payloadJSON
    }

    func perform() async throws -> some IntentResult {
        let payload = try BloomNativeWidgetActionPayload.decode(payloadJSON)
        try await BloomNativeWidgetActionHandler.perform(
            actionID: actionID, payload: payload, updateLiveActivities: false)
        return .result()
    }
}

/// Live Activity actions execute in the host app process and can update the
/// activity's existing payload without requiring the Flutter engine.
@available(iOS 17.0, *)
struct BloomNativeActivityActionIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Bloom Live Activity Action"
    static var openAppWhenRun = false

    @Parameter(title: "Action Identifier")
    var actionID: String

    @Parameter(title: "Payload JSON")
    var payloadJSON: String

    init() {
        actionID = ""
        payloadJSON = "{}"
    }

    init(actionID: String, payloadJSON: String) {
        self.actionID = actionID
        self.payloadJSON = payloadJSON
    }

    func perform() async throws -> some IntentResult {
        let payload = try BloomNativeWidgetActionPayload.decode(payloadJSON)
        try await BloomNativeWidgetActionHandler.perform(
            actionID: actionID, payload: payload, updateLiveActivities: true)
        return .result()
    }
}

/// An App Group-backed boolean action for interactive widget toggles.
@available(iOS 17.0, *)
struct BloomNativeWidgetSetBooleanIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Bloom Widget Value"
    static var openAppWhenRun = false

    @Parameter(title: "Shared Key")
    var key: String

    @Parameter(title: "Enabled")
    var value: Bool

    init() {
        key = ""
        value = false
    }

    init(key: String) {
        self.key = key
        value = false
    }

    func perform() async throws -> some IntentResult {
        try await BloomNativeWidgetActionHandler.setBoolean(
            key: key, value: value, updateLiveActivities: false)
        return .result()
    }
}

/// The equivalent Set Value action for interactive Live Activity toggles.
@available(iOS 17.0, *)
struct BloomNativeActivitySetBooleanIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Set Bloom Activity Value"
    static var openAppWhenRun = false

    @Parameter(title: "Shared Key")
    var key: String

    @Parameter(title: "Enabled")
    var value: Bool

    init() {
        key = ""
        value = false
    }

    init(key: String) {
        self.key = key
        value = false
    }

    func perform() async throws -> some IntentResult {
        try await BloomNativeWidgetActionHandler.setBoolean(
            key: key, value: value, updateLiveActivities: true)
        return .result()
    }
}

/// This is the direct native dispatch point used by `BloomNativeWidgetActionIntent.perform()`.
/// Add app-specific cases in `performCustomAction`; registration from a widget
/// bundle initializer is intentionally not used because App Intents may execute
/// in a process that never initializes `WidgetBundle`.
enum BloomNativeWidgetActionHandler {
    @available(iOS 17.0, *)
    static func perform(
        actionID: String,
        payload: [String: Any],
        updateLiveActivities: Bool
    ) async throws {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: BloomNativeWidgetActionConfiguration.appGroupIdentifier) != nil,
            let defaults = UserDefaults(suiteName: BloomNativeWidgetActionConfiguration.appGroupIdentifier)
        else { throw BloomNativeWidgetActionError.appGroupUnavailable }

        switch actionID {
        case "bloom.widget.setBoolean":
            guard let key = payload["key"] as? String,
                !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                key.count <= 256,
                let value = payload["value"] as? Bool
            else { throw BloomNativeWidgetActionError.invalidPayload }
            defaults.set(value, forKey: key)
            if updateLiveActivities { await refreshBoolean(key: key, value: value) }
        default:
            try performCustomAction(actionID: actionID, payload: payload, defaults: defaults)
        }

        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) { ControlCenter.shared.reloadAllControls() }
    }

    @available(iOS 17.0, *)
    static func setBoolean(key: String, value: Bool, updateLiveActivities: Bool) async throws {
        guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            key.count <= 256,
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: BloomNativeWidgetActionConfiguration.appGroupIdentifier) != nil,
            let defaults = UserDefaults(suiteName: BloomNativeWidgetActionConfiguration.appGroupIdentifier)
        else { throw BloomNativeWidgetActionError.invalidSharedBoolean }
        defaults.set(value, forKey: key)
        if updateLiveActivities { await refreshBoolean(key: key, value: value) }
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) { ControlCenter.shared.reloadAllControls() }
    }

    /// Edit this function in the generated extension source to dispatch
    /// app-specific actions. Unknown identifiers throw instead of succeeding.
    static func performCustomAction(
        actionID: String,
        payload: [String: Any],
        defaults: UserDefaults
    ) throws {
        switch actionID {
        // Example:
        // case "timer.pause":
        //     defaults.set(true, forKey: "timer.isPaused")
        //     TimerService.pause()
        default:
            throw BloomNativeWidgetActionError.unknownAction(actionID)
        }
    }

    @available(iOS 17.0, *)
    fileprivate static func refreshBoolean(key: String, value: Bool) async {
        for activity in Activity<BloomNativeActivityAttributes>.activities {
            let currentState = activity.content.state
            guard let object = try? JSONSerialization.jsonObject(with: currentState.payload),
                var snapshot = object as? [String: Any],
                var content = snapshot["content"] as? [String: Any],
                updateToggle(in: &content, key: key, value: value)
            else { continue }
            snapshot["content"] = content
            guard let updatedPayload = try? JSONSerialization.data(
                withJSONObject: snapshot, options: [.sortedKeys])
            else { continue }
            let updatedState = BloomNativeActivityAttributes.ContentState(payload: updatedPayload)
            await activity.update(
                ActivityContent(state: updatedState, staleDate: activity.content.staleDate,
                                relevanceScore: activity.content.relevanceScore))
        }
    }

    private static func updateToggle(in node: inout [String: Any], key: String, value: Bool) -> Bool {
        var didUpdate = false
        if node["type"] as? String == "widgetToggle",
            var props = node["props"] as? [String: Any], props["sharedKey"] as? String == key
        {
            props["value"] = value
            node["props"] = props
            didUpdate = true
        }

        if var children = node["children"] as? [[String: Any]] {
            for index in children.indices {
                var child = children[index]
                didUpdate = updateToggle(in: &child, key: key, value: value) || didUpdate
                children[index] = child
            }
            node["children"] = children
        }
        if var slots = node["slots"] as? [String: [String: Any]] {
            for slot in slots.keys {
                guard var child = slots[slot] else { continue }
                didUpdate = updateToggle(in: &child, key: key, value: value) || didUpdate
                slots[slot] = child
            }
            node["slots"] = slots
        }
        return didUpdate
    }
}

@available(iOS 17.0, *)
private enum BloomNativeWidgetActionPayload {
    static func decode(_ json: String) throws -> [String: Any] {
        guard json.utf8.count <= 8192,
            let data = json.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data),
            let payload = object as? [String: Any], payload.count <= 32
        else { throw BloomNativeWidgetActionError.invalidPayload }
        for (key, value) in payload {
            guard !key.isEmpty, key.count <= 256 else {
                throw BloomNativeWidgetActionError.invalidPayload
            }
            if let string = value as? String {
                guard string.count <= 1024 else { throw BloomNativeWidgetActionError.invalidPayload }
            } else if value is NSNull || value is [Any] || value is [String: Any] {
                throw BloomNativeWidgetActionError.invalidPayload
            }
        }
        return payload
    }
}

private enum BloomNativeWidgetActionError: Error, LocalizedError {
    case appGroupUnavailable
    case invalidPayload
    case invalidSharedBoolean
    case unknownAction(String)

    var errorDescription: String? {
        switch self {
        case .appGroupUnavailable:
            return "The generated Widget Extension cannot open its configured App Group."
        case .invalidPayload:
            return "The widget action payload is malformed or exceeds its supported limits."
        case .invalidSharedBoolean:
            return "The widget toggle needs a valid shared key and App Group."
        case .unknownAction(let actionID):
            return "No native widget action handler is defined for '\(actionID)'."
        }
    }
}
