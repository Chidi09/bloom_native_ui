import AppIntents
import Foundation

/// Sample Control Center toggle intent. Add this file to the widget extension.
@available(iOS 18.0, *)
struct BloomSetValueIntent: SetValueIntent {
    static var title: LocalizedStringResource = "Set Bloom Feature"
    static var openAppWhenRun = false

    @Parameter(title: "Enabled")
    var value: Bool

    func perform() async throws -> some IntentResult {
        guard let defaults = UserDefaults(suiteName: "group.com.example.bloom") else {
            throw BloomControlIntentError.appGroupUnavailable
        }
        defaults.set(value, forKey: "com.example.bloom.control.enabled")
        return .result()
    }
}

private enum BloomControlIntentError: Error, LocalizedError {
    case appGroupUnavailable

    var errorDescription: String? {
        "Replace the sample App Group identifier and enable it for this extension."
    }
}
