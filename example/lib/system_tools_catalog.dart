import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

/// System surfaces start only after their native control is tapped.
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const SystemToolsCatalogApp()));
}

class SystemToolsCatalogApp extends StatefulWidget {
  const SystemToolsCatalogApp({super.key});

  @override
  State<SystemToolsCatalogApp> createState() => _SystemToolsCatalogAppState();
}

class _SystemToolsCatalogAppState extends State<SystemToolsCatalogApp> {
  String _status = 'Ready · no system action started';

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  BloomNativeNode get _catalog => BloomNativeNavigation(
        title: 'System Tools',
        child: BloomNativeList(children: [
          BloomNativeSection(
            title: 'Print',
            footer: 'Print options open only after tapping this button.',
            children: [
              BloomNativePrintButton(
                key: 'print-demo',
                requestId: 'system-tools-print-demo',
                source: const BloomNativePrintHtml(
                  '<h1>Bloom print preview</h1><p>Nothing prints automatically.</p>',
                ),
                jobName: 'Bloom print preview',
                onFinished: (result) => _setStatus(
                  result.completed
                      ? 'Print completed.'
                      : 'Print options dismissed without printing.',
                ),
                onError: (error) =>
                    _setStatus('Print error ${error.code}: ${error.message}'),
              ).frame(height: 52),
            ],
          ),
          BloomNativeSection(
            title: 'Wallet',
            footer: 'Uses a local signed pass file. No demo pass is bundled.',
            children: [
              BloomNativeAddWalletPassButton(
                key: 'wallet-demo',
                requestId: 'system-tools-wallet-demo',
                passFileUrl: Uri.file('/tmp/bloom-native-ui-demo.pkpass'),
                onDismiss: (_) => _setStatus('Wallet sheet dismissed.'),
                onError: (error) =>
                    _setStatus('Wallet error ${error.code}: ${error.message}'),
              ).frame(height: 52),
            ],
          ),
          BloomNativeSection(
            title: 'Media library',
            footer:
                'The host app needs NSAppleMusicUsageDescription. Authorization is requested only after tapping.',
            children: [
              BloomNativeMediaPickerButton(
                key: 'media-demo',
                requestId: 'system-tools-media-demo',
                allowsPickingMultipleItems: true,
                onAuthorization: (event) => _setStatus(
                  'Media library authorization: ${event.status.name}',
                ),
                onSelection: (selection) => _setStatus(
                  'Selected ${selection.items.length} media item(s).',
                ),
                onError: (error) =>
                    _setStatus('Media error ${error.code}: ${error.message}'),
              ).frame(height: 52),
            ],
          ),
          BloomNativeSection(
            title: 'Screen broadcast',
            footer:
                'ReplayKit opens its system broadcast picker. This sample has no broadcast upload extension and never starts recording itself.',
            children: [
              BloomNativeBroadcastPicker(
                key: 'broadcast-demo',
                requestId: 'system-tools-broadcast-demo',
                onPickerTap: (_) => _setStatus('ReplayKit picker tapped.'),
              ).frame(height: 56),
            ],
          ),
          BloomNativeSection(
            title: 'Status',
            children: [BloomNativeText(_status)],
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff2878d0),
        builder: (context, _) => BloomNativeView(
          height: 820,
          child: _catalog,
          fallback: _SystemToolsCatalogFallback(status: _status),
        ),
      );
}

class _SystemToolsCatalogFallback extends StatelessWidget {
  const _SystemToolsCatalogFallback({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Native iOS system tools',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              const Text('UIKit · PrintInteractionController'),
              const Text('PassKit · add a local signed Wallet pass'),
              const Text('MediaPlayer · permission-aware audio picker'),
              const Text('ReplayKit · system broadcast picker'),
              const SizedBox(height: 16),
              Text('Status: $status'),
              const SizedBox(height: 12),
              const Text(
                  'No system action is started while this catalog loads.'),
            ],
          ),
        ),
      );
}
