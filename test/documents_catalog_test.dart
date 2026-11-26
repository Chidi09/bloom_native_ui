import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/documents_catalog.dart';

void main() {
  testWidgets('documents catalog supplies app directionality and builds',
      (tester) async {
    final previousNativeViews = BloomNativeUi.useNativeViews;
    BloomNativeUi.useNativeViews = false;
    addTearDown(() => BloomNativeUi.useNativeViews = previousNativeViews);

    await tester.pumpWidget(const DocumentsCatalogApp());
    expect(find.byType(WidgetsApp), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
