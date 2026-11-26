import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => BloomNativeUi.useNativeViews = false);
  tearDown(() => BloomNativeUi.useNativeViews = true);

  Widget harness(Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: child,
        ),
      );

  testWidgets('button shows label and fires on tap', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      harness(BloomGlassButton(label: 'Continue', onPressed: () {
        pressed = true;
      })),
    );
    expect(find.text('Continue'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    expect(pressed, isTrue);
  });

  testWidgets('disabled button does not fire', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      harness(BloomGlassButton(
        label: 'Disabled',
        enabled: false,
        onPressed: () => pressed = true,
      )),
    );
    await tester.tap(find.text('Disabled'));
    expect(pressed, isFalse);
  });

  testWidgets('toggle reports the opposite controlled value', (tester) async {
    bool? result;
    await tester.pumpWidget(
      harness(BloomGlassToggle(
        label: 'Wi-Fi',
        value: false,
        onChanged: (value) => result = value,
      )),
    );
    await tester.tap(find.text('Wi-Fi'));
    expect(result, isTrue);
  });

  testWidgets('segmented control reports tapped index', (tester) async {
    int? result;
    await tester.pumpWidget(
      harness(BloomGlassSegmentedControl(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (index) => result = index,
      )),
    );
    await tester.tap(find.text('Week'));
    expect(result, 1);
  });

  testWidgets('tab bar reports tapped item id', (tester) async {
    String? result;
    await tester.pumpWidget(
      harness(BloomGlassTabBar(
        items: const [
          BloomGlassTabItem(id: 'home', label: 'Home'),
          BloomGlassTabItem(id: 'search', label: 'Search'),
        ],
        selectedId: 'home',
        onSelected: (id) => result = id,
      )),
    );
    await tester.tap(find.text('Search').first);
    expect(result, 'search');
  });

  testWidgets('panel shows title and subtitle', (tester) async {
    await tester.pumpWidget(
      harness(const BloomGlassPanel(
        title: 'Weather',
        subtitle: 'Sunny today',
      )),
    );
    expect(find.text('Weather'), findsOneWidget);
    expect(find.text('Sunny today'), findsOneWidget);
  });
}
