import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// This widget smoke test exercises the canonical example entry point.
// ignore: avoid_relative_lib_imports
import '../example/lib/video_catalog.dart';

void main() {
  testWidgets('video catalog fallback renders under WidgetsApp Directionality',
      (tester) async {
    final previousNativeViews = BloomNativeUi.useNativeViews;
    addTearDown(() => BloomNativeUi.useNativeViews = previousNativeViews);
    BloomNativeUi.useNativeViews = false;

    await tester.pumpWidget(const VideoCatalogApp());

    expect(
      find.text('Native AVKit video is available in the iOS host.'),
      findsOneWidget,
    );
    expect(find.text('Playback: Ready · press play in the native controls'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
