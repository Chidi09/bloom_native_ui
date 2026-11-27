import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/pulse_hub_app.dart';

void main() {
  testWidgets('PulseHubApp builds native tree cleanly in widget tests',
      (tester) async {
    await tester.pumpWidget(const PulseHubApp());
    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(find.byType(BloomNativeView), findsOneWidget);
  });
}
