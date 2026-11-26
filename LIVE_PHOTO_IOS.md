# Native Live Photos on iOS

`BloomNativeLivePhoto` displays and plays a real iOS `PHLivePhotoView` from two
local files: the still image and its paired motion video. The resources must be
the original pair from the same Live Photo; Photos validates their metadata
while loading. The view uses the system Live Photo gesture and supports native
hint or full playback requests.

```dart
BloomNativeLivePhoto(
  photoURL: Uri.file('/path/to/IMG_1234.HEIC'),
  videoURL: Uri.file('/path/to/IMG_1234.MOV'),
  muted: true,
  contentMode: BloomNativeLivePhotoContentMode.aspectFill,
  playbackRevision: playbackRevision,
  playbackCommand: BloomNativeLivePhotoPlaybackCommand.hint,
  onLoadingChanged: (loading) {},
  onPlaybackEvent: (event) {},
  onError: (error) {},
)
```

`photoURL` and `videoURL` must be distinct absolute local `file:` URIs without a
host, query, or fragment. The native side also checks that both files exist.
HTTP URLs and Photos asset identifiers are not supported by this API. It loads
only the explicit file pair and does not look up a `PHAsset`, request Photos
permission, or enable library access. Use a document or app-owned file source
that supplies both original resource files.

Playback is command-driven. Increment `playbackRevision` to apply a new
`playbackCommand`; unchanged revisions are ignored across rebuilds. Commands
are `hint`, `full`, and `stop`. `PHLivePhotoView` exposes start and stop
operations; a new revision with `hint` or `full` starts playback again. The
system playback gesture remains available.

`onLoadingChanged` receives `true` while Photos creates the Live Photo and
`false` after its full result or an error. Photos may first supply a degraded
still-only result and then a full result. `onPlaybackEvent` receives typed
`began` and `ended` events from `PHLivePhotoViewDelegate`. `onError` receives
`{code, message}` for invalid or unreadable source URLs, request failures, and
invalid native commands.

The Swift implementation uses `PHLivePhoto.request(withResourceFileURLs:...)`
and cancels outstanding requests when source files change or the native view is
torn down. Availability is iOS 15+ for Bloom's package support; the underlying
Photos and PhotosUI Live Photo APIs are available earlier.
