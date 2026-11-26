import 'package:bloom_native_ui/src/capabilities.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/system_tools_catalog.dart';

void main() {
  testWidgets('system tools catalog fallback builds without invoking a tool',
      (tester) async {
    final previousNativeViews = BloomNativeUi.useNativeViews;
    BloomNativeUi.useNativeViews = false;
    addTearDown(() => BloomNativeUi.useNativeViews = previousNativeViews);

    await tester.pumpWidget(const SystemToolsCatalogApp());

    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(find.text('Native iOS system tools'), findsOneWidget);
    expect(find.text('UIKit · PrintInteractionController'), findsOneWidget);
    expect(
        find.text('PassKit · add a local signed Wallet pass'), findsOneWidget);
    expect(find.text('MediaPlayer · permission-aware audio picker'),
        findsOneWidget);
    expect(find.text('ReplayKit · system broadcast picker'), findsOneWidget);
    expect(
        find.text('Status: Ready · no system action started'), findsOneWidget);
    expect(find.text('No system action is started while this catalog loads.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
