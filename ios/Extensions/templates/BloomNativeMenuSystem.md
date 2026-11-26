# iPadOS native menu-bar host setup

`BloomNativeMenuBar` contributes real `UIMenu` and `UIKeyCommand` elements on
iPadOS 26. UIKit builds the main menu through the application delegate, so a
menu embedded in a Flutter platform view needs an explicit host-app hook. The
package does not swizzle or replace an app's delegate.

## Use Bloom's Flutter app delegate

Change the existing Flutter `AppDelegate` superclass to
`BloomNativeAppDelegate`. Keep its current implicit-engine and plugin
registration code:

```swift
@main
@objc class AppDelegate: BloomNativeAppDelegate, FlutterImplicitEngineDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    }
}
```

Import `bloom_native_ui` if the app delegate is in a separate Swift module.
The package's main library exports `BloomNativeAppDelegate`.

## Keep an existing app-delegate base class

If `AppDelegate` must keep its current superclass, forward these two hooks to
`BloomNativeMenuSystem`:

```swift
override func buildMenu(with builder: UIMenuBuilder) {
    super.buildMenu(with: builder)
    BloomNativeMenuSystem.buildMenu(with: builder)
}

override var keyCommands: [UIKeyCommand]? {
    (super.keyCommands ?? []) + BloomNativeMenuSystem.keyCommands()
}

```

The `BloomNativeMenuSystem` helpers are public. The host app owns these
overrides and chooses when to call them; no runtime method replacement is
used.

## Root controller for keyboard command routing

Use `BloomNativeFlutterViewController` as the Flutter root controller. In
`ios/Runner/Base.lproj/Main.storyboard`, set its custom class to
`BloomNativeFlutterViewController` and module to `bloom_native_ui`. Preserve the
existing view and storyboard connections. For programmatic scene hosting,
construct `BloomNativeFlutterViewController(engine: engine, nibName: nil, bundle: nil)`.
The multiwindow template already uses this class.

UIKit discovers and validates keyboard commands through the responder chain.
A Flutter application delegate alone is not guaranteed to be in that chain.
This controller forwards Bloom commands while keeping text-input focus intact;
it does not replace the Flutter engine or register plugins.

## Scene selection and command routing

The host integration tracks the active responder's `UIWindow` using UIKit's
responder action routing, then includes menu contributors attached to that
window. This avoids selecting an arbitrary window when several iPad scenes are
open. If UIKit has no window-backed active responder, the coordinator falls
back only when all visible menu hosts belong to exactly one window. Otherwise
it builds no Bloom menu and routes no command.

Hosts and menu contributors are held weakly. A command is dispatched only
when its namespace identifies exactly one contributor in the selected window;
duplicate namespaces are skipped to avoid invoking an arbitrary document or
scene. Host registration and removal request a main-menu rebuild. The root
controller takes initial responder status only when no view in its window is
already focused. Text inputs can then take focus normally; the integration does
not replace an active text responder.

This host hook is required for app-menu construction and app-wide shortcuts.
Menus are available only on iPadOS 26; older systems retain the rest of the
native UI without this main-menu contribution.
