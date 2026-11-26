import 'package:bloom_native_ui/src/native/documents.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PDF and PencilKit properties remain message-codec safe', () {
    final tree = BloomNativeTree(BloomNativeNode(type: 'column', children: [
      BloomNativePDFView(
        fileURL: Uri.file('/tmp/document.pdf'),
        initialPage: 2,
        page: 1,
        displayMode: BloomNativePDFDisplayMode.twoUpContinuous,
        displayDirection: BloomNativePDFDisplayDirection.horizontal,
        scaleFactor: 1.5,
      ),
      BloomNativePencilCanvas(
        drawingData: Uint8List.fromList([0, 1, 127, 255]),
        command: BloomNativePencilCommand.clear,
        commandRevision: 4,
      ),
      BloomNativeDocumentScanner(
        presented: true,
        content: BloomNativeNode(type: 'text', props: {'text': 'Scan'}),
      ),
    ]));

    final decoded = const StandardMessageCodec().decodeMessage(
      const StandardMessageCodec().encodeMessage(tree.root),
    );
    expect(decoded, tree.root);
    final children = tree.root['children'] as List;
    expect(children.map((node) => (node as Map)['type']), [
      'system.pdf',
      'system.pencilCanvas',
      'system.documentScanner',
    ]);
    expect(
      ((children[1] as Map)['props'] as Map)['drawingData'],
      [0, 1, 127, 255],
    );
    expect(((children[0] as Map)['props'] as Map)['page'], 1);
  });

  test('PDF callbacks decode page, count, scale, and errors by node identity',
      () {
    int? page;
    int? pageCount;
    double? scale;
    BloomNativeDocumentError? failure;
    final tree = BloomNativeTree(BloomNativePDFView(
      key: 'pdf',
      fileURL: Uri.file('/tmp/document.pdf'),
      onPageChanged: (value) => page = value,
      onPageCountChanged: (value) => pageCount = value,
      onScaleChanged: (value) => scale = value,
      onError: (value) => failure = value,
    ));

    expect(tree.dispatch({'id': 'root', 'name': 'page', 'value': 5}), isTrue);
    expect(
        tree.dispatch({'id': 'root', 'name': 'loaded', 'value': 12}), isTrue);
    expect(
        tree.dispatch({'id': 'root', 'name': 'scale', 'value': 1.75}), isTrue);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'error',
        'value': {'code': 'invalid_pdf', 'message': 'Could not open PDF.'},
      }),
      isTrue,
    );
    expect(page, 5);
    expect(pageCount, 12);
    expect(scale, 1.75);
    expect(failure?.code, 'invalid_pdf');

    expect(
      tree.dispatch({'id': 'root/k:missing', 'name': 'page', 'value': 1}),
      isFalse,
    );
  });

  test('PencilKit emits copied typed drawing bytes and one-shot commands', () {
    Uint8List? received;
    BloomNativeDocumentError? failure;
    final tree = BloomNativeTree(BloomNativePencilCanvas(
      key: 'canvas',
      drawingData: const [1, 2],
      onDrawingChanged: (value) => received = value,
      onError: (value) => failure = value,
    ));

    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'drawing',
        'value': Uint8List.fromList([3, 4, 5]),
      }),
      isTrue,
    );
    expect(received, Uint8List.fromList([3, 4, 5]));
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'error',
        'value': {'code': 'invalid_drawing', 'message': 'Bad drawing data.'},
      }),
      isTrue,
    );
    expect(failure?.code, 'invalid_drawing');
  });

  test('VisionKit scan results decode only complete page records', () {
    List<BloomNativeScannedPage>? pages;
    bool? presented;
    var cancelled = false;
    final tree = BloomNativeTree(BloomNativeDocumentScanner(
      key: 'scanner',
      presented: true,
      onScanned: (value) => pages = value,
      onCancelled: () => cancelled = true,
      onPresentedChanged: (value) => presented = value,
    ));

    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'scan',
        'value': [
          {
            'path': '/tmp/scan/page-0.jpg',
            'name': 'page-0.jpg',
            'pageIndex': 0
          },
          {
            'path': '/tmp/scan/page-1.jpg',
            'name': 'page-1.jpg',
            'pageIndex': 1
          },
        ],
      }),
      isTrue,
    );
    expect(pages?.map((page) => page.pageIndex), [0, 1]);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'scan',
        'value': [
          {
            'path': '/tmp/scan/page-0.jpg',
            'name': 'page-0.jpg',
            'pageIndex': 0
          },
          {'path': '/tmp/scan/invalid.jpg', 'name': 'invalid.jpg'},
        ],
      }),
      isTrue,
    );
    expect(pages?.length, 2);
    tree.dispatch({'id': 'root', 'name': 'cancel'});
    tree.dispatch({'id': 'root', 'name': 'presented', 'value': false});
    expect(cancelled, isTrue);
    expect(presented, isFalse);
  });

  test('document nodes reject invalid URLs, ranges, bytes, and commands', () {
    expect(
      () => BloomNativePDFView(fileURL: Uri.parse('https://example.com/a.pdf')),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePDFView(
        fileURL: Uri.file('/tmp/a.pdf'),
        minScaleFactor: 2,
        maxScaleFactor: 1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePDFView(
        fileURL: Uri.file('/tmp/a.pdf'),
        initialPage: -1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePDFView(
        fileURL: Uri.file('/tmp/a.pdf'),
        page: -1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePDFView(
        fileURL: Uri.file('/tmp/a.pdf'),
        minScaleFactor: 0,
        maxScaleFactor: 2,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePDFView(
        fileURL: Uri.file('/tmp/a.pdf'),
        minScaleFactor: 1,
        maxScaleFactor: 2,
        scaleFactor: 2.1,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePencilCanvas(drawingData: const [-1]),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePencilCanvas(
        command: BloomNativePencilCommand.undo,
        commandRevision: 0,
      ),
      throwsArgumentError,
    );
  });
}
