# Native iOS system tools

These controls compose inside `BloomNativeView` and use UIKit's system
interfaces. They never start a print job, add a Wallet pass, request media
library access, or start a broadcast while the Dart tree is being built. The
person must tap the corresponding native control.

## Print

```dart
BloomNativePrintButton(
  requestId: 'invoice-print-17',
  source: BloomNativePrintFile(Uri.file('/path/to/invoice.pdf')),
  jobName: 'Invoice',
  onFinished: (result) {
    // completed is false when the print options were dismissed without printing.
  },
  onError: showPrintError,
)
```

`BloomNativePrintFile` accepts local PDF, PNG, and JPEG URLs. For generated
content, `BloomNativePrintHtml` passes an inline HTML fragment to
`UIMarkupTextPrintFormatter`; native code strips active tags, attributes, and
remote resources before formatting it. UIKit's print options appear only after
the button is pressed. On iPad the popover is anchored to that button in its
own window. The containing app still needs to provide local file access and
handle the returned job result. The control does not print in the background.

Apple documents [`UIPrintInteractionController`](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller) and its [iPad anchored presentation API](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller/present%28from%3Ain%3Aanimated%3Acompletionhandler%3A).

## Add a pass to Wallet

```dart
BloomNativeAddWalletPassButton(
  requestId: 'boarding-pass-5',
  passFileUrl: Uri.file('/path/to/boarding-pass.pkpass'),
  onDismiss: (_) => refreshWalletState(),
  onError: showWalletError,
)
```

The app supplies a local signed `.pkpass` issued by its pass provider. PassKit
validates the archive when constructing `PKPass`; the view checks device support
before presenting `PKAddPassesViewController`. The completion event means the
system sheet was dismissed. PassKit's delegate does not report whether the
person added the pass, so the event deliberately makes no such claim. This
wrapper does not issue passes or query Wallet's pass library.

See Apple's [`PKAddPassesViewController`](https://developer.apple.com/documentation/passkit/pkaddpassesviewcontroller) and [Wallet pass signing](https://developer.apple.com/documentation/walletpasses).

## Choose audio from the media library

```dart
BloomNativeMediaPickerButton(
  requestId: 'music-selection-2',
  allowsPickingMultipleItems: true,
  onAuthorization: (event) => updatePermissionLabel(event.status),
  onSelection: (selection) => useSelectedItems(selection.items),
  onError: showMediaError,
)
```

Add a meaningful `NSAppleMusicUsageDescription` string to the containing app's
Info.plist. The native view checks that key before reading media-library
authorization state, requests access only after a tap, and shows
`MPMediaPickerController` only when authorized. It returns typed selected-item
metadata (decimal string persistent IDs, media type, title, artist, album, and
duration); it does not return asset URLs or browse the library on its own.
Authorization denial or restriction is reported as an error. Apple warns that
the app can terminate if it uses the media library without the usage string.

See Apple's [media picker guide](https://developer.apple.com/documentation/mediaplayer/displaying-a-media-picker-from-your-app) and [`NSAppleMusicUsageDescription`](https://developer.apple.com/documentation/bundleresources/information_property_list/nsapplemusicusagedescription).

## ReplayKit broadcast picker

```dart
BloomNativeBroadcastPicker(
  requestId: 'screen-broadcast',
  preferredExtension: 'com.example.app.broadcast-upload',
  showsMicrophoneButton: true,
  onPickerTap: (_) => recordPickerWasOpened(),
)
```

The view embeds `RPSystemBroadcastPickerView`. Tapping it opens Apple's
broadcast-provider picker; Bloom does not call ReplayKit APIs to start or stop
recording. `preferredExtension` is the bundle identifier of the host app's
broadcast upload extension, which the app must configure and implement. The
tap callback only confirms interaction with the picker button; broadcast
state and sample handling belong to that extension. The newest Apple SDK marks
`RPSystemBroadcastPickerView` deprecated. This wrapper preserves the requested
existing ReplayKit broadcast-extension flow; for new screen-sharing work Apple
recommends [ScreenCaptureKit and `SCContentSharingPicker`](https://developer.apple.com/documentation/screencapturekit).

See Apple's [`RPSystemBroadcastPickerView`](https://developer.apple.com/documentation/replaykit/rpsystembroadcastpickerview) and [broadcast upload extension guide](https://developer.apple.com/documentation/replaykit/broadcast_upload_extension).

All four controls target iOS 15 and later, matching this package's native host
minimum. Capability checks, file parsing, permission handling, and system UI
presentation happen after explicit user action. Native modal presentations use
the window and responder chain associated with the tapped control and release
the package's PencilKit input-suspension lease after dismissal.
