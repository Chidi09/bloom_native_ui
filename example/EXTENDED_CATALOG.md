# Extended native catalog

Run this example on an iOS 17 or later simulator or device. Swift Charts sector
marks and chart selection need iOS 17; the package itself still supports older
iOS versions and uses its normal fallback outside iOS.

From `packages/bloom_native_ui`:

```sh
/Users/oneremitengineeringiv/development/flutter/bin/flutter run \
  --no-pub -t example/lib/extended_catalog.dart
```

The app calls `BloomNativeUi.initialize()` and uses the package's public typed
APIs. On Android or desktop it displays a short iOS-only message.

## Runtime checks

- In **Components**, wait for the network image, expand and collapse the
  disclosure group, change the accent color, select multiple calendar dates,
  swipe between pages, open the context menu, and expand an outline row.
- Pull down on the Components list. The refresh indicator should remain active
  for about a second while Dart reports `isRefreshing: true`, then stop after
  Dart sets it back to false.
- Swipe the sample row to expose native actions. Verify selecting an action
  changes the status shown in the section header.
- Inspect the HealthKitUI Activity rings sample; it uses demo values supplied by
  Dart and does not read Health data or request Health permissions.
- In **Charts**, drag across the first chart and confirm the selected x value
  updates. Explore the native legend and VoiceOver labels, then inspect the
  donut chart built from sector marks.
- In **System**, select the Apple Park map pin, navigate the embedded WebKit
  page, and test AVKit playback. Choose one or more files and photos, then open
  the system share sheet. Install and clear Home Screen quick actions, then
  launch one from the app icon to see its callback update the status.
- Open and dismiss the System tab's NavigationStack detail route with both the
  native back gesture and the route button. Components and Charts keep their
  own native navigation bars while the tab bar stays at the root.

Web and video samples require network access. Photo picking, document picking,
and sharing use system UI; their callback results update the status text.
