# iPad multiwindow Flutter scene host

`BloomNativeApplication.activateScene` asks UIKit to activate or create a
`UIWindowScene` session. The host app must opt into multiple scenes and create
one Flutter engine and root `FlutterViewController` for each session. Copy
[`BloomSceneDelegate.swift`](BloomSceneDelegate.swift) into the Runner app
target. It uses a shared `FlutterEngineGroup` for resource reuse while keeping
each running engine, Dart isolate, controller, and window tied to its own
scene.

## Register the scene

In the app target's `Info.plist`, set `UIApplicationSceneManifest` to include
multiple scenes and a default configuration. Preserve other existing keys in
the manifest:

```xml
<key>UIApplicationSceneManifest</key>
<dict>
    <key>UIApplicationSupportsMultipleScenes</key>
    <true/>
    <key>UISceneConfigurations</key>
    <dict>
        <key>UIWindowSceneSessionRoleApplication</key>
        <array>
            <dict>
                <key>UISceneClassName</key>
                <string>UIWindowScene</string>
                <key>UISceneConfigurationName</key>
                <string>Bloom Scene</string>
                <key>UISceneDelegateClassName</key>
                <string>$(PRODUCT_MODULE_NAME).BloomSceneDelegate</string>
            </dict>
        </array>
    </dict>
</dict>
```

In the existing `FlutterAppDelegate` subclass, add the scene configuration
override below. Keep the existing plugin registration / implicit-engine
handling. The configuration name comes from the Bloom activation activity; a
normal app launch or a scene restored by iPadOS uses `Bloom Scene`.

```swift
override func application(
    _ application: UIApplication,
    configurationForConnecting session: UISceneSession,
    options: UIScene.ConnectionOptions
) -> UISceneConfiguration {
    let requestedName = options.userActivities.first {
        $0.activityType == bloomSceneActivityType
    }?.userInfo?[bloomSceneConfigurationKey] as? String

    let configuration = UISceneConfiguration(
        name: requestedName ?? "Bloom Scene",
        sessionRole: session.role
    )
    configuration.delegateClass = BloomSceneDelegate.self
    return configuration
}
```

If the app uses different scene types, validate `requestedName` against the
app's supported configuration names before returning it. Register each
configuration in the scene manifest or return a programmatically constructed
configuration with the desired `delegateClass`, as above. The requested name
is app-controlled data; do not use it to load arbitrary classes.

## Read the scene identity and state in Dart

The delegate takes values from the `NSUserActivity` created by
`activateScene`, then persists them to `UISceneSession.userInfo` for scene
restoration. It launches the new engine with an initial route of
`/scene/<percent-encoded-id>` and one JSON entrypoint argument named
`--bloom-scene`. Accept the argument with `void main(List<String> arguments)` in the Dart
entrypoint (or use the route with your router). `Platform.executableArguments`
contains VM/process arguments and is not the engine entrypoint argument list. The JSON object has this
shape:

```json
{"identifier":"document-123","state":{"documentId":"123"}}
```

A scene created without a Bloom activity receives its stable UIKit
`persistentIdentifier` and empty state. Never infer which window should
receive the request by indexing `UIApplication.shared.connectedScenes` or
`UIApplication.shared.windows`.

The delegate forwards connect, activation, background, disconnect, URL,
continuation, and shortcut callbacks through Flutter's
`FlutterPluginSceneLifeCycleDelegate`, which is how registered Flutter plugins
receive per-scene events. It explicitly registers and unregisters each engine
with that scene's lifecycle delegate, and destroys the engine context when the
scene disconnects.

Multiwindow is supported on iPadOS 13 and later, subject to the app's scene
manifest and iPad multitasking configuration. The app must decide how multiple
Dart isolates coordinate shared data; this template intentionally starts an
independent Flutter engine per window. Scene activation and destruction can
also be restricted by system policy or user settings.
