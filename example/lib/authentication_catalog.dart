import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

/// Run in an iOS host with `flutter run -t lib/authentication_catalog.dart`.
/// Every AuthenticationServices/LocalAuthentication sheet is tap initiated.
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const AuthenticationCatalogApp()));
}

class AuthenticationCatalogApp extends StatefulWidget {
  const AuthenticationCatalogApp({super.key});

  @override
  State<AuthenticationCatalogApp> createState() =>
      _AuthenticationCatalogAppState();
}

class _AuthenticationCatalogAppState extends State<AuthenticationCatalogApp> {
  String _status = 'Ready · no authentication started';

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  BloomNativeNode get _catalog => BloomNativeNavigation(
        title: 'Native Authentication',
        child: BloomNativeList(children: [
          BloomNativeSection(
            title: 'OAuth browser session',
            footer:
                'Tap to open example.com in the system sign-in session, then cancel. No account login is configured.',
            children: [
              BloomNativeWebAuthenticationButton(
                key: 'oauth-demo',
                requestId: 'authverify-oauth-demo',
                url: Uri.https('example.com', '/'),
                callbackUrlScheme: 'bloom-auth-verify',
                title: 'Open sign-in session',
                onCallback: (result) => _setStatus(
                  'Callback received for ${result.requestId}. No code exchange is configured.',
                ),
                onError: (error) => _setStatus(
                  error.cancelled
                      ? 'Web authentication was cancelled.'
                      : 'Web authentication error ${error.code}: ${error.message}',
                ),
              ).frame(height: 52),
            ],
          ),
          BloomNativeSection(
            title: 'Passkey UI',
            footer:
                'The challenge is demo data only. Do not tap for account sign-in; no relying-party server is configured.',
            children: [
              BloomNativePasskeyButton(
                key: 'passkey-demo',
                requestId: 'authverify-passkey-demo',
                relyingPartyIdentifier: 'example.com',
                challengeBase64Url: 'AQIDBAUGBwgJCgsMDQ4PEA',
                operation: BloomNativePasskeyOperation.assertion,
                title: 'Use demo passkey',
                onCredential: (credential) => _setStatus(
                  'Passkey response received for ${credential.requestId}; no server verification is configured.',
                ),
                onError: (error) => _setStatus(
                  error.cancelled
                      ? 'Passkey authentication was cancelled.'
                      : 'Passkey error ${error.code}: ${error.message}',
                ),
              ).frame(height: 52),
            ],
          ),
          BloomNativeSection(
            title: 'Local device authentication',
            footer:
                'This checks the local device only. A Face ID usage description is included in the verification host.',
            children: [
              BloomNativeLocalAuthenticationButton(
                key: 'local-auth-demo',
                requestId: 'authverify-local-demo',
                reason: 'Unlock the authentication catalog demo',
                policy: BloomNativeLocalAuthenticationPolicy.deviceOwner,
                title: 'Unlock with device authentication',
                onCapability: (capability) => _setStatus(
                  capability.canEvaluate
                      ? 'Local authentication available · ${capability.biometryType}'
                      : 'Local authentication unavailable · ${capability.biometryType}',
                ),
                onAuthenticated: (result) => _setStatus(
                  'Local authentication succeeded · ${result.policy.name}',
                ),
                onError: (error) => _setStatus(
                  error.cancelled
                      ? 'Local authentication was cancelled.'
                      : 'Local authentication error ${error.code}: ${error.message}',
                ),
              ).frame(height: 52),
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
          fallback: _AuthenticationCatalogFallback(status: _status),
        ),
      );
}

class _AuthenticationCatalogFallback extends StatelessWidget {
  const _AuthenticationCatalogFallback({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AuthenticationServices · OAuth browser session',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text('Passkey assertion · demo challenge only'),
              const SizedBox(height: 8),
              const Text('LocalAuthentication · device owner policy'),
              const SizedBox(height: 20),
              Text('Status: $status'),
              const SizedBox(height: 12),
              const Text(
                'System prompts start only after the corresponding native button is tapped.',
              ),
            ],
          ),
        ),
      );
}
