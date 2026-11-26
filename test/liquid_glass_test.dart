import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget harness(Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(data: const MediaQueryData(), child: child),
      );

  setUp(() => BloomNativeUi.useNativeViews = false);
  tearDown(() => BloomNativeUi.useNativeViews = true);

  testWidgets('liquid glass shows its child on a glass container',
      (tester) async {
    await tester.pumpWidget(harness(
      const BloomLiquidGlass(child: Text('Backdrop glass')),
    ));
    await tester.pump();
    expect(find.text('Backdrop glass'), findsOneWidget);
    expect(find.byType(GlassContainer), findsOneWidget);
  });

  testWidgets('tab bar tapping an item sends its id', (tester) async {
    String? selected;
    await tester.pumpWidget(harness(BloomGlassTabBar(
      items: const [
        BloomGlassTabItem(id: 'home', label: 'Home', icon: 'house'),
        BloomGlassTabItem(id: 'search', label: 'Search', icon: 'magnifyingglass'),
      ],
      selectedId: 'home',
      onSelected: (id) => selected = id,
    )));
    await tester.tap(find.text('Search').first);
    expect(selected, 'search');
  });

  testWidgets('default panel renderer does not create a platform view',
      (tester) async {
    await tester.pumpWidget(harness(const BloomGlassPanel(title: 'Panel')));
    expect(find.byType(UiKitView), findsNothing);
    expect(find.byType(PlatformViewLink), findsNothing);
  });

  testWidgets('native renderer falls back when native views are disabled',
      (tester) async {
    await tester.pumpWidget(harness(const BloomGlassPanel(
      title: 'Fallback',
      renderer: BloomGlassRenderer.native,
    )));
    expect(find.text('Fallback'), findsOneWidget);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.byType(PlatformViewLink), findsNothing);
  });
}
