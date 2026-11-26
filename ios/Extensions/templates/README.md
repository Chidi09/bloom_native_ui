# WidgetKit, Live Activities, and App Intents

`configure_ios_extensions.rb` adds a real WidgetKit extension target to a Flutter iOS project. CocoaPods can compile the Bloom plugin into the app, but it cannot create or embed an app extension target.

## Generate the extension target

From the package directory, run:

```sh
ruby tool/configure_ios_extensions.rb \
  --project /path/to/ios/Runner.xcodeproj \
  --target Runner \
  --bundle-id com.example.myapp.BloomWidgets \
  --app-group group.com.example.myapp
```

`--bundle-id` is the Widget Extension bundle identifier. It must be a child of the selected app target's bundle identifier. `--app-group` must already be provisioned for the app's team. The generator refuses to replace an existing `BloomWidgetExtension` target or output folder.

Run `flutter pub get` first. The generator reads the host Flutter version/build
values when available; keep the generated extension version/build in sync with
the app when preparing later releases.

The generator creates `BloomWidgetExtension/` beside the `.xcodeproj`, copies the widget sources and `PrivacyInfo.xcprivacy`, gives the extension its own App Group entitlement, merges that App Group into the host app's existing entitlements, sets `NSSupportsLiveActivities` for the host, and adds the extension dependency and embed phase. It adds `BloomAppShortcuts.swift` and `BloomSnippetIntent.swift` to the selected app target. The app gets its ActivityKit attributes from the Bloom plugin; the extension compiles a copy of that shared declaration without linking Flutter.

The widget snapshot kind and Control Center identifiers are derived from the extension bundle identifier. Keep the printed snapshot kind when calling `BloomNativeSystemExperiences.updateWidget(kind:...)`.

## Finish signing and capabilities in Xcode

Open the project and select the app and Widget Extension targets. Confirm both targets have the same App Group, choose a development team and provisioning profiles, and check **Supports Live Activities** for the app. The project file and entitlement values are generated, but signing credentials cannot be inferred or provisioned by the tool.

The extension deployment target is iOS 16.1 so it can host Live Activities. The snapshot widget advertises the small, medium, large, and extra-large home screen families plus circular, rectangular, and inline accessory families where the OS offers them. Widget and Live Activity buttons/toggles use App Intents on iOS 17 and later; older systems show their static labels and values. The sample Control Center control requires iOS 18. The sample App Shortcut uses App Intents in the app target, and the sample Siri snippet is compiled only by a compiler that supports `SnippetIntent` and is available on iOS 26.

The timeline widget reads JSON written by `updateWidget` from the App Group defaults suite. Live Activities receive an opaque JSON payload from `startActivity`. Keep ActivityKit content state within Apple's 4 KB limit; the Bloom host API also checks this before starting or updating an activity.

### Static native content

`BloomNativeWidgetContent` serializes a supported static subset of Bloom's native node tree. Use `updateWidgetContent(...)` to store it for the timeline widget. The same serialized tree can be included in a Live Activity snapshot with `content.toActivitySnapshot(title:..., detail:...)`; the extension renders it in the Lock Screen and expanded Dynamic Island regions. Compact Dynamic Island regions keep the sample's small labels.

Pass an optional `deepLink` URI to `updateWidgetContent(...)` to set the widget's tap destination. HTTP(S) and custom schemes are accepted; file URLs are rejected. On iOS 26 the system chooses the widget rendering mode and applies its own accessory styling; the template does not force a rendering mode.

Supported nodes are text, SF Symbols, rows, columns, stacks, spacers, dividers, padding, frames, solid color backgrounds, tint, links, progress indicators, gauges, native asset images, interactive App Intent buttons, and App Group-backed toggles. Asset image names must exist in the widget extension's asset catalog. Remote images, Flutter assets, custom registered nodes, accessibility modifiers, and app navigation are not part of the snapshot format. The Dart constructor rejects unsupported nodes and callbacks rather than omitting them. See `WIDGET_ACTIONS_IOS.md` for payload limits, shared state, and the generated native handler dispatch point.

The extension runs independently of Flutter. It never calls Dart, and callbacks cannot be serialized. Buttons invoke `BloomNativeWidgetActionHandler.performCustomAction` in the generated `BloomWidgetActions.swift`; edit that static dispatch function for app-specific behavior. Unknown identifiers throw an error instead of being treated as successful no-ops. The action source is included in both the host app and extension targets so Live Activity intents can execute in the app process without starting Flutter.

## What this does not configure

This generator does not create signing certificates, profiles, or App Group identifiers in the Apple Developer account. It does not enable push notifications or remote Live Activity updates. Review the generated target's signing settings and capabilities in Xcode before installing on a device.
