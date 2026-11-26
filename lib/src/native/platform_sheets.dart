import 'package:flutter/foundation.dart';

import 'node.dart';

/// Presents an HTTP(S) page in Apple's modal Safari interface.
///
/// Safari controls the browser chrome and privacy behavior. This is not an
/// embedded web view and does not expose page contents or navigation history.
class BloomNativeSafariSheet extends BloomNativeNode {
  BloomNativeSafariSheet({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required Uri url,
    required VoidCallback onDismiss,
    ValueChanged<Uri>? onInitialRedirect,
    ValueChanged<bool>? onInitialLoad,
  }) : super(
          type: 'platform.safariSheet',
          props: {'presented': isPresented, 'url': _httpUrl(url, 'url')},
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onInitialRedirect != null)
              'redirect': (value) {
                if (value is String) {
                  final uri = Uri.tryParse(value);
                  if (uri != null) onInitialRedirect(uri);
                }
              },
            if (onInitialLoad != null)
              'initialLoad': (value) {
                if (value is bool) onInitialLoad(value);
              },
          },
        );
}

/// Presents the native Contacts picker. Only the selected contact is returned;
/// this does not read the app's Contacts database or require Contacts access.
class BloomNativeContactPicker extends BloomNativeNode {
  BloomNativeContactPicker({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required VoidCallback onDismiss,
    ValueChanged<Map<String, Object?>>? onSelected,
  }) : super(
          type: 'platform.contactPicker',
          props: {'presented': isPresented},
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onSelected != null)
              'select': (value) {
                if (value is Map) {
                  onSelected({
                    for (final entry in value.entries)
                      if (entry.key is String)
                        (entry.key as String): entry.value,
                  });
                }
              },
          },
        );
}

/// An attachment for [BloomNativeMailComposer]. The file is read while the
/// native composer is prepared; callers remain responsible for its lifecycle.
class BloomNativeMailAttachment {
  const BloomNativeMailAttachment({
    required this.fileUrl,
    required this.mimeType,
    String? fileName,
  }) : fileName = fileName ?? '';

  final Uri fileUrl;
  final String mimeType;
  final String fileName;

  Map<String, Object?> toMap() {
    if (!fileUrl.isScheme('file') ||
        !fileUrl.isAbsolute ||
        fileUrl.host.isNotEmpty ||
        !fileUrl.toString().startsWith('file:///') ||
        !fileUrl.path.startsWith('/')) {
      throw ArgumentError.value(
        fileUrl,
        'fileUrl',
        'Mail attachments require an absolute local file URL.',
      );
    }
    if (mimeType.trim().isEmpty) {
      throw ArgumentError.value(mimeType, 'mimeType', 'Must not be empty.');
    }
    final name = fileName.isEmpty ? fileUrl.pathSegments.last : fileName;
    if (name.isEmpty) {
      throw ArgumentError.value(fileName, 'fileName', 'Must not be empty.');
    }
    return {
      'path': fileUrl.toFilePath(),
      'mimeType': mimeType,
      'fileName': name
    };
  }
}

/// Presents Apple's mail composer after checking that Mail is configured.
/// Completion reports the native composer outcome; this API never sends mail
/// without the user pressing Send in the system interface.
class BloomNativeMailComposer extends BloomNativeNode {
  BloomNativeMailComposer({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    String subject = '',
    String body = '',
    bool isHtml = false,
    List<String> recipients = const [],
    List<BloomNativeMailAttachment> attachments = const [],
    required VoidCallback onDismiss,
    ValueChanged<String>? onResult,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'platform.mailComposer',
          props: {
            'presented': isPresented,
            'subject': subject,
            'body': body,
            'isHtml': isHtml,
            'recipients': _strings(recipients, 'recipients'),
            'attachments': [for (final item in attachments) item.toMap()],
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onResult != null)
              'result': (value) {
                if (value is String) onResult(value);
              },
            if (onError != null) 'error': (value) => onError(_map(value)),
          },
        );
}

/// Presents Apple's SMS/iMessage composer after checking device capability.
/// The user chooses whether to send; this node never sends messages itself.
class BloomNativeMessageComposer extends BloomNativeNode {
  BloomNativeMessageComposer({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    String body = '',
    List<String> recipients = const [],
    String? subject,
    required VoidCallback onDismiss,
    ValueChanged<String>? onResult,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'platform.messageComposer',
          props: {
            'presented': isPresented,
            'body': body,
            'recipients': _strings(recipients, 'recipients'),
            if (subject != null) 'subject': subject,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onResult != null)
              'result': (value) {
                if (value is String) onResult(value);
              },
            if (onError != null) 'error': (value) => onError(_map(value)),
          },
        );
}

/// Presents the native Calendar event editor for a new event.
///
/// On iOS 17 and later Apple's editor can create the event without granting
/// the containing app Calendar access or adding a Calendar usage string. On
/// older releases the app requests legacy Calendar access and the host must
/// include `NSCalendarsUsageDescription`. The event is saved only if the user
/// confirms in Apple's editor.
class BloomNativeEventEditor extends BloomNativeNode {
  BloomNativeEventEditor({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    String title = '',
    String notes = '',
    String location = '',
    required DateTime startDate,
    required DateTime endDate,
    bool isAllDay = false,
    required VoidCallback onDismiss,
    ValueChanged<Map<String, Object?>>? onResult,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'platform.eventEditor',
          props: {
            'presented': isPresented,
            'title': title,
            'notes': notes,
            'location': location,
            'startDate': startDate.millisecondsSinceEpoch,
            'endDate': endDate.millisecondsSinceEpoch,
            'isAllDay': isAllDay,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onResult != null) 'result': (value) => onResult(_map(value)),
            if (onError != null) 'error': (value) => onError(_map(value)),
          },
        ) {
    if (!endDate.isAfter(startDate)) {
      throw ArgumentError('Event endDate must be later than startDate.');
    }
  }
}

/// Displays an existing native Calendar event by identifier.
///
/// Reading the event requires full Calendar access. The native view requests
/// it only when needed and reports a denied/missing-usage-description error.
class BloomNativeEventViewer extends BloomNativeNode {
  BloomNativeEventViewer({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    required String eventIdentifier,
    required VoidCallback onDismiss,
    ValueChanged<Map<String, Object?>>? onError,
  }) : super(
          type: 'platform.eventViewer',
          props: {
            'presented': isPresented,
            'eventIdentifier': _nonEmpty(eventIdentifier, 'eventIdentifier'),
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onError != null) 'error': (value) => onError(_map(value)),
          },
        );
}

String _httpUrl(Uri uri, String name) {
  if ((uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
    throw ArgumentError.value(uri, name, 'Use an absolute HTTP or HTTPS URL.');
  }
  return uri.toString();
}

List<String> _strings(List<String> values, String name) {
  if (values.any((value) => value.trim().isEmpty)) {
    throw ArgumentError.value(values, name, 'Entries must not be empty.');
  }
  return List.unmodifiable(values);
}

String _nonEmpty(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be empty.');
  }
  return value;
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String) (entry.key as String): entry.value,
  };
}
