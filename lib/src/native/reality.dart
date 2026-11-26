import 'package:flutter/foundation.dart';

import 'components.dart' show BloomNativeAvailabilityIssue;
import 'node.dart';

/// Embeds a native RealityKit 3D scene via SwiftUI `RealityView` (iOS 18+).
///
/// Provide either [assetName] (a `.usdz` or `.reality` resource in the app
/// bundle) or a local `file://` [modelUrl].
class BloomNativeRealityView extends BloomNativeNode {
  BloomNativeRealityView({
    super.key,
    String? assetName,
    Uri? modelUrl,
    bool allowsCameraControls = true,
    double? scale,
    ValueChanged<String>? onEntityTapped,
    VoidCallback? onLoaded,
    ValueChanged<Map<String, Object?>>? onError,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'system.realityView',
          props: {
            if (assetName != null) 'assetName': assetName,
            if (modelUrl != null) 'modelUrl': modelUrl.toString(),
            'allowsCameraControls': allowsCameraControls,
            if (scale != null) 'scale': scale,
            'hasUnavailableHandler': onUnavailable != null,
          },
          events: {
            if (onEntityTapped != null)
              'tap': (value) {
                if (value is String) onEntityTapped(value);
              },
            if (onLoaded != null) 'loaded': (_) => onLoaded(),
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
    if ((assetName == null) == (modelUrl == null)) {
      throw ArgumentError('Provide exactly one of assetName or modelUrl.');
    }
    if (assetName != null && assetName.isEmpty) {
      throw ArgumentError.value(assetName, 'assetName', 'Must not be empty.');
    }
    if (modelUrl != null && !modelUrl.isScheme('file')) {
      throw ArgumentError.value(
          modelUrl, 'modelUrl', 'Must be a local file URL.');
    }
    if (scale != null && (!scale.isFinite || scale <= 0)) {
      throw ArgumentError.value(scale, 'scale', 'Must be finite and positive.');
    }
  }
}
