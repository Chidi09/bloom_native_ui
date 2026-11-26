# Native document views on iOS

Run the demonstration with:

```sh
cd packages/bloom_native_ui/example
flutter run -t lib/documents_catalog.dart
```

The catalog creates a valid two-page PDF in a unique temporary directory,
opens it in PDFKit, and reports page, count, and scale changes to Dart. Its
`page` property is controlled: update it after `onPageChanged` to acknowledge
the native swipe, or set it to another page to navigate programmatically.
`initialPage` only applies when a new local PDF URL is loaded.

## Host requirements and availability

- **PDFKit:** `BloomNativePDFView` opens an absolute local `file:` URL. Bundle
  or copy the PDF into a host-readable file first. Network URLs are rejected;
  download content in the host app and pass a local URL. The caller owns the
  source PDF's lifetime.
- **PencilKit:** `BloomNativePencilCanvas` uses `PKCanvasView` and the system
  tool picker. PencilKit is available from iOS 13. Drawing bytes are the native
  `PKDrawing` archive and should be persisted as opaque bytes. Without an
  `onDrawingChanged` callback the view is display-only. Undo, redo, and clear
  are one-shot commands identified by an incrementing `commandRevision`. The
  package hides the tool picker while its native sheets, popovers, Apple Pay, or
  Sign in with Apple presentation is active, then restores it after dismissal.
- **VisionKit:** `BloomNativeDocumentScanner` presents the real document
  camera on supported devices (iOS 13+). The host app's `Info.plist` must
  include a nonempty `NSCameraUsageDescription`; add a user-facing reason
  before presenting the scanner. Unsupported hardware, missing usage text,
  presentation failures, and scan/export errors arrive as typed errors.
  Simulator support varies. A simulator may report scanning as supported and
  show a camera-permission prompt, but it cannot capture real document pages;
  verify scanning on a physical device with a camera.
- Scan pages are written as JPEGs in a unique directory under the host app's
  temporary directory. Copy them into durable app storage if they must survive
  cleanup or relaunch. The example displays the returned path and leaves
  production retention policy to the application.

The framework uses PDFKit, PencilKit, UIKit, and VisionKit. Its Swift sources
compile with the package's iOS 15 deployment target; VisionKit scanning is
runtime-guarded and requires iOS 13 or later, while the package's minimum OS is
the effective minimum for this host integration.
