import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BloomNativeWebView encodes iOS 26 WebPage options and events', () {
    String? title;
    bool? findVisible;
    final tree = BloomNativeTree(
      BloomNativeWebView(
        url: Uri.parse('https://developer.apple.com'),
        findNavigatorPresented: true,
        contentBackgroundHidden: true,
        magnificationGesturesEnabled: false,
        linkPreviewsEnabled: false,
        onTitleChanged: (value) => title = value,
        onFindNavigatorChanged: (value) => findVisible = value,
      ),
    );
    final props = tree.root['props'] as Map;
    expect(props['findNavigatorPresented'], isTrue);
    expect(props['contentBackgroundHidden'], isTrue);
    expect(props['magnificationGesturesEnabled'], isFalse);
    expect(props['linkPreviewsEnabled'], isFalse);

    expect(
      tree.dispatch({'id': 'root', 'name': 'title', 'value': 'Apple Developer'}),
      isTrue,
    );
    expect(
      tree.dispatch({'id': 'root', 'name': 'findNavigator', 'value': false}),
      isTrue,
    );
    expect(title, 'Apple Developer');
    expect(findVisible, isFalse);
  });

  test('BloomNativeDocumentExporter validates local file URLs and dispatches export', () {
    expect(
      () => BloomNativeDocumentExporter(
        isPresented: true,
        urls: [],
        onDismiss: () {},
        child: BloomNativeText('Export'),
      ),
      throwsArgumentError,
    );

    List<Map<String, Object?>>? exported;
    final tree = BloomNativeTree(
      BloomNativeDocumentExporter(
        isPresented: true,
        urls: [Uri.file('/tmp/report.pdf')],
        onDismiss: () {},
        onExported: (files) => exported = files,
        child: BloomNativeText('Export'),
      ),
    );
    expect(tree.root['type'], 'system.documentExporter');
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'export',
        'value': [
          {'path': '/tmp/report.pdf', 'name': 'report.pdf'}
        ],
      }),
      isTrue,
    );
    expect(exported?.single['name'], 'report.pdf');
  });

  test('Toolbar sharedBackgroundVisibility, minimizeBehavior, and windowActivity encode cleanly', () {
    bool? active;
    final tree = BloomNativeTree(
      BloomNativeNavigation(
        title: 'Editor',
        toolbarMinimizeBehavior: BloomNativeToolbarMinimizeBehavior.onScrollDown,
        toolbarItems: [
          BloomNativeToolbarGroup(
            placement: BloomNativeToolbarPlacement.pinnedTrailing,
            sharedBackgroundVisibility: BloomNativeBarBackgroundVisibility.hidden,
            visibilityPriority: 10,
            children: [
              BloomNativeButton(label: 'Share', onPressed: () {}),
            ],
          ),
        ],
        child: BloomNativeText('Body').windowActivity(
          onActiveChanged: (value) => active = value,
        ),
      ),
    );

    expect(() => const StandardMessageCodec().encodeMessage(tree.root), returnsNormally);
    expect(
      (tree.root['props'] as Map)['toolbarMinimizeBehavior'],
      'onScrollDown',
    );
    final group = (tree.root['children'] as List).first as Map;
    expect(group['props']['placement'], 'pinnedTrailing');
    expect(group['props']['sharedBackgroundVisibility'], 'hidden');
    expect(group['props']['visibilityPriority'], 10);

    final content = (tree.root['slots'] as Map)['content'] as Map;
    expect(content['type'], 'effect.windowActivity');
    expect(
      tree.dispatch({'id': content['id'], 'name': 'active', 'value': false}),
      isTrue,
    );
    expect(active, isFalse);
  });

  test('WritingTools, ImagePlayground, and RealityView validate and encode', () {
    final field = BloomNativeTextField(
      placeholder: 'Note',
      value: '',
      writingToolsBehavior: BloomNativeWritingToolsBehavior.limited,
    );
    expect((field.toMap()['props'] as Map)['writingToolsBehavior'], 'limited');

    Uri? createdUri;
    final playground = BloomNativeImagePlayground(
      isPresented: true,
      concepts: const ['sunset', 'mountains'],
      onDismiss: () {},
      onCreated: (uri) => createdUri = uri,
      child: BloomNativeText('Generate'),
    );
    final pTree = BloomNativeTree(playground);
    expect(
      pTree.dispatch({
        'id': 'root',
        'name': 'created',
        'value': 'file:///tmp/art.png',
      }),
      isTrue,
    );
    expect(createdUri?.path, '/tmp/art.png');

    expect(
      () => BloomNativeRealityView(assetName: 'a.usdz', modelUrl: Uri.file('/tmp/a.usdz')),
      throwsArgumentError,
    );
    String? tapped;
    final reality = BloomNativeTree(
      BloomNativeRealityView(
        assetName: 'Scene.usdz',
        scale: 1.5,
        onEntityTapped: (name) => tapped = name,
      ),
    );
    expect(reality.dispatch({'id': 'root', 'name': 'tap', 'value': 'Robot'}), isTrue);
    expect(tapped, 'Robot');
  });
}
