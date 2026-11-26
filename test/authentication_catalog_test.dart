import 'package:bloom_native_ui/src/capabilities.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/authentication_catalog.dart';

void main() {
  testWidgets('authentication catalog fallback renders without starting auth',
      (tester) async {
    final previousNativeViews = BloomNativeUi.useNativeViews;
    BloomNativeUi.useNativeViews = false;
    addTearDown(() => BloomNativeUi.useNativeViews = previousNativeViews);

    await tester.pumpWidget(const AuthenticationCatalogApp());

    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(find.text('AuthenticationServices · OAuth browser session'),
        findsOneWidget);
    expect(
        find.text('Passkey assertion · demo challenge only'), findsOneWidget);
    expect(
        find.text('LocalAuthentication · device owner policy'), findsOneWidget);
    expect(
        find.text('Status: Ready · no authentication started'), findsOneWidget);
    expect(
        find.textContaining('System prompts start only after'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
