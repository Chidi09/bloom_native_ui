import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android hosts BloomNativeView with PlatformViewLink and RTL',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (_) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        null,
      ),
    );

    await tester.pumpWidget(
      Localizations(
        locale: const Locale('ar'),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: BloomNativeView(
            child: BloomNativeColumn(children: [
              BloomNativeText('مرحبا'),
              BloomNativeButton(label: 'حفظ', onPressed: () {}),
            ]),
          ),
        ),
      ),
    );

    expect(find.byType(NativeViewHost), findsOneWidget);
    expect(find.byType(PlatformViewLink), findsOneWidget);
    final host = tester.widget<NativeViewHost>(find.byType(NativeViewHost));
    expect(host.props['layoutDirection'], 'rtl');
    expect(host.props['locale'], 'ar');
    expect(host.patchBuilder, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  test('BloomNativeUiCapabilities parses Android 16 capability map', () {
    final caps = BloomNativeUiCapabilities.fromMap({
      'platform': 'android',
      'nativeViews': true,
      'nativeGlass': true,
      'osVersion': 36,
    });
    expect(caps.platform, 'android');
    expect(caps.nativeViews, isTrue);
    expect(caps.nativeGlass, isTrue);
    expect(caps.osVersion, 36);
  });
}
