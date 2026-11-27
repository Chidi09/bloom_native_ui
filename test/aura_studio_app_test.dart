import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/aura_studio_app.dart';

void main() {
  testWidgets('AuraStudioApp builds native tree cleanly in widget tests',
      (tester) async {
    await tester.pumpWidget(const AuraStudioApp());
    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(find.byType(BloomNativeView), findsOneWidget);
  });
}
