# Native Canvas on iOS

`BloomNativeCanvas` draws an ordered, declarative command list with SwiftUI's
native `Canvas` and `GraphicsContext`. It is useful for native charts, custom
decorative graphics, and other immediate-mode drawing that does not need an
independent Flutter renderer.

The Canvas must have finite, bounded space. Set `width` and `height`, or give
the enclosing `BloomNativeView` bounds through Flutter layout. Coordinates are
local points from the Canvas origin. The implementation runs on the package's
iOS 15 minimum and does not load remote image URLs.

```dart
BloomNativeCanvas(
  width: 240,
  height: 120,
  accessibilityLabel: 'Weekly activity',
  commands: [
    BloomNativeCanvasPathCommand(
      elements: [
        BloomNativeCanvasMoveTo(0, 100),
        BloomNativeCanvasLineTo(60, 72),
        BloomNativeCanvasQuadTo(
          controlX: 110,
          controlY: 20,
          x: 150,
          y: 55,
        ),
        BloomNativeCanvasCubicTo(
          control1X: 175,
          control1Y: 20,
          control2X: 205,
          control2Y: 92,
          x: 240,
          y: 12,
        ),
      ],
      strokeColor: const Color(0xff007aff),
      lineWidth: 3,
    ),
    BloomNativeCanvasSymbolCommand(
      name: 'circle.fill',
      x: 218,
      y: 0,
      width: 16,
      height: 16,
      color: const Color(0xff007aff),
    ),
  ],
)
```

## Commands and state

The command types draw paths, rectangles, ellipses, text, app-bundle images,
SF Symbols, or clear a rectangular area. Paths support move, line, quadratic
and cubic curves, and close. Fill and stroke colors use Flutter `Color` values;
path fill rules are non-zero or even-odd.

`BloomNativeCanvasGroup` scopes its affine transform, opacity, and optional clip
path to its own ordered children. Its graphics state is copied before the group
and discarded after it, so clipping and transforms do not affect sibling
commands. A clear command uses the clear blend mode for that one operation only.

Text uses a system font with an explicit point size and weight. Images refer to
an asset catalog name in the host app's main bundle; set `bundleIdentifier` for
a named resource bundle. Symbols use SF Symbols. Neither command can fetch a
network URL. Missing assets and symbols draw nothing.

The typed constructors reject non-finite geometry, negative sizes, malformed
paths, invalid transforms, out-of-range opacity, and oversized command trees.
The wire tree is capped at 2,048 commands/segments and 32 nested groups.
`opaque`, `colorMode`, and `rendersAsynchronously` map to the native Canvas
initializer. `accessibilityLabel` labels the Canvas as one accessible drawing;
individual drawn primitives are not separate accessibility elements.

The API is static and display-only. For interactive, pressure-aware drawing,
use `BloomNativePencilCanvas` (PencilKit); for accessible controls within the
drawing, compose controls next to the Canvas in the same native tree.
