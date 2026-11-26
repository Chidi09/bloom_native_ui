import 'package:flutter/foundation.dart';

import 'components.dart' show BloomNativeAvailabilityIssue;
import 'node.dart';

/// Presents Apple Intelligence Image Playground (`imagePlaygroundSheet`, iOS 18.1+).
///
/// Generated images are saved as temporary local files and returned via
/// [onCreated]. When Image Playground is unavailable on the host OS or device,
/// [onUnavailable] receives a typed [BloomNativeAvailabilityIssue].
class BloomNativeImagePlayground extends BloomNativeNode {
  BloomNativeImagePlayground({
    super.key,
    required BloomNativeNode child,
    required bool isPresented,
    List<String> concepts = const [],
    Uri? sourceImage,
    required VoidCallback onDismiss,
    ValueChanged<Uri>? onCreated,
    ValueChanged<Map<String, Object?>>? onError,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'system.imagePlayground',
          props: {
            'presented': isPresented,
            'concepts': List<String>.unmodifiable(concepts),
            if (sourceImage != null) 'sourceImage': sourceImage.toString(),
            'hasUnavailableHandler': onUnavailable != null,
          },
          slots: {'content': child},
          events: {
            'dismiss': (_) => onDismiss(),
            if (onCreated != null)
              'created': (value) {
                if (value is String) {
                  final uri = Uri.tryParse(value);
                  if (uri != null) onCreated(uri);
                }
              },
            if (onError != null)
              'error': (value) {
                if (value is Map) {
                  onError({
                    for (final entry in value.entries)
                      if (entry.key is String && entry.value != null)
                        entry.key as String: entry.value,
                  });
                }
              },
            if (onUnavailable != null)
              'unavailable': (value) {
                final issue = BloomNativeAvailabilityIssue.tryParse(value);
                if (issue != null) onUnavailable(issue);
              },
          },
        ) {
    if (sourceImage != null && !sourceImage.isScheme('file')) {
      throw ArgumentError.value(
          sourceImage, 'sourceImage', 'Must be a local file URL.');
    }
  }
}
