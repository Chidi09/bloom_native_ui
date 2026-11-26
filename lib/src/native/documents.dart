import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativePDFDisplayMode {
  singlePage,
  singlePageContinuous,
  twoUp,
  twoUpContinuous,
}

enum BloomNativePDFDisplayDirection { vertical, horizontal }

/// A native PDFKit viewer for an absolute local PDF file URL.
class BloomNativePDFView extends BloomNativeNode {
  BloomNativePDFView({
    super.key,
    required Uri fileURL,
    int initialPage = 0,
    int? page,
    BloomNativePDFDisplayMode displayMode =
        BloomNativePDFDisplayMode.singlePageContinuous,
    BloomNativePDFDisplayDirection displayDirection =
        BloomNativePDFDisplayDirection.vertical,
    bool autoScales = true,
    double? scaleFactor,
    double minScaleFactor = 0.5,
    double maxScaleFactor = 4,
    bool displaysPageBreaks = true,
    ValueChanged<int>? onPageChanged,
    ValueChanged<int>? onPageCountChanged,
    ValueChanged<double>? onScaleChanged,
    ValueChanged<BloomNativeDocumentError>? onError,
  }) : super(type: 'system.pdf', props: {
          'url': fileURL.toString(),
          'initialPage': initialPage,
          'page': page,
          'displayMode': displayMode.name,
          'displayDirection': displayDirection.name,
          'autoScales': autoScales,
          'scaleFactor': scaleFactor,
          'minScaleFactor': minScaleFactor,
          'maxScaleFactor': maxScaleFactor,
          'displaysPageBreaks': displaysPageBreaks,
        }, events: {
          if (onPageChanged != null)
            'page': (value) {
              if (value is int && value >= 0) onPageChanged(value);
            },
          if (onPageCountChanged != null)
            'loaded': (value) {
              if (value is int && value >= 0) onPageCountChanged(value);
            },
          if (onScaleChanged != null)
            'scale': (value) {
              if (value is num && value.isFinite && value > 0) {
                onScaleChanged(value.toDouble());
              }
            },
          if (onError != null)
            'error': (value) {
              final error = BloomNativeDocumentError.fromValue(value);
              if (error != null) onError(error);
            },
        }) {
    if (fileURL.scheme != 'file' ||
        fileURL.host.isNotEmpty ||
        !fileURL.path.startsWith('/')) {
      throw ArgumentError.value(
        fileURL,
        'fileURL',
        'Expected an absolute local file URL.',
      );
    }
    if (initialPage < 0) {
      throw ArgumentError.value(initialPage, 'initialPage', 'Must be >= 0.');
    }
    if (page != null && page < 0) {
      throw ArgumentError.value(page, 'page', 'Must be >= 0.');
    }
    if (!minScaleFactor.isFinite ||
        !maxScaleFactor.isFinite ||
        minScaleFactor <= 0 ||
        maxScaleFactor < minScaleFactor ||
        (scaleFactor != null &&
            (!scaleFactor.isFinite ||
                scaleFactor < minScaleFactor ||
                scaleFactor > maxScaleFactor))) {
      throw ArgumentError('PDF scale factors must be finite and ordered.');
    }
  }
}

enum BloomNativePencilCommand { undo, redo, clear }

/// A PencilKit canvas. Drawing bytes are a PencilKit `PKDrawing` archive.
///
/// Changes are reported as `Uint8List` bytes. Without [onDrawingChanged], the
/// canvas is display-only. Increment [commandRevision] for each new command;
/// this lets native code apply the same command name more than once safely.
class BloomNativePencilCanvas extends BloomNativeNode {
  BloomNativePencilCanvas({
    super.key,
    List<int> drawingData = const [],
    bool allowsFingerDrawing = true,
    bool showsToolPicker = true,
    bool showsRuler = false,
    BloomNativePencilCommand? command,
    int commandRevision = 0,
    ValueChanged<Uint8List>? onDrawingChanged,
    ValueChanged<BloomNativeDocumentError>? onError,
  }) : super(type: 'system.pencilCanvas', props: {
          'drawingData': List<int>.unmodifiable(drawingData),
          'enabled': onDrawingChanged != null,
          'allowsFingerDrawing': allowsFingerDrawing,
          'showsToolPicker': showsToolPicker,
          'showsRuler': showsRuler,
          'command': command?.name,
          'commandRevision': commandRevision,
        }, events: {
          if (onDrawingChanged != null)
            'drawing': (value) {
              final bytes = _documentBytes(value);
              if (bytes != null) onDrawingChanged(bytes);
            },
          if (onError != null)
            'error': (value) {
              final error = BloomNativeDocumentError.fromValue(value);
              if (error != null) onError(error);
            },
        }) {
    if (drawingData.any((value) => value < 0 || value > 255)) {
      throw ArgumentError('Pencil drawing bytes must be between 0 and 255.');
    }
    if (commandRevision < 0 || (command != null && commandRevision == 0)) {
      throw ArgumentError(
        'Pencil command revisions must be positive and non-decreasing.',
      );
    }
  }
}

/// A scanned page saved in the host app's temporary directory.
class BloomNativeScannedPage {
  const BloomNativeScannedPage({
    required this.path,
    required this.name,
    required this.pageIndex,
  });

  final String path;
  final String name;
  final int pageIndex;

  static BloomNativeScannedPage? fromValue(Object? value) {
    if (value is! Map ||
        value['path'] is! String ||
        value['name'] is! String ||
        value['pageIndex'] is! int) {
      return null;
    }
    final pageIndex = value['pageIndex'] as int;
    if (pageIndex < 0) return null;
    return BloomNativeScannedPage(
      path: value['path'] as String,
      name: value['name'] as String,
      pageIndex: pageIndex,
    );
  }
}

/// A PDF, PencilKit, or document-scanner error returned by the native view.
class BloomNativeDocumentError {
  const BloomNativeDocumentError({required this.code, required this.message});

  final String code;
  final String message;

  static BloomNativeDocumentError? fromValue(Object? value) {
    if (value is! Map ||
        value['code'] is! String ||
        value['message'] is! String) {
      return null;
    }
    return BloomNativeDocumentError(
      code: value['code'] as String,
      message: value['message'] as String,
    );
  }
}

/// Presents Apple's VisionKit document camera and returns real scanned pages.
///
/// The iOS host app must include `NSCameraUsageDescription`. Scanned pages are
/// JPEG files in a unique temporary directory; copy them to app storage if they
/// need to outlive the temporary files. The presentation is controlled by
/// [presented], and callers should set it false from [onPresentedChanged].
class BloomNativeDocumentScanner extends BloomNativeNode {
  BloomNativeDocumentScanner({
    super.key,
    required bool presented,
    BloomNativeNode? content,
    ValueChanged<List<BloomNativeScannedPage>>? onScanned,
    VoidCallback? onCancelled,
    ValueChanged<bool>? onPresentedChanged,
    ValueChanged<BloomNativeDocumentError>? onError,
  }) : super(
          type: 'system.documentScanner',
          props: {'presented': presented},
          slots: {if (content != null) 'content': content},
          events: {
            if (onScanned != null)
              'scan': (value) {
                if (value is! List) return;
                final pages = value
                    .map(BloomNativeScannedPage.fromValue)
                    .whereType<BloomNativeScannedPage>()
                    .toList(growable: false);
                if (pages.isNotEmpty && pages.length == value.length) {
                  onScanned(pages);
                }
              },
            if (onCancelled != null) 'cancel': (_) => onCancelled(),
            if (onPresentedChanged != null)
              'presented': (value) {
                if (value is bool) onPresentedChanged(value);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeDocumentError.fromValue(value);
                if (error != null) onError(error);
              },
          },
        );
}

Uint8List? _documentBytes(Object? value) {
  if (value is Uint8List) return Uint8List.fromList(value);
  if (value is List &&
      value.every((item) => item is int && item >= 0 && item <= 255)) {
    return Uint8List.fromList(value.cast<int>());
  }
  return null;
}
