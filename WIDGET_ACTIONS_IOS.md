# Interactive WidgetKit and Live Activity content

`BloomNativeWidgetContent` supports native WidgetKit buttons and toggles. They
use App Intents and shared App Group data, so an interaction runs without a Dart
callback or a running Flutter engine. WidgetKit interaction APIs require iOS 17
or later. On iOS 16.1–16.4 the same nodes render as static labels and values.

## Compose actions from Dart

```dart
final content = BloomNativeWidgetContent(
  BloomNativeColumn(children: [
    BloomNativeWidgetButton(
      title: 'Pause timer',
      systemImage: 'pause.fill',
      actionId: 'timer.pause',
      payload: {'timerId': 'morning'},
    ),
    BloomNativeWidgetToggle(
      title: 'Focus mode',
      systemImage: 'moon.fill',
      sharedKey: 'focus.enabled',
      value: false,
    ),
  ]),
);

await updateWidgetContent(
  appGroupIdentifier: 'group.com.example.app',
  kind: 'com.example.app.BloomWidgets.snapshot',
  content: content,
);
```

Use `content.toActivitySnapshot(title:..., detail:...)` as the snapshot when
starting or updating a Live Activity. It marks the nodes to use
`LiveActivityIntent`, which runs in the host app process. `content.toMap()` is
for WidgetKit timelines and uses ordinary `AppIntent` actions in the extension
process. Buttons and toggles render in the Lock Screen and expanded Dynamic
Island content. Compact Dynamic Island regions remain glanceable labels.
The set-boolean button factory is available for one-shot state changes:

```dart
BloomNativeWidgetButton.setBoolean(
  title: 'Enable alerts',
  sharedKey: 'alerts.enabled',
  value: true,
)
```

`BloomNativeWidgetActions.readBoolean` and `updateBoolean` let the Flutter app
read or change the same App Group value. The native bridge validates that the
App Group is available, stores the boolean, reloads WidgetKit timelines, and
reloads Control Widgets on iOS 18 and later. Use the generated App Group
entitlement on both app and extension targets.

## Define app-specific button handlers

Run `tool/configure_ios_extensions.rb` to create the extension. The generated
`BloomWidgetActions.swift` is included in both the app and extension targets.
Edit `BloomNativeWidgetActionHandler.performCustomAction` directly in that file
to add app-specific action IDs:

```swift
case "timer.pause":
    guard let timerID = payload["timerId"] as? String else {
        throw BloomNativeWidgetActionError.invalidPayload
    }
    TimerService.pause(id: timerID)
    defaults.set(true, forKey: "timer.\(timerID).paused")
```

The intent calls this static function from `perform()`. It does not depend on a
registration side effect in `WidgetBundle.init`, because App Intents can execute
in a process that never initializes the widget bundle. An unknown action ID
throws an error. The built-in `bloom.widget.setBoolean` action stores its
boolean value and updates matching active Bloom Live Activities.

Action payloads are bounded to 32 top-level fields, scalar strings/booleans/
finite numbers, 1,024 characters per string, and 8 KiB encoded. Arbitrary
nested data and closures are rejected. Keep app-specific handlers deterministic
and fast; persist required state before returning.

## Older operating systems

The generated extension deployment target remains iOS 16.1 for Live Activities.
The renderer checks for iOS 17 before using `Button(intent:)` or
`Toggle(isOn:intent:)`. Earlier versions show the title and the toggle's
snapshot/shared value without an interactive control. Widget accessories use
the same fallback and do not attempt unsupported App Intent interactions.

The extension generator includes action intents in the host and extension
targets so Live Activity actions can execute in the app process without starting
Flutter. Review the target's App Group, signing, and provisioning settings in
Xcode as described in `ios/Extensions/templates/README.md`.
