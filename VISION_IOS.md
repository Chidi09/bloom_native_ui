# VisionKit live scanning and image analysis on iOS

`BloomNativeDataScanner` hosts Apple's `DataScannerViewController` for live
camera text and barcode recognition. `BloomNativeImageAnalysis` displays a
local image in a `UIImageView` with Apple's `ImageAnalysisInteraction` Live Text
interface. Both are real VisionKit interfaces; the package does not draw a
mock camera or emulate recognized text.

## Live text and barcode scanning

The host app must include a non-empty `NSCameraUsageDescription` value in its
`Info.plist`. Add the string in Xcode's target Info settings or directly to the
property list:

```xml
<key>NSCameraUsageDescription</key>
<string>Scan text and barcodes that you choose to point your camera at.</string>
```

Set `isPresented` to true from the app's own action to request the scanner.
Before presentation, the native view checks the host usage string and VisionKit's
`DataScannerViewController.isSupported` and `.isAvailable`. It reports both
capabilities through `onAvailabilityChanged` and emits a typed error instead of
showing a simulated scanner when the OS or device cannot scan, the camera is
restricted, or the usage string is missing. iOS 16 or later is required; live
DataScanner support also depends on the device hardware. VisionKit presents the
system camera authorization prompt when needed.

```dart
class ScannerExample extends StatefulWidget {
  const ScannerExample({super.key});

  @override
  State<ScannerExample> createState() => _ScannerExampleState();
}

class _ScannerExampleState extends State<ScannerExample> {
  bool _presented = false;
  BloomNativeDataScannerAvailability? _availability;
  List<BloomNativeRecognizedItem> _items = const [];

  @override
  Widget build(BuildContext context) => BloomNativeView(
        child: BloomNativeColumn(children: [
          BloomNativeText(
            _availability == null
                ? 'Scanner capability not checked'
                : 'Supported: ${_availability!.isSupported}; '
                    'available: ${_availability!.isAvailable}',
          ),
          BloomNativeText('Recognized items: ${_items.length}'),
          BloomNativeButton(
            label: 'Scan text or barcode',
            onPressed: () => setState(() => _presented = true),
          ),
          BloomNativeDataScanner(
            isPresented: _presented,
            recognizesText: true,
            recognizesBarcodes: true,
            quality: BloomNativeDataScannerQuality.balanced,
            onAvailabilityChanged: (value) {
              if (mounted) setState(() => _availability = value);
            },
            onAdded: (items) {
              if (mounted) setState(() => _items = [..._items, ...items]);
            },
            onUpdated: (items) {
              if (!mounted) return;
              final byId = {for (final item in _items) item.id: item}
                ..addEntries(items.map((item) => MapEntry(item.id, item)));
              setState(() => _items = byId.values.toList());
            },
            onRemoved: (items) {
              if (!mounted) return;
              final removed = items.map((item) => item.id).toSet();
              setState(() => _items =
                  _items.where((item) => !removed.contains(item.id)).toList());
            },
            onTapped: (item) {
              final value = item.text ?? item.barcodePayload ?? item.id;
              debugPrint('Tapped recognized item: $value');
            },
            onDismissed: (_) {
              if (mounted) setState(() => _presented = false);
            },
            onError: (error) => debugPrint('${error.code}: ${error.message}'),
          ),
        ]),
      );
}
```

Each recognized item has its VisionKit UUID, a `text` or `barcode` type, its
text transcript or optional barcode payload, and four bounds corners when
available. Bounds are in VisionKit view coordinates, measured in points rather
than normalized image coordinates. `onAdded`, `onUpdated`, and `onRemoved`
receive typed item lists; `onTapped` receives one typed item. `onDismissed`
reports that the native scanner closed; set `isPresented` to false in response
before allowing another scan request. The camera runs only while the controlled
scanner is presented and attached to a real window. Removing its native host
stops the session and releases its PencilKit modal lease.

VisionKit performs recognition for the live camera interface. The package does
not take photos, capture recordings, open URLs from barcode payloads, or send
recognized values elsewhere. The app decides what to do with each callback.

## Live Text interaction on a local image

`BloomNativeImageAnalysis` only accepts an absolute local `file:` URL; it does
not download remote images. VisionKit's `ImageAnalyzer` analyzes the decoded
image asynchronously, then the native `UIImageView` receives an
`ImageAnalysisInteraction` with the requested native interaction modes.

```dart
BloomNativeImageAnalysis(
  fileURL: Uri.file('/absolute/path/to/photo.jpg'),
  analysisTypes: const {
    BloomNativeImageAnalysisType.text,
    BloomNativeImageAnalysisType.machineReadableCode,
  },
  interactionTypes: const {
    BloomNativeImageInteractionType.textSelection,
    BloomNativeImageInteractionType.dataDetectors,
  },
  onAnalysisCompleted: (result) {
    debugPrint('Text found: ${result.hasText}');
    debugPrint(result.transcript);
  },
  onSelectedText: (value) => debugPrint('Selected: $value'),
  onError: (error) => debugPrint('${error.code}: ${error.message}'),
)
```

Analysis is cancelled when the URL changes or the native view unmounts; a late
result from an older image is discarded. Decode and analysis failures are
reported through `onError`. `onSelectedText` requires iOS 17 or later; on iOS
16 the native Live Text interactions still work, while that optional callback
is not available.

The package files were validated through Dart protocol tests and SDK typechecks.
Camera permission and live scanning require an eligible physical device and
were not exercised as part of this change.

Apple references: [DataScannerViewController](https://developer.apple.com/documentation/visionkit/datascannerviewcontroller),
[Scanning data with the camera](https://developer.apple.com/documentation/visionkit/scanning-data-with-the-camera),
[ImageAnalyzer](https://developer.apple.com/documentation/visionkit/imageanalyzer),
[ImageAnalysisInteraction](https://developer.apple.com/documentation/visionkit/imageanalysisinteraction).
