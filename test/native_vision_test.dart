import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/vision.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('data scanner serializes controlled configuration and typed callbacks',
      () {
    BloomNativeDataScannerAvailability? availability;
    final added = <BloomNativeRecognizedItem>[];
    final updated = <BloomNativeRecognizedItem>[];
    final removed = <BloomNativeRecognizedItem>[];
    BloomNativeRecognizedItem? tapped;
    final errors = <BloomNativeVisionError>[];
    String? presented;
    String? dismissed;
    final node = BloomNativeDataScanner(
      isPresented: true,
      quality: BloomNativeDataScannerQuality.accurate,
      recognizesMultipleItems: false,
      onAvailabilityChanged: (value) => availability = value,
      onPresented: (value) => presented = value,
      onDismissed: (value) => dismissed = value,
      onAdded: added.addAll,
      onUpdated: updated.addAll,
      onRemoved: removed.addAll,
      onTapped: (value) => tapped = value,
      onError: errors.add,
    );
    final tree = BloomNativeTree(node);
    final props = tree.root['props'] as Map;
    expect(tree.root['type'], 'vision.dataScanner');
    expect(props['isPresented'], isTrue);
    expect(props['recognizesText'], isTrue);
    expect(props['recognizesBarcodes'], isTrue);
    expect(props['quality'], 'accurate');
    expect(props['recognizesMultipleItems'], isFalse);
    expect(
      const StandardMessageCodec().decodeMessage(
        const StandardMessageCodec().encodeMessage(tree.root),
      ),
      tree.root,
    );

    const text = {
      'id': 'item-text',
      'type': 'text',
      'text': 'Bloom Native',
      'bounds': {
        'topLeft': {'x': 12, 'y': 20},
        'topRight': {'x': 130, 'y': 20},
        'bottomRight': {'x': 130, 'y': 42},
        'bottomLeft': {'x': 12, 'y': 42},
      },
    };
    const barcode = {
      'id': 'item-barcode',
      'type': 'barcode',
      'barcodePayload': 'https://example.com',
    };
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'availability',
        'value': {'isSupported': true, 'isAvailable': false},
      }),
      isTrue,
    );
    tree.dispatch({'id': 'root', 'name': 'presented', 'value': 'scan-1'});
    tree.dispatch({'id': 'root', 'name': 'dismissed', 'value': 'scan-1'});
    tree.dispatch({
      'id': 'root',
      'name': 'added',
      'value': [text, barcode],
    });
    tree.dispatch({
      'id': 'root',
      'name': 'updated',
      'value': [text]
    });
    tree.dispatch({
      'id': 'root',
      'name': 'removed',
      'value': [barcode]
    });
    tree.dispatch({'id': 'root', 'name': 'tapped', 'value': barcode});
    tree.dispatch({
      'id': 'root',
      'name': 'error',
      'value': {'code': 'scannerUnavailable', 'message': 'Camera denied'},
    });

    expect(availability?.isSupported, isTrue);
    expect(availability?.isAvailable, isFalse);
    expect(presented, 'scan-1');
    expect(dismissed, 'scan-1');
    expect(added.map((item) => item.id), ['item-text', 'item-barcode']);
    expect(added.first.type, BloomNativeVisionItemType.text);
    expect(added.first.text, 'Bloom Native');
    expect(added.first.bounds?.bottomRight.x, 130);
    expect(added.last.type, BloomNativeVisionItemType.barcode);
    expect(added.last.barcodePayload, 'https://example.com');
    expect(updated.single.id, 'item-text');
    expect(removed.single.id, 'item-barcode');
    expect(tapped?.barcodePayload, 'https://example.com');
    expect(errors.single.code, 'scannerUnavailable');
  });

  test('scanner rejects empty recognition configuration and malformed items',
      () {
    expect(
      () => BloomNativeDataScanner(
        isPresented: false,
        recognizesText: false,
        recognizesBarcodes: false,
      ),
      throwsArgumentError,
    );
    expect(
      BloomNativeRecognizedItem.tryParse({'id': 'bad', 'type': 'other'}),
      isNull,
    );
    expect(
      BloomNativeRecognizedItem.tryParse({
        'id': 'bad-bounds',
        'type': 'text',
        'text': 'Text',
        'bounds': {
          'topLeft': {'x': double.nan, 'y': 0}
        },
      }),
      isNull,
    );
    expect(
      BloomNativeDataScannerAvailability.tryParse(
        {'isSupported': true, 'isAvailable': 'yes'},
      ),
      isNull,
    );
  });

  test(
      'image analysis validates local URLs and routes native Live Text results',
      () {
    BloomNativeImageAnalysisResult? completed;
    String? selection;
    BloomNativeVisionError? error;
    final tree = BloomNativeTree(BloomNativeImageAnalysis(
      fileURL: Uri.file('/tmp/photo.jpg'),
      analysisTypes: const {
        BloomNativeImageAnalysisType.text,
        BloomNativeImageAnalysisType.machineReadableCode,
      },
      interactionTypes: const {
        BloomNativeImageInteractionType.textSelection,
        BloomNativeImageInteractionType.dataDetectors,
      },
      onAnalysisCompleted: (value) => completed = value,
      onSelectedText: (value) => selection = value,
      onError: (value) => error = value,
    ));
    final props = tree.root['props'] as Map;
    expect(tree.root['type'], 'vision.imageAnalysis');
    expect(props['url'], 'file:///tmp/photo.jpg');
    expect(props['analysisTypes'], ['text', 'machineReadableCode']);
    expect(props['interactionTypes'], ['textSelection', 'dataDetectors']);
    tree.dispatch({
      'id': 'root',
      'name': 'ready',
      'value': {
        'transcript': 'Open 10 Main Street',
        'hasText': true,
        'hasMachineReadableCode': false,
        'hasVisualLookUp': false,
      },
    });
    tree.dispatch({
      'id': 'root',
      'name': 'textSelection',
      'value': '10 Main Street',
    });
    tree.dispatch({
      'id': 'root',
      'name': 'error',
      'value': {'code': 'imageDecodeFailed', 'message': 'Image is invalid.'},
    });
    expect(completed?.transcript, 'Open 10 Main Street');
    expect(completed?.hasText, isTrue);
    expect(selection, '10 Main Street');
    expect(error?.code, 'imageDecodeFailed');

    expect(
      () => BloomNativeImageAnalysis(
        fileURL: Uri.https('example.com', '/photo.jpg'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeImageAnalysis(
        fileURL: Uri.file('/tmp/photo.jpg'),
        analysisTypes: const {},
      ),
      throwsArgumentError,
    );
  });
}
