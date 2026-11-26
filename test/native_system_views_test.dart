import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/system_views.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native video configures PiP and routes typed lifecycle events', () {
    BloomNativePictureInPictureState? received;
    final node = BloomNativeVideo(
      url: Uri.parse('https://example.com/video.m3u8'),
      automaticallyStartsPictureInPicture: true,
      entersFullScreenWhenPlaybackBegins: true,
      requiresLinearPlayback: true,
      onPictureInPictureState: (state) => received = state,
    );
    expect(node.props['allowsPictureInPicture'], isTrue);
    expect(node.props['automaticallyStartsPictureInPicture'], isTrue);
    expect(node.props['requiresLinearPlayback'], isTrue);
    node.events['pictureInPicture']!('didStart');
    expect(received, BloomNativePictureInPictureState.didStart);
    node.events['pictureInPicture']!('bad-value');
    expect(received, BloomNativePictureInPictureState.didStart);
  });
  test('system nodes serialize only codec-safe props and omit callbacks', () {
    final root = BloomNativeShareSheet(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      items: [
        'Share this',
        {'url': 'https://example.com'}
      ],
      onDismiss: () {},
    );
    final tree = BloomNativeTree(root);
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(tree.root)),
      tree.root,
    );
    expect(tree.root['type'], 'system.shareSheet');
    expect(tree.root.containsKey('events'), isFalse);
    final child = ((tree.root['slots'] as Map)['content'] as Map);
    expect(child['type'], 'system.webView');
    expect((child['props'] as Map)['url'], 'https://example.com/');
  });

  test('typed system events reject values of the wrong shape', () {
    var navigation = '';
    var loading = false;
    final tree = BloomNativeTree(BloomNativeWebView(
      url: Uri.https('example.com', '/'),
      onNavigation: (value) => navigation = value.toString(),
      onLoadingChanged: (value) => loading = value,
    ));
    tree.dispatch({'id': 'root', 'name': 'navigation', 'value': 12});
    tree.dispatch({'id': 'root', 'name': 'loading', 'value': 'yes'});
    expect(navigation, isEmpty);
    expect(loading, isFalse);
    tree.dispatch({
      'id': 'root',
      'name': 'navigation',
      'value': 'https://example.com/next',
    });
    tree.dispatch({'id': 'root', 'name': 'loading', 'value': true});
    expect(navigation, 'https://example.com/next');
    expect(loading, isTrue);
  });

  test('video playback observation is opt-in and loop changes are serialized',
      () {
    final observed = BloomNativeVideo(
      url: Uri.https('example.com', '/movie.mp4'),
      autoplay: true,
      loop: true,
      onPlaybackState: (_) {},
    );
    final silent = BloomNativeVideo(
      url: Uri.https('example.com', '/movie.mp4'),
      loop: false,
    );

    expect(observed.props['observesPlayback'], isTrue);
    expect(observed.props['loop'], isTrue);
    expect(observed.props['autoplay'], isTrue);
    expect(silent.props['observesPlayback'], isFalse);
    expect(silent.props['loop'], isFalse);
    expect(silent.events, isEmpty);
  });

  test('map region events require valid numeric coordinates and deltas', () {
    final regions = <BloomNativeMapRegion>[];
    final tree = BloomNativeTree(BloomNativeMap(
      latitude: 0,
      longitude: 0,
      onRegionChanged: regions.add,
    ));
    tree.dispatch({
      'id': 'root',
      'name': 'region',
      'value': {
        'latitude': '1',
        'longitude': 2,
        'latitudeDelta': 3,
        'longitudeDelta': 4
      },
    });
    tree.dispatch({
      'id': 'root',
      'name': 'region',
      'value': {
        'latitude': 91,
        'longitude': 2,
        'latitudeDelta': 3,
        'longitudeDelta': 4
      },
    });
    expect(regions, isEmpty);
    tree.dispatch({
      'id': 'root',
      'name': 'region',
      'value': {
        'latitude': 1,
        'longitude': 2,
        'latitudeDelta': 3,
        'longitudeDelta': 4
      },
    });
    expect(regions, [
      const BloomNativeMapRegion(
        latitude: 1,
        longitude: 2,
        latitudeDelta: 3,
        longitudeDelta: 4,
      ),
    ]);
  });

  test('share sheet accepts only absolute local file URLs', () {
    final valid = BloomNativeShareSheet(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      items: [
        {'url': Uri.file('/tmp/report.pdf').toString()},
      ],
      onDismiss: () {},
    );
    expect(valid.props['items'], [
      {'url': 'file:///tmp/report.pdf'},
    ]);
    expect(
      () => BloomNativeShareSheet(
        child: BloomNativeWebView(url: Uri.https('example.com', '/')),
        isPresented: true,
        items: [
          {'url': 'file://remote-host/tmp/report.pdf'},
        ],
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
  });

  test('file selection events return only map-shaped records', () {
    final selected = <Map<String, Object?>>[];
    final tree = BloomNativeTree(BloomNativePhotoPicker(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      allowsMultiple: true,
      onPicked: selected.addAll,
      onDismiss: () {},
    ));
    tree.dispatch({
      'id': 'root',
      'name': 'pick',
      'value': [
        {
          'path': '/tmp/photo.jpg',
          'name': 'photo.jpg',
          'mimeType': 'image/jpeg'
        },
        'malformed',
      ],
    });
    expect(selected, [
      {'path': '/tmp/photo.jpg', 'name': 'photo.jpg', 'mimeType': 'image/jpeg'},
      {},
    ]);
  });

  test('invalid URLs, coordinates, annotation ids, and selection fail early',
      () {
    expect(
      () => BloomNativeWebView(url: Uri.parse('javascript:alert(1)')),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMap(latitude: 91, longitude: 0),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMap(
        latitude: 0,
        longitude: 0,
        annotations: const [
          BloomNativeMapAnnotation(id: 'same', latitude: 0, longitude: 0),
          BloomNativeMapAnnotation(id: 'same', latitude: 1, longitude: 1),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePhotoPicker(
        child: BloomNativeWebView(url: Uri.https('example.com', '/')),
        isPresented: false,
        selectionLimit: 2,
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeShareSheet(
        child: BloomNativeWebView(url: Uri.https('example.com', '/')),
        isPresented: false,
        items: [Object()],
        onDismiss: () {},
      ),
      throwsArgumentError,
    );
  });

  test('document, photo, and camera views require dismissal callbacks', () {
    final dismissed = <String>[];
    final doc = BloomNativeTree(BloomNativeDocumentPicker(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      onDismiss: () => dismissed.add('document'),
      onPicked: (_) {},
    ));
    final camera = BloomNativeTree(BloomNativeCamera(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      onDismiss: () => dismissed.add('camera'),
    ));
    final photo = BloomNativeTree(BloomNativePhotoPicker(
      child: BloomNativeWebView(url: Uri.https('example.com', '/')),
      isPresented: true,
      onDismiss: () => dismissed.add('photo'),
    ));
    doc.dispatch({'id': 'root', 'name': 'dismiss'});
    photo.dispatch({'id': 'root', 'name': 'dismiss'});
    camera.dispatch({'id': 'root', 'name': 'dismiss'});
    expect(dismissed, ['document', 'photo', 'camera']);
  });
}
