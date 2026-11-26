// Intentional: the smoke test builds the public example itself.
// ignore: avoid_relative_lib_imports
import '../example/lib/platform_sheets_catalog.dart';
import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

void main() {
  testWidgets('platform sheets catalog builds with WidgetsApp directionality',
      (tester) async {
    addTearDown(() => BloomNativeUi.useNativeViews = true);
    BloomNativeUi.useNativeViews = false;
    await tester.pumpWidget(const PlatformSheetsCatalog());
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      Directionality.of(tester.element(find.byType(BloomNativeView))),
      TextDirection.ltr,
    );
    expect(find.text('These native platform sheets are available on iOS.'),
        findsOneWidget);
    BloomNativeUi.useNativeViews = true;
  });
}
