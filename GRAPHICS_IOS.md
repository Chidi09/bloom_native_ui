# Native SwiftUI shapes and gradients

`BloomNativeGraphics` creates real SwiftUI shapes rather than drawing into a
`Canvas`. Its size and position come from the surrounding native layout nodes.
Fill and stroke styles are encoded in the native tree, so the model contains
only codec-safe numbers, strings, booleans, lists, and maps.

```dart
BloomNativeGraphics(
  shape: BloomNativeGraphicsShape.roundedRectangle,
  cornerRadius: 18,
  fill: BloomNativeLinearGradient(
    stops: [
      BloomNativeGradientStop(color: const Color(0xff725cff), location: 0),
      BloomNativeGradientStop(color: const Color(0xff31c8bd), location: 1),
    ],
  ),
  stroke: const BloomNativeMaterialStyle(BloomNativeMaterial.thin),
  lineWidth: 1,
  onUnavailable: (issue) => debugPrint(issue.message),
)
```

Supported shapes are circle, ellipse, rectangle, rounded rectangle, capsule,
and uneven rounded rectangle. Rounded corner styles are continuous or circular.
Stroke width, cap, and join can be set independently. Each shape needs a fill, a
stroke, or both.

Supported styles are ARGB colors, native materials (`ultraThin`, `thin`,
`regular`, `thick`, `ultraThick`, and `bar`), and linear, radial, angular, and
mesh gradients. Gradient stops need at least two colors, ordered locations in
the inclusive 0 to 1 range, and finite geometry. Linear-gradient unit points may
extend outside the unit square. Radial radii must be nonnegative and increasing.

Mesh gradients are limited to 2 through 8 rows and columns. Points and colors
must each contain exactly `width * height` entries. Mesh points use normalized
coordinates from 0 through 1. SwiftUI's native `MeshGradient` is used on iOS 18
and later; earlier iOS versions approximate it with a diagonal gradient from
the first to the last mesh color. If an `onUnavailable` callback is supplied,
the typed availability issue reports iOS 18 as the minimum for a mesh style.

Uneven rounded rectangles use SwiftUI's native shape on iOS 16 and later. iOS 15
uses a regular rounded rectangle with the largest requested corner radius.
The typed `onUnavailable` callback reports iOS 16 as the uneven-corner minimum
on iOS 15. If one node combines an uneven rounded rectangle with a mesh style,
it reports one issue with the highest minimum, iOS 18, while retaining both
documented visual fallbacks. Other shapes and listed gradient styles use native
SwiftUI ShapeStyle APIs on the package's iOS 15 deployment target.

The graphics API is exported by `package:bloom_native_ui/bloom_native_ui.dart`.
Place it inside `BloomNativeView` and size it with native `.frame(...)` modifiers.
No custom Swift registration is required. See `example/lib/ios26_catalog.dart`.
