import 'package:bloom_native_ui/src/capabilities.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/commerce_catalog.dart';

void main() {
  testWidgets('commerce catalog builds under WidgetsApp in fallback mode',
      (tester) async {
    final previousNativeViews = BloomNativeUi.useNativeViews;
    BloomNativeUi.useNativeViews = false;
    addTearDown(() => BloomNativeUi.useNativeViews = previousNativeViews);

    await tester.pumpWidget(const CommerceCatalogApp());

    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(
        find.text('Commerce & Sign In · iOS native catalog'), findsOneWidget);
    expect(find.text('AuthenticationServices · Sign in with Apple'),
        findsOneWidget);
    expect(find.text('StoreKit · ProductView and StoreView demo IDs'),
        findsOneWidget);
    expect(find.text('PassKit · Apple Pay button only; no authorization'),
        findsOneWidget);
    expect(find.text('Status: Ready · demo IDs only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
