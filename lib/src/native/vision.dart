import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativeDataScannerQuality { fast, balanced, accurate }

enum BloomNativeVisionItemType { text, barcode }

enum BloomNativeImageAnalysisType { text, machineReadableCode, visualLookUp }

enum BloomNativeImageInteractionType {
  automatic,
  automaticTextOnly,
  textSelection,
  dataDetectors,
  imageSubject,
  visualLookUp,
}

@immutable
class BloomNativeVisionPoint {
  const BloomNativeVisionPoint({required this.x, required this.y});

  final double x;
  final double y;

  static BloomNativeVisionPoint? tryParse(Object? value) {
    if (value is! Map || value['x'] is! num || value['y'] is! num) {
      return null;
    }
    final x = (value['x'] as num).toDouble();
    final y = (value['y'] as num).toDouble();
    if (!x.isFinite || !y.isFinite) return null;
    return BloomNativeVisionPoint(x: x, y: y);
  }
}

/// The four corners are measured in the VisionKit scanner view's point space.
@immutable
class BloomNativeVisionBounds {
  const BloomNativeVisionBounds({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final BloomNativeVisionPoint topLeft;
  final BloomNativeVisionPoint topRight;
  final BloomNativeVisionPoint bottomRight;
  final BloomNativeVisionPoint bottomLeft;

  static BloomNativeVisionBounds? tryParse(Object? value) {
    if (value is! Map) return null;
    final topLeft = BloomNativeVisionPoint.tryParse(value['topLeft']);
    final topRight = BloomNativeVisionPoint.tryParse(value['topRight']);
    final bottomRight = BloomNativeVisionPoint.tryParse(value['bottomRight']);
    final bottomLeft = BloomNativeVisionPoint.tryParse(value['bottomLeft']);
    if (topLeft == null ||
        topRight == null ||
        bottomRight == null ||
        bottomLeft == null) {
      return null;
    }
    return BloomNativeVisionBounds(
      topLeft: topLeft,
      topRight: topRight,
      bottomRight: bottomRight,
      bottomLeft: bottomLeft,
    );
  }
}

@immutable
class BloomNativeRecognizedItem {
  const BloomNativeRecognizedItem({
    required this.id,
    required this.type,
    this.text,
    this.barcodePayload,
    this.bounds,
  });

  /// VisionKit's stable UUID for one recognized item's on-camera lifetime.
  final String id;
  final BloomNativeVisionItemType type;
  final String? text;
  final String? barcodePayload;
  final BloomNativeVisionBounds? bounds;

  static BloomNativeRecognizedItem? tryParse(Object? value) {
    if (value is! Map || value['id'] is! String || value['type'] is! String) {
      return null;
    }
    final type = switch (value['type']) {
      'text' => BloomNativeVisionItemType.text,
      'barcode' => BloomNativeVisionItemType.barcode,
      _ => null,
    };
    if (type == null ||
        (value['text'] != null && value['text'] is! String) ||
        (value['barcodePayload'] != null &&
            value['barcodePayload'] is! String)) {
      return null;
    }
    final bounds = value['bounds'] == null
        ? null
        : BloomNativeVisionBounds.tryParse(value['bounds']);
    if (value['bounds'] != null && bounds == null) return null;
    if (type == BloomNativeVisionItemType.text && value['text'] is! String) {
      return null;
    }
    return BloomNativeRecognizedItem(
      id: value['id'] as String,
      type: type,
      text: value['text'] as String?,
      barcodePayload: value['barcodePayload'] as String?,
      bounds: bounds,
    );
  }
}

@immutable
class BloomNativeDataScannerAvailability {
  const BloomNativeDataScannerAvailability({
    required this.isSupported,
    required this.isAvailable,
  });

  final bool isSupported;
  final bool isAvailable;

  static BloomNativeDataScannerAvailability? tryParse(Object? value) {
    if (value is! Map ||
        value['isSupported'] is! bool ||
        value['isAvailable'] is! bool) {
      return null;
    }
    return BloomNativeDataScannerAvailability(
      isSupported: value['isSupported'] as bool,
      isAvailable: value['isAvailable'] as bool,
    );
  }
}

@immutable
class BloomNativeVisionError {
  const BloomNativeVisionError({required this.code, required this.message});

  final String code;
  final String message;

  static BloomNativeVisionError? tryParse(Object? value) {
    if (value is! Map ||
        value['code'] is! String ||
        value['message'] is! String) {
      return null;
    }
    return BloomNativeVisionError(
      code: value['code'] as String,
      message: value['message'] as String,
    );
  }
}

/// Controlled live camera scanner backed by VisionKit's DataScanner UI.
///
/// Set [isPresented] in response to an app action. The native scanner checks
/// device and camera availability, and the host must provide
/// `NSCameraUsageDescription` before it will present.
class BloomNativeDataScanner extends BloomNativeNode {
  BloomNativeDataScanner({
    super.key,
    required bool isPresented,
    bool recognizesText = true,
    bool recognizesBarcodes = true,
    BloomNativeDataScannerQuality quality =
        BloomNativeDataScannerQuality.balanced,
    bool recognizesMultipleItems = true,
    bool highFrameRateTrackingEnabled = true,
    bool pinchToZoomEnabled = true,
    bool guidanceEnabled = true,
    bool highlightingEnabled = true,
    ValueChanged<BloomNativeDataScannerAvailability>? onAvailabilityChanged,
    ValueChanged<String>? onPresented,
    ValueChanged<String>? onDismissed,
    ValueChanged<List<BloomNativeRecognizedItem>>? onAdded,
    ValueChanged<List<BloomNativeRecognizedItem>>? onUpdated,
    ValueChanged<List<BloomNativeRecognizedItem>>? onRemoved,
    ValueChanged<BloomNativeRecognizedItem>? onTapped,
    ValueChanged<BloomNativeVisionError>? onError,
  }) : super(
          type: 'vision.dataScanner',
          props: {
            'isPresented': isPresented,
            'recognizesText': recognizesText,
            'recognizesBarcodes': recognizesBarcodes,
            'quality': quality.name,
            'recognizesMultipleItems': recognizesMultipleItems,
            'highFrameRateTrackingEnabled': highFrameRateTrackingEnabled,
            'pinchToZoomEnabled': pinchToZoomEnabled,
            'guidanceEnabled': guidanceEnabled,
            'highlightingEnabled': highlightingEnabled,
          },
          events: {
            if (onAvailabilityChanged != null)
              'availability': (value) {
                final availability =
                    BloomNativeDataScannerAvailability.tryParse(value);
                if (availability != null) onAvailabilityChanged(availability);
              },
            if (onPresented != null)
              'presented': (value) {
                if (value is String) onPresented(value);
              },
            if (onDismissed != null)
              'dismissed': (value) {
                if (value is String) onDismissed(value);
              },
            if (onAdded != null)
              'added': (value) {
                final items = _recognizedItems(value);
                if (items != null) onAdded(items);
              },
            if (onUpdated != null)
              'updated': (value) {
                final items = _recognizedItems(value);
                if (items != null) onUpdated(items);
              },
            if (onRemoved != null)
              'removed': (value) {
                final items = _recognizedItems(value);
                if (items != null) onRemoved(items);
              },
            if (onTapped != null)
              'tapped': (value) {
                final item = BloomNativeRecognizedItem.tryParse(value);
                if (item != null) onTapped(item);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeVisionError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        ) {
    if (!recognizesText && !recognizesBarcodes) {
      throw ArgumentError(
          'Enable text recognition, barcode recognition, or both.');
    }
  }
}

@immutable
class BloomNativeImageAnalysisResult {
  const BloomNativeImageAnalysisResult({
    required this.transcript,
    required this.hasText,
    required this.hasMachineReadableCode,
    required this.hasVisualLookUp,
  });

  final String transcript;
  final bool hasText;
  final bool hasMachineReadableCode;
  final bool hasVisualLookUp;

  static BloomNativeImageAnalysisResult? tryParse(Object? value) {
    if (value is! Map ||
        value['transcript'] is! String ||
        value['hasText'] is! bool ||
        value['hasMachineReadableCode'] is! bool ||
        value['hasVisualLookUp'] is! bool) {
      return null;
    }
    return BloomNativeImageAnalysisResult(
      transcript: value['transcript'] as String,
      hasText: value['hasText'] as bool,
      hasMachineReadableCode: value['hasMachineReadableCode'] as bool,
      hasVisualLookUp: value['hasVisualLookUp'] as bool,
    );
  }
}

/// Displays an absolute local image with Apple's native Live Text overlay.
class BloomNativeImageAnalysis extends BloomNativeNode {
  BloomNativeImageAnalysis({
    super.key,
    required Uri fileURL,
    Set<BloomNativeImageAnalysisType> analysisTypes = const {
      BloomNativeImageAnalysisType.text,
      BloomNativeImageAnalysisType.machineReadableCode,
    },
    Set<BloomNativeImageInteractionType> interactionTypes = const {
      BloomNativeImageInteractionType.textSelection,
      BloomNativeImageInteractionType.dataDetectors,
    },
    ValueChanged<BloomNativeImageAnalysisResult>? onAnalysisCompleted,
    ValueChanged<String>? onSelectedText,
    ValueChanged<BloomNativeVisionError>? onError,
  }) : super(
          type: 'vision.imageAnalysis',
          props: {
            'url': fileURL.toString(),
            'analysisTypes': analysisTypes.map((type) => type.name).toList(),
            'interactionTypes':
                interactionTypes.map((type) => type.name).toList(),
          },
          events: {
            if (onAnalysisCompleted != null)
              'ready': (value) {
                final result = BloomNativeImageAnalysisResult.tryParse(value);
                if (result != null) onAnalysisCompleted(result);
              },
            if (onSelectedText != null)
              'textSelection': (value) {
                if (value is String) onSelectedText(value);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeVisionError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        ) {
    if (fileURL.scheme != 'file' ||
        fileURL.host.isNotEmpty ||
        !fileURL.path.startsWith('/')) {
      throw ArgumentError.value(
        fileURL,
        'fileURL',
        'Expected an absolute local file URL.',
      );
    }
    if (analysisTypes.isEmpty || interactionTypes.isEmpty) {
      throw ArgumentError(
        'Image analysis requires at least one analysis and interaction type.',
      );
    }
  }
}

List<BloomNativeRecognizedItem>? _recognizedItems(Object? value) {
  if (value is! List) return null;
  final items = <BloomNativeRecognizedItem>[];
  for (final item in value) {
    final parsed = BloomNativeRecognizedItem.tryParse(item);
    if (parsed == null) return null;
    items.add(parsed);
  }
  return List.unmodifiable(items);
}
