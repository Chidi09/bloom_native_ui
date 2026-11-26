# Native 3D Charts on iOS

`BloomNativeChart3D` is backed by the public Swift Charts `Chart3D` API and is
available on iOS 26 and later. It is a separate node from `BloomNativeChart`,
so the existing numeric 2D chart API and renderer remain intact. On older iOS
releases the native tree shows an availability message and reports a typed
`BloomNativeAvailabilityIssue` when `onUnavailable` is provided.

## Numeric marks and controls

`BloomNativeChart3DDatum` accepts finite x, y, and z coordinates in the range
±1e12, plus point, rule, or rectangle marks and an optional series. These are
the 3D marks declared by the installed iOS 26.5 Charts SDK. It has no public 3D
line mark, so this wrapper does not reinterpret a line as a collection of
points. `BloomNativeChart3D` requires an accessibility label. All three axes
can show labels and be hidden; optional finite ascending domains constrain
each dimension. A native legend is
available for series. Camera projection uses Swift Charts automatic,
perspective, or orthographic modes. `cameraPreset` supports the SDK's default,
front, back, top, bottom, left, and right poses. For full control,
`BloomNativeChart3DCameraPose` takes any finite azimuth and inclination in
degrees. Pass it as `cameraPose` and use `onCameraPoseChanged` to receive the
native binding's full angles.

Swift Charts exposes `chart3DPose(_:)` as a binding. When a user rotates the
native chart, the wrapper reports azimuth and inclination through
`onCameraPoseChanged`, including intermediate custom poses. Without a callback,
the view still keeps native camera rotation across unrelated tree updates.

## Surface plots

The wrapper can render a native `SurfacePlot` from a complete regular grid of
`BloomNativeChart3DSurfaceSample` values. Each sample gives a height `y` at an
`(x, z)` coordinate. The grid must contain 2 or more unique values on each
horizontal axis, have every coordinate pair exactly once, contain no more than
256 finite samples, and remain within ±1e12. Explicit axis domains follow the
same finite ±1e12 bound and must be ascending. Native Charts asks a function for
heights, so the Swift view constructs that function from the validated grid by
bilinear interpolation; requests beyond the grid are clamped to its boundary.
This uses native `SurfacePlot` with bilinear interpolation across the supplied
grid. Surface data and discrete marks can be combined in one native `Chart3D`;
for example, show observed points over an interpolated surface.

## Example

```dart
BloomNativeChart3D(
  accessibilityLabel: 'Sampled terrain',
  xAxisLabel: 'East',
  yAxisLabel: 'Elevation',
  zAxisLabel: 'North',
  cameraProjection: BloomNativeChart3DCameraProjection.perspective,
  cameraPose: BloomNativeChart3DCameraPose(
    azimuthDegrees: 25,
    inclinationDegrees: 35,
  ),
  data: [
    BloomNativeChart3DDatum(
      mark: BloomNativeChart3DMarkKind.point,
      x: 10,
      y: 145,
      z: 20,
      series: 'Ridge',
    ),
  ],
  onCameraPoseChanged: (pose) => setState(() => selectedPose = pose),
)
```

Surface data can be built as a 2×2 or denser complete grid, with no more than
256 samples. Surface values and mark coordinates are all checked in Dart; the
Swift view repeats finite and size checks before giving data to Swift Charts.
