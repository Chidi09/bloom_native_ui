import ActivityKit
import Foundation

/// Activity attributes shared with the host app and the WidgetKit extension.
@available(iOS 16.1, *)
public struct BloomNativeActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public let payload: Data

        public init(payload: Data) { self.payload = payload }
    }

    public let identifier: String
    public init(identifier: String) { self.identifier = identifier }
}

/// Stable UserDefaults key contract for WidgetKit extension templates.
public enum BloomNativeWidgetSnapshotStore {
    public static func key(for kind: String) -> String {
        "dev.bloom.native_ui.widget.\(kind)"
    }
}
