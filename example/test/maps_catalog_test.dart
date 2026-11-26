import 'package:bloom_native_ui_example/maps_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MapKit catalog renders its controls and safe location default',
      (tester) async {
    await tester.pumpWidget(const MapsCatalogApp());

    expect(find.text('Native MapKit'), findsOneWidget);
    expect(find.text('3D camera'), findsOneWidget);
    expect(find.text('Traffic'), findsOneWidget);
    expect(find.text('Map controls'), findsOneWidget);
    expect(find.text('Request location access'), findsOneWidget);
    expect(
        find.text('Location is off. Enable it only with a usage description.'),
        findsOneWidget);
    expect(find.text('MapKit preview is iOS only'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Look Around'), 240);
    expect(find.text('Look Around'), findsOneWidget);
    expect(find.text('Look Around preview is iOS 16 or later'), findsOneWidget);
  });
}
