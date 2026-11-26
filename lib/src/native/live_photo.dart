import 'package:flutter/foundation.dart';

import 'node.dart';

/// How a native Live Photo is cropped into its view.
enum BloomNativeLivePhotoContentMode { aspectFit, aspectFill }

/// A revisioned playback request. Increment [BloomNativeLivePhoto.playbackRevision]
/// when issuing a new command; rebuilding with the same revision does not replay it.
enum BloomNativeLivePhotoPlaybackCommand { hint, full, stop }

/// Native Live Photo playback lifecycle events.
enum BloomNativeLivePhotoPlaybackEvent { began, ended }

/// Displays and plays a Live Photo from its paired local still image and video.
///
/// [photoURL] and [videoURL] must be absolute `file:` URLs for the two original
/// resources that belong to the same Live Photo. The Photos framework validates
/// the pairing and metadata. This widget does not access the Photos library and
/// does not request Photos permission.
class BloomNativeLivePhoto extends BloomNativeNode {
  BloomNativeLivePhoto({
    super.key,
    required Uri photoURL,
    required Uri videoURL,
    bool muted = false,
    BloomNativeLivePhotoContentMode contentMode =
        BloomNativeLivePhotoContentMode.aspectFit,
    int playbackRevision = 0,
    BloomNativeLivePhotoPlaybackCommand playbackCommand =
        BloomNativeLivePhotoPlaybackCommand.stop,
    ValueChanged<bool>? onLoadingChanged,
    ValueChanged<BloomNativeLivePhotoPlaybackEvent>? onPlaybackEvent,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'system.livePhoto',
          props: {
            'photoURL': photoURL.toString(),
            'videoURL': videoURL.toString(),
            'muted': muted,
            'contentMode': contentMode.name,
            'playbackRevision': playbackRevision,
            'playbackCommand': playbackCommand.name,
          },
          events: {
            if (onLoadingChanged != null)
              'loading': (value) {
                if (value is bool) onLoadingChanged(value);
              },
            if (onPlaybackEvent != null)
              'playback': (value) {
                for (final event in BloomNativeLivePhotoPlaybackEvent.values) {
                  if (event.name == value) {
                    onPlaybackEvent(event);
                    break;
                  }
                }
              },
            if (onError != null)
              'error': (value) => onError(_livePhotoError(value)),
          },
        ) {
    _validateLivePhotoURL(photoURL, 'photoURL');
    _validateLivePhotoURL(videoURL, 'videoURL');
    if (photoURL == videoURL) {
      throw ArgumentError('Live Photo still and video URLs must be different.');
    }
    if (playbackRevision < 0) {
      throw ArgumentError.value(
        playbackRevision,
        'playbackRevision',
        'Must be zero or greater.',
      );
    }
    // Validate the full serialized shape at construction time.
    toMap();
  }
}

void _validateLivePhotoURL(Uri value, String name) {
  if (!value.isScheme('file') ||
      value.host.isNotEmpty ||
      !value.path.startsWith('/') ||
      value.hasQuery ||
      value.hasFragment) {
    throw ArgumentError.value(
      value,
      name,
      'Use an absolute local file URL without a host, query, or fragment.',
    );
  }
}

Map<String, Object?> _livePhotoError(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value != null)
        entry.key as String: entry.value,
  };
}
