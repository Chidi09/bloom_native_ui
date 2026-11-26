import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const CommerceCatalogApp()));
}

class CommerceCatalogApp extends StatefulWidget {
  const CommerceCatalogApp({super.key});

  @override
  State<CommerceCatalogApp> createState() => _CommerceCatalogAppState();
}

class _CommerceCatalogAppState extends State<CommerceCatalogApp> {
  String _status = 'Ready · demo IDs only';

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  BloomNativeNode get _catalog => BloomNativeNavigation(
        title: 'Commerce & Sign In',
        child: BloomNativeList(children: [
          BloomNativeSection(
            title: 'AuthenticationServices',
            footer:
                'The system sign-in flow starts only after tapping Apple’s button.',
            children: [
              BloomNativeSignInWithApple(
                key: 'apple-sign-in',
                state: 'commerce-catalog-demo',
                scopes: const {BloomNativeAppleScope.email},
                onCredential: (credential) => _setStatus(
                  'Sign in credential received for ${credential.userIdentifier}.',
                ),
                onError: (error) => _setStatus(
                  error.cancelled
                      ? 'Sign in was cancelled.'
                      : 'Sign in error ${error.code}: ${error.message}',
                ),
              ).frame(height: 48),
            ],
          ),
          BloomNativeSection(
            title: 'StoreKit product',
            footer:
                'This invalid example ID is for rendering and callback wiring only.',
            children: [
              BloomNativeProductView(
                key: 'demo-product',
                productId: 'dev.bloom.commerceverify.invalid.product',
                onPurchaseCompletion: (event) => _setStatus(
                  'Product ${event.productId}: ${event.status.name}',
                ),
                onUnavailable: (message) => _setStatus(message),
              ),
            ],
          ),
          BloomNativeSection(
            title: 'StoreKit store',
            footer:
                'No product exists for this ID in a configured StoreKit catalog.',
            children: [
              BloomNativeStoreView(
                key: 'demo-store',
                productIds: const [
                  'dev.bloom.commerceverify.invalid.store-item',
                ],
                onPurchaseCompletion: (event) => _setStatus(
                  'Store item ${event.productId}: ${event.status.name}',
                ),
                onUnavailable: (message) => _setStatus(message),
              ).frame(height: 180),
            ],
          ),
          BloomNativeSection(
            title: 'PassKit button',
            footer:
                'This button callback updates status only. It does not create an Apple Pay request.',
            children: [
              BloomNativePaymentButton(
                key: 'apple-pay-button',
                type: BloomNativePaymentButtonType.buy,
                style: BloomNativePaymentButtonStyle.black,
                onPressed: () => _setStatus(
                  'Apple Pay button tapped · no authorization or payment started.',
                ),
              ).frame(height: 50),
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
          height: MediaQuery.sizeOf(context).height,
          child: _catalog,
          fallback: _CommerceCatalogFallback(status: _status),
        ),
      );
}

class _CommerceCatalogFallback extends StatelessWidget {
  const _CommerceCatalogFallback({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Commerce & Sign In · iOS native catalog'),
            const SizedBox(height: 16),
            const Text('AuthenticationServices · Sign in with Apple'),
            const Text('StoreKit · ProductView and StoreView demo IDs'),
            const Text('PassKit · Apple Pay button only; no authorization'),
            const SizedBox(height: 16),
            Text('Status: $status'),
          ],
        ),
      );
}
