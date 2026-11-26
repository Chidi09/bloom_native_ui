import Flutter
import UIKit
import bloom_native_ui

let bloomSceneActivityType = "dev.bloom.native_ui.scene"
let bloomSceneIdentifierKey = "dev.bloom.native_ui.identifier"
let bloomSceneConfigurationKey = "dev.bloom.native_ui.configuration"
let bloomSceneStateKey = "dev.bloom.native_ui.state"

/// A Flutter scene delegate that owns a distinct engine for each iPad window.
///
/// Copy this file into the Runner app target and configure it as described in
/// BloomSceneDelegate.md. Keep `sceneLifeCycleDelegate` stable for the lifetime
/// of the scene: Flutter uses it to forward scene callbacks to plugins.
@available(iOS 13.0, *)
final class BloomSceneDelegate: UIResponder, UIWindowSceneDelegate, FlutterSceneLifeCycleProvider {
    var window: UIWindow?

    // The view controller also retains the engine, but keep an explicit strong
    // reference here so engine lifetime is clearly tied to this scene.
    private var flutterEngine: FlutterEngine?
    private(set) lazy var sceneLifeCycleDelegate = FlutterPluginSceneLifeCycleDelegate()

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let launch = BloomSceneLaunch(connectionOptions: connectionOptions, session: session)
        var sessionInfo = session.userInfo ?? [:]
        sessionInfo[bloomSceneIdentifierKey] = launch.identifier
        if let state = launch.state {
            sessionInfo[bloomSceneStateKey] = state
        }
        session.userInfo = sessionInfo

        let options = FlutterEngineGroupOptions()
        options.entrypoint = "main"
        options.initialRoute = launch.initialRoute
        options.entrypointArgs = launch.entrypointArguments
        let engine = BloomSceneEngineGroup.shared.makeEngine(with: options)
        GeneratedPluginRegistrant.register(with: engine)
        flutterEngine = engine

        // Register before forwarding willConnect so plugins see the activity
        // that created this scene. The FlutterViewController remains the root
        // controller for this scene and does not share a window with another.
        _ = sceneLifeCycleDelegate.registerSceneLifeCycle(with: engine)
        let controller = BloomNativeFlutterViewController(engine: engine, nibName: nil, bundle: nil)
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = controller
        self.window = window
        window.makeKeyAndVisible()

        sceneLifeCycleDelegate.scene(
            scene,
            willConnectTo: session,
            options: connectionOptions
        )
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Notify plugins while the engine is still registered to this scene.
        sceneLifeCycleDelegate.sceneDidDisconnect(scene)
        if let flutterEngine {
            _ = sceneLifeCycleDelegate.unregisterSceneLifeCycle(with: flutterEngine)
            flutterEngine.destroyContext()
        }
        flutterEngine = nil
        window = nil
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        sceneLifeCycleDelegate.sceneWillEnterForeground(scene)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        sceneLifeCycleDelegate.sceneDidBecomeActive(scene)
    }

    func sceneWillResignActive(_ scene: UIScene) {
        sceneLifeCycleDelegate.sceneWillResignActive(scene)
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        sceneLifeCycleDelegate.sceneDidEnterBackground(scene)
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        sceneLifeCycleDelegate.scene(scene, openURLContexts: URLContexts)
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        sceneLifeCycleDelegate.scene(scene, continue: userActivity)
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        sceneLifeCycleDelegate.windowScene(
            windowScene,
            performActionFor: shortcutItem,
            completionHandler: completionHandler
        )
    }
}

/// Shared only for engine-group resource reuse; each returned engine is owned
/// by exactly one BloomSceneDelegate and runs an independent Dart isolate.
@available(iOS 13.0, *)
private enum BloomSceneEngineGroup {
    static let shared = FlutterEngineGroup(name: "BloomSceneEngines", project: nil)
}

@available(iOS 13.0, *)
private struct BloomSceneLaunch {
    let identifier: String
    let state: [String: Any]?
    let initialRoute: String
    let entrypointArguments: [String]

    init(connectionOptions: UIScene.ConnectionOptions, session: UISceneSession) {
        let requestedActivity = connectionOptions.userActivities.first {
            $0.activityType == bloomSceneActivityType
        }
        let activityInfo = requestedActivity?.userInfo ?? [:]
        let storedInfo = session.userInfo ?? [:]
        let requestedIdentifier = activityInfo[bloomSceneIdentifierKey] as? String
        let storedIdentifier = storedInfo[bloomSceneIdentifierKey] as? String
        identifier = requestedIdentifier ?? storedIdentifier ?? session.persistentIdentifier

        state =
            activityInfo[bloomSceneStateKey] as? [String: Any]
            ?? storedInfo[bloomSceneStateKey] as? [String: Any]

        // The route is useful to ordinary Flutter routing. Structured scene
        // identity and state are also passed as one JSON entrypoint argument.
        var routeCharacters = CharacterSet.alphanumerics
        routeCharacters.insert(charactersIn: "-._~")
        let routeIdentifier = identifier.addingPercentEncoding(withAllowedCharacters: routeCharacters) ?? identifier
        initialRoute = "/scene/\(routeIdentifier)"
        let payload: [String: Any] = [
            "identifier": identifier,
            "state": state ?? [:],
        ]
        let json: String
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
            let value = String(data: data, encoding: .utf8)
        {
            json = value
        } else {
            json = "{\"identifier\":\(Self.jsonString(identifier)),\"state\":{}}"
        }
        entrypointArguments = ["--bloom-scene=\(json)"]
    }

    private static func jsonString(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
            let encoded = String(data: data, encoding: .utf8),
            encoded.count >= 2
        else { return "\"\"" }
        return String(encoded.dropFirst().dropLast())
    }
}
