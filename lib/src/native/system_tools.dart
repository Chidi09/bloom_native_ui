import 'package:flutter/foundation.dart';

import 'node.dart';

@immutable
sealed class BloomNativePrintSource {
  const BloomNativePrintSource();

  Map<String, Object?> toMap();
}

/// A local PDF or raster image to send to Apple's print formatter.
@immutable
class BloomNativePrintFile extends BloomNativePrintSource {
  const BloomNativePrintFile(this.fileUrl);

  final Uri fileUrl;

  @override
  Map<String, Object?> toMap() {
    if (fileUrl.scheme != 'file' ||
        !fileUrl.isAbsolute ||
        fileUrl.host.isNotEmpty ||
        !fileUrl.path.startsWith('/')) {
      throw ArgumentError.value(
        fileUrl,
        'fileUrl',
        'Printing requires an absolute local file URL.',
      );
    }
    final extension = fileUrl.pathSegments.isEmpty
        ? ''
        : fileUrl.pathSegments.last.split('.').last.toLowerCase();
    if (!const {'pdf', 'png', 'jpg', 'jpeg'}.contains(extension)) {
      throw ArgumentError.value(
        fileUrl,
        'fileUrl',
        'Print files must be PDF, PNG, or JPEG.',
      );
    }
    return {'kind': 'file', 'path': fileUrl.toFilePath()};
  }
}

/// A self-contained HTML fragment printed with UIPrintFormatter.
///
/// The native renderer strips active content, remote resources, and all
/// attributes before creating Apple's formatter. Use inline markup only.
@immutable
class BloomNativePrintHtml extends BloomNativePrintSource {
  const BloomNativePrintHtml(this.html);

  final String html;

  @override
  Map<String, Object?> toMap() {
    if (html.trim().isEmpty || html.length > 1000000) {
      throw ArgumentError.value(
        html.length,
        'html',
        'HTML must contain content and be at most 1 MB.',
      );
    }
    return {'kind': 'html', 'html': html};
  }
}

@immutable
class BloomNativePrintResult {
  const BloomNativePrintResult({
    required this.requestId,
    required this.completed,
  });

  final String requestId;
  final bool completed;

  static BloomNativePrintResult? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['completed'] is! bool) {
      return null;
    }
    return BloomNativePrintResult(
      requestId: value['requestId'] as String,
      completed: value['completed'] as bool,
    );
  }
}

@immutable
class BloomNativeWalletPassDismissal {
  const BloomNativeWalletPassDismissal({required this.requestId});

  final String requestId;

  static BloomNativeWalletPassDismissal? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty) {
      return null;
    }
    return BloomNativeWalletPassDismissal(
      requestId: value['requestId'] as String,
    );
  }
}

enum BloomNativeMediaAuthorizationStatus {
  notDetermined,
  restricted,
  denied,
  authorized,
  unknown,
}

@immutable
class BloomNativeMediaAuthorization {
  const BloomNativeMediaAuthorization({
    required this.requestId,
    required this.status,
  });

  final String requestId;
  final BloomNativeMediaAuthorizationStatus status;

  static BloomNativeMediaAuthorization? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['status'] is! String) {
      return null;
    }
    final statuses = BloomNativeMediaAuthorizationStatus.values
        .where((status) => status.name == value['status']);
    if (statuses.isEmpty) return null;
    return BloomNativeMediaAuthorization(
      requestId: value['requestId'] as String,
      status: statuses.single,
    );
  }
}

@immutable
class BloomNativeMediaItem {
  const BloomNativeMediaItem({
    required this.persistentId,
    required this.mediaType,
    this.title,
    this.artist,
    this.albumTitle,
    this.durationSeconds,
  });

  /// Decimal string preserves the full unsigned MPMediaEntityPersistentID.
  final String persistentId;
  final String mediaType;
  final String? title;
  final String? artist;
  final String? albumTitle;
  final double? durationSeconds;

  static BloomNativeMediaItem? tryParse(Object? value) {
    if (value is! Map ||
        value['persistentId'] is! String ||
        !RegExp(r'^\d+$').hasMatch(value['persistentId'] as String) ||
        value['mediaType'] is! String) {
      return null;
    }
    for (final key in ['title', 'artist', 'albumTitle']) {
      if (value[key] != null && value[key] is! String) return null;
    }
    if (value['durationSeconds'] != null &&
        (value['durationSeconds'] is! num ||
            !(value['durationSeconds'] as num).toDouble().isFinite)) {
      return null;
    }
    return BloomNativeMediaItem(
      persistentId: value['persistentId'] as String,
      mediaType: value['mediaType'] as String,
      title: value['title'] as String?,
      artist: value['artist'] as String?,
      albumTitle: value['albumTitle'] as String?,
      durationSeconds: (value['durationSeconds'] as num?)?.toDouble(),
    );
  }
}

@immutable
class BloomNativeMediaSelection {
  const BloomNativeMediaSelection({
    required this.requestId,
    required this.items,
  });

  final String requestId;
  final List<BloomNativeMediaItem> items;

  static BloomNativeMediaSelection? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['items'] is! List) {
      return null;
    }
    final items = <BloomNativeMediaItem>[];
    for (final item in value['items'] as List) {
      final parsed = BloomNativeMediaItem.tryParse(item);
      if (parsed == null) return null;
      items.add(parsed);
    }
    return BloomNativeMediaSelection(
      requestId: value['requestId'] as String,
      items: List.unmodifiable(items),
    );
  }
}

@immutable
class BloomNativeSystemToolError {
  const BloomNativeSystemToolError({
    required this.requestId,
    required this.code,
    required this.message,
    this.cancelled = false,
  });

  final String requestId;
  final String code;
  final String message;
  final bool cancelled;

  static BloomNativeSystemToolError? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['code'] is! String ||
        (value['code'] as String).isEmpty ||
        value['message'] is! String ||
        (value['cancelled'] != null && value['cancelled'] is! bool)) {
      return null;
    }
    return BloomNativeSystemToolError(
      requestId: value['requestId'] as String,
      code: value['code'] as String,
      message: value['message'] as String,
      cancelled: value['cancelled'] == true,
    );
  }
}

/// Opens Apple's print options only after this button is tapped.
class BloomNativePrintButton extends BloomNativeNode {
  BloomNativePrintButton({
    super.key,
    required String requestId,
    required BloomNativePrintSource source,
    String title = 'Print',
    String jobName = 'Document',
    bool enabled = true,
    ValueChanged<BloomNativePrintResult>? onFinished,
    ValueChanged<BloomNativeSystemToolError>? onError,
  }) : super(
          type: 'systemTools.print',
          props: {
            'requestId': _nonEmpty(requestId, 'requestId'),
            'source': source.toMap(),
            'title': _nonEmpty(title, 'title'),
            'jobName': _nonEmpty(jobName, 'jobName'),
            'enabled': enabled,
          },
          events: {
            if (onFinished != null)
              'finished': (value) {
                final result = BloomNativePrintResult.tryParse(value);
                if (result != null) onFinished(result);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeSystemToolError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        );
}

/// Offers a local, signed `.pkpass` to Wallet after a user tap.
class BloomNativeAddWalletPassButton extends BloomNativeNode {
  BloomNativeAddWalletPassButton({
    super.key,
    required String requestId,
    required Uri passFileUrl,
    String title = 'Add to Wallet',
    bool enabled = true,
    ValueChanged<BloomNativeWalletPassDismissal>? onDismiss,
    ValueChanged<BloomNativeSystemToolError>? onError,
  }) : super(
          type: 'systemTools.addWalletPass',
          props: {
            'requestId': _nonEmpty(requestId, 'requestId'),
            'path': _localFile(passFileUrl, '.pkpass'),
            'title': _nonEmpty(title, 'title'),
            'enabled': enabled,
          },
          events: {
            if (onDismiss != null)
              'dismissed': (value) {
                final result = BloomNativeWalletPassDismissal.tryParse(value);
                if (result != null) onDismiss(result);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeSystemToolError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        );
}

/// Opens Apple's media library picker after the user taps this button.
class BloomNativeMediaPickerButton extends BloomNativeNode {
  BloomNativeMediaPickerButton({
    super.key,
    required String requestId,
    String title = 'Choose music',
    bool allowsPickingMultipleItems = true,
    bool enabled = true,
    ValueChanged<BloomNativeMediaAuthorization>? onAuthorization,
    ValueChanged<BloomNativeMediaSelection>? onSelection,
    ValueChanged<BloomNativeSystemToolError>? onError,
  }) : super(
          type: 'systemTools.mediaPicker',
          props: {
            'requestId': _nonEmpty(requestId, 'requestId'),
            'title': _nonEmpty(title, 'title'),
            'allowsPickingMultipleItems': allowsPickingMultipleItems,
            'enabled': enabled,
          },
          events: {
            if (onAuthorization != null)
              'authorization': (value) {
                final status = BloomNativeMediaAuthorization.tryParse(value);
                if (status != null) onAuthorization(status);
              },
            if (onSelection != null)
              'selection': (value) {
                final selection = BloomNativeMediaSelection.tryParse(value);
                if (selection != null) onSelection(selection);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeSystemToolError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        );
}

@immutable
class BloomNativeBroadcastPickerTap {
  const BloomNativeBroadcastPickerTap({required this.requestId});

  final String requestId;

  static BloomNativeBroadcastPickerTap? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty) {
      return null;
    }
    return BloomNativeBroadcastPickerTap(
        requestId: value['requestId'] as String);
  }
}

@immutable
class BloomNativeScreenCaptureState {
  const BloomNativeScreenCaptureState({
    required this.requestId,
    required this.isCaptured,
  });

  final String requestId;

  /// Whether iOS currently captures or mirrors the screen containing the
  /// broadcast picker. This can include screen recording and AirPlay; it does
  /// not identify a ReplayKit broadcast extension's upload state.
  final bool isCaptured;

  static BloomNativeScreenCaptureState? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['isCaptured'] is! bool) {
      return null;
    }
    return BloomNativeScreenCaptureState(
      requestId: value['requestId'] as String,
      isCaptured: value['isCaptured'] as bool,
    );
  }
}

/// Displays ReplayKit's system broadcast picker; it never starts a broadcast
/// from Dart. [onScreenCaptureChanged] reports iOS screen capture or mirroring
/// for the picker’s display, which may include recording or AirPlay and is not
/// the upload extension's broadcast lifecycle.
class BloomNativeBroadcastPicker extends BloomNativeNode {
  BloomNativeBroadcastPicker({
    super.key,
    required String requestId,
    String? preferredExtension,
    bool showsMicrophoneButton = true,
    bool enabled = true,
    ValueChanged<BloomNativeBroadcastPickerTap>? onPickerTap,
    ValueChanged<BloomNativeScreenCaptureState>? onScreenCaptureChanged,
  }) : super(
          type: 'systemTools.broadcastPicker',
          props: {
            'requestId': _nonEmpty(requestId, 'requestId'),
            'preferredExtension': _bundleIdentifier(preferredExtension),
            'showsMicrophoneButton': showsMicrophoneButton,
            'enabled': enabled,
          },
          events: {
            if (onPickerTap != null)
              'pickerTap': (value) {
                final tap = BloomNativeBroadcastPickerTap.tryParse(value);
                if (tap != null) onPickerTap(tap);
              },
            if (onScreenCaptureChanged != null)
              'screenCaptureChanged': (value) {
                final state = BloomNativeScreenCaptureState.tryParse(value);
                if (state != null) onScreenCaptureChanged(state);
              },
          },
        );
}

String _nonEmpty(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be empty.');
  }
  return value;
}

String _localFile(Uri uri, String extension) {
  if (uri.scheme != 'file' ||
      !uri.isAbsolute ||
      uri.host.isNotEmpty ||
      !uri.path.startsWith('/') ||
      !uri.path.toLowerCase().endsWith(extension)) {
    throw ArgumentError.value(
      uri,
      'fileUrl',
      'Expected an absolute local $extension file URL.',
    );
  }
  return uri.toFilePath();
}

String? _bundleIdentifier(String? value) {
  if (value == null) return null;
  final labels = value.split('.');
  if (labels.length < 2 ||
      labels.any(
        (label) =>
            label.isEmpty ||
            !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(label) ||
            label.startsWith('-') ||
            label.endsWith('-'),
      )) {
    throw ArgumentError.value(
      value,
      'preferredExtension',
      'Expected a broadcast extension bundle identifier.',
    );
  }
  return value;
}
