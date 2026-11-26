import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const IOS26CatalogApp()));
}

class IOS26CatalogApp extends StatefulWidget {
  const IOS26CatalogApp({super.key});
  @override
  State<IOS26CatalogApp> createState() => _IOS26CatalogAppState();
}

class _IOS26CatalogAppState extends State<IOS26CatalogApp> {
  List<BloomNativeRichTextRun> _runs = const [
    BloomNativeRichTextRun(text: 'Bold native text', bold: true, fontSize: 20),
    BloomNativeRichTextRun(
        text: '\nItalic and underlined',
        italic: true,
        underline: true,
        fontSize: 18,
        color: Color(0xff007aff)),
  ];

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xfff2f2f7),
        builder: (context, _) => BloomNativeView(
          child: BloomNativeNavigation(
            title: 'iOS 26 views',
            child: BloomNativeScrollView(
                child: BloomNativeColumn(children: [
              BloomNativeText.rich(const [
                BloomNativeTextSpan(text: 'Static bold ', bold: true),
                BloomNativeTextSpan(
                    text: 'blue italic underlined',
                    italic: true,
                    underline: true,
                    color: Color(0xff007aff)),
              ]),
              BloomNativeText('Native attributed editor',
                  style: BloomNativeTextStyle.headline),
              BloomNativeRichTextEditor(
                      runs: _runs,
                      onChanged: (value) => setState(() => _runs = value))
                  .frame(height: 110)
                  .accessibility(identifier: 'native-rich-editor'),
              BloomNativeText(
                  'Dart document: ${_runs.map((run) => run.text).join()}',
                  style: BloomNativeTextStyle.caption),
              BloomNativeText('Native 3D chart',
                  style: BloomNativeTextStyle.headline),
              BloomNativeChart3D(
                  accessibilityLabel: 'Observed points on a surface',
                  data: [
                    BloomNativeChart3DDatum(
                        mark: BloomNativeChart3DMarkKind.point,
                        x: 0.5,
                        y: 1.3,
                        z: 0.5,
                        series: 'Observed'),
                  ],
                  surface: const [
                    BloomNativeChart3DSurfaceSample(x: 0, z: 0, y: 0),
                    BloomNativeChart3DSurfaceSample(x: 1, z: 0, y: 1),
                    BloomNativeChart3DSurfaceSample(x: 0, z: 1, y: 1),
                    BloomNativeChart3DSurfaceSample(x: 1, z: 1, y: 2),
                  ]).frame(height: 280),
              BloomNativeText('Native gradient shape',
                  style: BloomNativeTextStyle.headline),
              BloomNativeGraphics(
                  shape: BloomNativeGraphicsShape.roundedRectangle,
                  cornerRadius: 22,
                  fill: BloomNativeLinearGradient(stops: [
                    BloomNativeGradientStop(
                        color: Color(0xff007aff), location: 0),
                    BloomNativeGradientStop(
                        color: Color(0xffaf52de), location: 1),
                  ])).frame(height: 90),
            ]).padding(16)),
          ),
        ),
      );
}
