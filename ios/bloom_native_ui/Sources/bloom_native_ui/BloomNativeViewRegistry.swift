import SwiftUI

/// Inputs for an app-defined SwiftUI view or UIKit UIViewRepresentable.
public struct BloomNativeViewContext {
    public let props: [String: Any]
    public let children: [AnyView]
    public let slots: [String: AnyView]
    public let emit: (String, Any?) -> Void
}

/// Register custom native views from your AppDelegate after plugin registration.
///
/// Builders run on the main thread. Give custom Dart nodes the same type name.
@MainActor
public enum BloomNativeViewRegistry {
    public typealias Builder = (BloomNativeViewContext) -> AnyView
    private static var builders: [String: Builder] = [:]

    public static func register(_ type: String, builder: @escaping Builder) {
        precondition(!type.isEmpty, "A native view type must have a name")
        builders[type] = builder
    }

    public static func unregister(_ type: String) { builders.removeValue(forKey: type) }

    static func builder(for type: String) -> Builder? { builders[type] }
}
