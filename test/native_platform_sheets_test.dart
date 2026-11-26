import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/platform_sheets.dart';
import 'package:bloom_native_ui/src/native/content.dart' show BloomNativeText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('platform sheet trees round-trip through the standard codec', () {
    final tree = BloomNativeTree(BloomNativeSafariSheet(
      child: BloomNativeText('child'),
      isPresented: true,
      url: Uri.https('example.com', '/terms'),
      onDismiss: () {},
    ));
    final codec = const StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(tree.root)), tree.root);
    expect(tree.root['type'], 'platform.safariSheet');
    expect(tree.root.containsKey('events'), isFalse);
    expect((tree.root['props'] as Map)['url'], 'https://example.com/terms');
  });

  test('contact selection and composer results validate event types', () {
    Map<String, Object?>? contact;
    String? result;
    final tree = BloomNativeTree(BloomNativeContactPicker(
      child: BloomNativeText('contacts'),
      isPresented: true,
      onDismiss: () {},
      onSelected: (value) => contact = value,
    ));
    tree.dispatch({'id': 'root', 'name': 'select', 'value': 'not a contact'});
    expect(contact, isNull);
    tree.dispatch({
      'id': 'root',
      'name': 'select',
      'value': {
        'givenName': 'Ada',
        'phoneNumbers': ['555-0100']
      },
    });
    expect(contact, {
      'givenName': 'Ada',
      'phoneNumbers': ['555-0100']
    });

    final composer = BloomNativeTree(BloomNativeMessageComposer(
      child: BloomNativeText('messages'),
      isPresented: true,
      recipients: const ['+15550100'],
      onDismiss: () {},
      onResult: (value) => result = value,
    ));
    composer.dispatch({'id': 'root', 'name': 'result', 'value': true});
    expect(result, isNull);
    composer.dispatch({'id': 'root', 'name': 'result', 'value': 'sent'});
    expect(result, 'sent');
  });

  test('mail attachments accept only local file URLs and codec-safe fields',
      () {
    final attachment = BloomNativeMailAttachment(
      fileUrl: Uri.file('/tmp/report.pdf'),
      mimeType: 'application/pdf',
    );
    final tree = BloomNativeTree(BloomNativeMailComposer(
      child: BloomNativeText('mail'),
      isPresented: true,
      attachments: [attachment],
      onDismiss: () {},
    ));
    expect(
      ((tree.root['props'] as Map)['attachments'] as List).single,
      {
        'path': '/tmp/report.pdf',
        'mimeType': 'application/pdf',
        'fileName': 'report.pdf',
      },
    );
    expect(
      () => BloomNativeMailAttachment(
        fileUrl: Uri.parse('file://remote/report.pdf'),
        mimeType: 'application/pdf',
      ).toMap(),
      throwsArgumentError,
    );
  });

  test('event editor serializes dates and rejects invalid intervals', () {
    final start = DateTime.utc(2026, 10, 23, 12);
    final end = start.add(const Duration(hours: 1));
    final tree = BloomNativeTree(BloomNativeEventEditor(
      child: BloomNativeText('calendar'),
      isPresented: false,
      title: 'Review',
      startDate: start,
      endDate: end,
      onDismiss: () {},
    ));
    final props = tree.root['props'] as Map;
    expect(props['startDate'], start.millisecondsSinceEpoch);
    expect(props['endDate'], end.millisecondsSinceEpoch);
    expect(
      () => BloomNativeEventEditor(
        child: BloomNativeText('calendar'),
        isPresented: true,
        startDate: end,
        endDate: start,
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
  });

  test('unsafe Safari URLs and empty event identifiers fail early', () {
    expect(
      () => BloomNativeSafariSheet(
        child: BloomNativeText('child'),
        isPresented: true,
        url: Uri.parse('javascript:alert(1)'),
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeEventViewer(
        child: BloomNativeText('child'),
        isPresented: true,
        eventIdentifier: ' ',
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
  });
}
