import 'package:bloom_native_ui/src/native/live_photo.dart';
import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Live Photo serializes local paired sources and revisioned playback',
      () {
    final node = BloomNativeLivePhoto(
      photoURL: Uri.file('/tmp/IMG_1234.HEIC'),
      videoURL: Uri.file('/tmp/IMG_1234.MOV'),
      muted: true,
      contentMode: BloomNativeLivePhotoContentMode.aspectFill,
      playbackRevision: 3,
      playbackCommand: BloomNativeLivePhotoPlaybackCommand.full,
    );
    final tree = BloomNativeTree(node);
    final decoded = const StandardMessageCodec()
        .decodeMessage(const StandardMessageCodec().encodeMessage(tree.root));

    expect(decoded, tree.root);
    expect(tree.root['type'], 'system.livePhoto');
    expect(
        (tree.root['props'] as Map)['photoURL'], 'file:///tmp/IMG_1234.HEIC');
    expect((tree.root['props'] as Map)['videoURL'], 'file:///tmp/IMG_1234.MOV');
    expect((tree.root['props'] as Map)['muted'], isTrue);
    expect((tree.root['props'] as Map)['contentMode'], 'aspectFill');
    expect((tree.root['props'] as Map)['playbackRevision'], 3);
    expect((tree.root['props'] as Map)['playbackCommand'], 'full');
  });

  test('Live Photo events are decoded to typed loading, playback, and errors',
      () {
    var loading = false;
    final playback = <BloomNativeLivePhotoPlaybackEvent>[];
    final errors = <Map<String, Object?>>[];
    final tree = BloomNativeTree(BloomNativeLivePhoto(
      photoURL: Uri.file('/tmp/photo.heic'),
      videoURL: Uri.file('/tmp/photo.mov'),
      onLoadingChanged: (value) => loading = value,
      onPlaybackEvent: playback.add,
      onError: errors.add,
    ));

    tree.dispatch({'id': 'root', 'name': 'loading', 'value': true});
    tree.dispatch({'id': 'root', 'name': 'loading', 'value': 'true'});
    tree.dispatch({'id': 'root', 'name': 'playback', 'value': 'began'});
    tree.dispatch({'id': 'root', 'name': 'playback', 'value': 'unknown'});
    tree.dispatch({
      'id': 'root',
      'name': 'error',
      'value': {'code': 'live_photo_load_failed', 'message': 'Bad pair'}
    });

    expect(loading, isTrue);
    expect(playback, [BloomNativeLivePhotoPlaybackEvent.began]);
    expect(errors, [
      {'code': 'live_photo_load_failed', 'message': 'Bad pair'}
    ]);
  });

  test('Live Photo rejects remote, incomplete, and duplicate resource URLs',
      () {
    expect(
      () => BloomNativeLivePhoto(
        photoURL: Uri.parse('https://example.com/photo.heic'),
        videoURL: Uri.file('/tmp/photo.mov'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLivePhoto(
        photoURL: Uri.parse('file://remote/tmp/photo.heic'),
        videoURL: Uri.file('/tmp/photo.mov'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLivePhoto(
        photoURL: Uri.file('/tmp/photo.heic'),
        videoURL: Uri.file('/tmp/photo.heic'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLivePhoto(
        photoURL: Uri.file('/tmp/photo.heic').replace(query: 'not-a-resource'),
        videoURL: Uri.file('/tmp/photo.mov'),
      ),
      throwsArgumentError,
    );
  });

  test('Live Photo rejects negative playback revisions', () {
    expect(
      () => BloomNativeLivePhoto(
        photoURL: Uri.file('/tmp/photo.heic'),
        videoURL: Uri.file('/tmp/photo.mov'),
        playbackRevision: -1,
      ),
      throwsArgumentError,
    );
  });
}
