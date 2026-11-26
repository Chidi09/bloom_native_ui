import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/system_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('print nodes serialize local files and HTML as distinct sources', () {
    final file = BloomNativeTree(BloomNativePrintButton(
      requestId: 'print-file',
      source: BloomNativePrintFile(Uri.file('/tmp/report.pdf')),
      jobName: 'Quarterly report',
    )).root;
    expect(file['type'], 'systemTools.print');
    expect((file['props'] as Map)['source'], {
      'kind': 'file',
      'path': '/tmp/report.pdf',
    });

    final html = BloomNativeTree(BloomNativePrintButton(
      requestId: 'print-html',
      source: const BloomNativePrintHtml('<h1>Report</h1>'),
    )).root;
    const codec = StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(html)), html);
    expect((html['props'] as Map)['source'], {
      'kind': 'html',
      'html': '<h1>Report</h1>',
    });
  });

  test('Wallet, media picker, and broadcast nodes expose typed options', () {
    final pass = BloomNativeTree(BloomNativeAddWalletPassButton(
      requestId: 'wallet-pass-1',
      passFileUrl: Uri.file('/tmp/demo.pkpass'),
    )).root;
    expect(pass['type'], 'systemTools.addWalletPass');
    expect((pass['props'] as Map)['path'], '/tmp/demo.pkpass');

    final media = BloomNativeTree(BloomNativeMediaPickerButton(
      requestId: 'music-1',
      allowsPickingMultipleItems: false,
    )).root;
    expect(media['type'], 'systemTools.mediaPicker');
    expect((media['props'] as Map)['allowsPickingMultipleItems'], isFalse);

    final broadcast = BloomNativeTree(BloomNativeBroadcastPicker(
      requestId: 'broadcast-1',
      preferredExtension: 'dev.example.broadcast-upload',
      showsMicrophoneButton: false,
      onScreenCaptureChanged: (_) {},
    )).root;
    expect(broadcast['type'], 'systemTools.broadcastPicker');
    expect((broadcast['props'] as Map)['preferredExtension'],
        'dev.example.broadcast-upload');
    expect((broadcast['props'] as Map)['showsMicrophoneButton'], isFalse);
  });

  test(
      'system tool result parsers reject malformed events and parse valid data',
      () {
    expect(BloomNativePrintResult.tryParse({'requestId': 'r'}), isNull);
    expect(BloomNativeWalletPassDismissal.tryParse({'requestId': ''}), isNull);
    expect(
      BloomNativeSystemToolError.tryParse({
        'requestId': 'r',
        'code': 'failed',
        'message': 'failure',
        'cancelled': 'false',
      }),
      isNull,
    );
    expect(
      BloomNativeMediaItem.tryParse({
        'persistentId': '18446744073709551615',
        'mediaType': 'song',
        'title': 'Song',
        'durationSeconds': 24.5,
      })?.persistentId,
      '18446744073709551615',
    );
    expect(
      BloomNativeMediaSelection.tryParse({
        'requestId': 'music-1',
        'items': [
          {
            'persistentId': '123',
            'mediaType': 'song',
            'title': 'Song',
            'durationSeconds': double.nan,
          }
        ],
      }),
      isNull,
    );
    expect(
      BloomNativeMediaAuthorization.tryParse({
        'requestId': 'music-1',
        'status': 'restricted',
      })?.status,
      BloomNativeMediaAuthorizationStatus.restricted,
    );
    expect(
      BloomNativeBroadcastPickerTap.tryParse({'requestId': 'broadcast-1'})
          ?.requestId,
      'broadcast-1',
    );
    expect(
      BloomNativeScreenCaptureState.tryParse({
        'requestId': 'broadcast-1',
        'isCaptured': false,
      })?.isCaptured,
      isFalse,
    );
    expect(
      BloomNativeScreenCaptureState.tryParse({
        'requestId': 'broadcast-1',
        'isCaptured': 'false',
      }),
      isNull,
    );
  });

  test('system tool nodes reject unsafe URLs and empty required fields', () {
    expect(
      () =>
          BloomNativePrintFile(Uri.https('example.com', '/report.pdf')).toMap(),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePrintFile(Uri.file('/tmp/script.sh')).toMap(),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePrintHtml('').toMap(),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeAddWalletPassButton(
        requestId: 'pass',
        passFileUrl: Uri.file('/tmp/not-a-pass.pdf'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMediaPickerButton(requestId: ' '),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeBroadcastPicker(
        requestId: 'broadcast',
        preferredExtension: '',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeBroadcastPicker(
        requestId: 'broadcast',
        preferredExtension: 'not-a-bundle-identifier',
      ),
      throwsArgumentError,
    );
  });

  test('native events preserve ids and ignore malformed event values', () {
    BloomNativePrintResult? printed;
    BloomNativeMediaSelection? selected;
    BloomNativeScreenCaptureState? captureState;
    final printTree = BloomNativeTree(BloomNativePrintButton(
      requestId: 'p-1',
      source: BloomNativePrintFile(Uri.file('/tmp/a.png')),
      onFinished: (value) => printed = value,
    ));
    printTree.dispatch({
      'id': 'root',
      'name': 'finished',
      'value': {'requestId': 'p-1', 'completed': false},
    });
    expect(printed?.requestId, 'p-1');
    expect(printed?.completed, isFalse);

    final mediaTree = BloomNativeTree(BloomNativeMediaPickerButton(
      requestId: 'm-1',
      onSelection: (value) => selected = value,
    ));
    mediaTree.dispatch({
      'id': 'root',
      'name': 'selection',
      'value': {
        'requestId': 'm-1',
        'items': [
          {'persistentId': '42', 'mediaType': 'song'},
        ],
      },
    });
    expect(selected?.items.single.persistentId, '42');

    final broadcastTree = BloomNativeTree(BloomNativeBroadcastPicker(
      requestId: 'broadcast-2',
      onScreenCaptureChanged: (value) => captureState = value,
    ));
    expect(
      broadcastTree.dispatch({
        'id': 'root',
        'name': 'screenCaptureChanged',
        'value': {'requestId': 'broadcast-2', 'isCaptured': true},
      }),
      isTrue,
    );
    expect(captureState?.requestId, 'broadcast-2');
    expect(captureState?.isCaptured, isTrue);
  });
}
