# Native iOS platform sheets

`platform_sheets.dart` exposes composable wrappers for Apple's browser,
Contacts, Mail, Messages, and Calendar interfaces. Each wrapper surrounds a
`BloomNativeNode` trigger tree, takes an `isPresented` value controlled by
Dart, and sends the native UI's completion back through typed callbacks. These
are iOS interfaces; provide a Flutter `fallback` when the same screen must work
on Android or another platform.

```dart
BloomNativeView(
  child: BloomNativeSafariSheet(
    child: BloomNativeButton(
      label: 'Read Apple's developer site',
      onPressed: () => setState(() => _showSafari = true),
    ),
    isPresented: _showSafari,
    url: Uri.https('developer.apple.com'),
    onDismiss: () => setState(() => _showSafari = false),
    onInitialLoad: (loaded) => report('Initial page loaded: $loaded'),
    onInitialRedirect: (url) => report('Redirected to $url'),
  ),
)
```

The wrapper must be rebuilt with `isPresented: false` when it dismisses, or
when the user cancels/completes a composer. Keep it false after an error. The
complete noninteractive catalog example is in
[`example/lib/platform_sheets_catalog.dart`](example/lib/platform_sheets_catalog.dart).

## Native interfaces and behavior

| Wrapper | Native interface | Callbacks and dismissal |
| --- | --- | --- |
| `BloomNativeSafariSheet` | `SFSafariViewController`; accepts absolute HTTP(S) URLs only | `onInitialLoad`, `onInitialRedirect`, `onDismiss`; Safari's Done action dismisses it |
| `BloomNativeContactPicker` | `CNContactPickerViewController`; the user grants access to the selected contact only | `onSelected` returns selected contact fields; cancel sends `onDismiss` without a selection |
| `BloomNativeMailComposer` | `MFMailComposeViewController`; recipient, subject, HTML/plain body, and local file attachments | `onResult` receives `sent`, `saved`, `cancelled`, `failed`, or `unknown`; capability/setup and attachment failures call `onError`; every close calls `onDismiss` |
| `BloomNativeMessageComposer` | `MFMessageComposeViewController`; recipients, body, optional subject | `onResult` receives `sent`, `cancelled`, `failed`, or `unknown`; unavailable messaging or subject support calls `onError`; every close calls `onDismiss` |
| `BloomNativeEventEditor` | `EKEventEditViewController` for a new event | `onResult` returns `saved`, `deleted`, or `cancelled` and the event identifier if available; access/configuration failures call `onError`; close calls `onDismiss` |
| `BloomNativeEventViewer` | read-only `EKEventViewController` for an existing event | Access/configuration/missing-event failures call `onError`; close calls `onDismiss` |

Cancellation is not reported as success. The Mail and Messages callback
`cancelled` is the native composer result; the wrapper also invokes
`onDismiss`. Contact-picker and Safari cancellation/done invoke `onDismiss`,
and no `onSelected` callback is sent for a canceled contact picker. Event
editor cancellation is reported as `onResult(status: cancelled)` and
`onDismiss`. Native errors are maps with `code` and `message`.

Mail attachment URLs must be absolute local `file:` URLs. Native code reads the
attachment while building the composer; the app remains responsible for
keeping the file available until then. Mail/Messages are capability-checked;
simulators and devices without a configured account or messaging service report
an error instead of pretending a composer was shown or an action succeeded.

## Calendar permissions and host configuration

Creating an event uses Apple's editor. On iOS 17 and later, the editor owns the
save operation and does not require the app to request Calendar access or add a
Calendar usage-description key. On iOS 15–16 the plugin uses EventKit's legacy
authorization API before presenting the editor; add a meaningful
`NSCalendarsUsageDescription` string to the host app's `Info.plist`.

Viewing an existing event requires full Calendar access on every supported
version. On iOS 17+, add a meaningful `NSCalendarsFullAccessUsageDescription`
string. On iOS 15–16, add `NSCalendarsUsageDescription`. Access is requested
only when the viewer is presented. If the user denies access, the event is
missing, or its usage-description string is absent, `onError` reports the
failure and the sheet is not shown. The library does not request permission at
app launch.

Contacts uses Apple's selected-contact picker and does not read the contacts
database. Do not add `NSContactsUsageDescription` for this picker. Safari,
Mail, and Messages need no privacy usage-description key. Add the framework
links `SafariServices`, `Contacts`, `ContactsUI`, `MessageUI`, `EventKit`, and
`EventKitUI` when integrating the native sources in a host build system that
does not autolink imported Apple frameworks.

The result callbacks describe what the native interface reports; they do not
send mail or messages without user action, and they do not bypass Calendar's
editor. App Store privacy manifests and host-specific policies remain the
responsibility of the host app.
