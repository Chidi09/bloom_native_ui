import 'package:bloom_native_ui/src/native/authentication.dart';
import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web authentication serializes an explicit user action configuration',
      () {
    final tree = BloomNativeTree(BloomNativeWebAuthenticationButton(
      requestId: 'oauth-42',
      url: Uri.https('login.example.com', '/authorize', {'state': 'opaque'}),
      callbackUrlScheme: 'bloom-example',
      prefersEphemeralWebBrowserSession: true,
    ));
    final root = tree.root;
    final props = root['props'] as Map;
    const codec = StandardMessageCodec();
    expect(codec.decodeMessage(codec.encodeMessage(root)), root);
    expect(root['type'], 'authentication.webSession');
    expect(props['requestId'], 'oauth-42');
    expect(props['url'], startsWith('https://login.example.com/authorize'));
    expect(props['callbackUrlScheme'], 'bloom-example');
    expect(props['prefersEphemeralWebBrowserSession'], isTrue);
  });

  test('passkey configuration encodes registration and assertion separately',
      () {
    final registration = BloomNativeTree(BloomNativePasskeyButton(
      requestId: 'register-1',
      relyingPartyIdentifier: 'login.example.com',
      challengeBase64Url: 'AQID',
      operation: BloomNativePasskeyOperation.registration,
      userIdBase64Url: 'dXNlcjE',
      userName: 'user@example.com',
      title: 'Create passkey',
    )).root['props'] as Map;
    expect(registration['operation'], 'registration');
    expect(registration['userId'], 'dXNlcjE');
    expect(registration['challenge'], 'AQID');

    final assertion = BloomNativeTree(BloomNativePasskeyButton(
      requestId: 'assert-1',
      relyingPartyIdentifier: 'login.example.com',
      challengeBase64Url: 'BAUG',
      operation: BloomNativePasskeyOperation.assertion,
      allowedCredentialIdsBase64Url: const ['Y3JlZA'],
      title: 'Sign in with passkey',
    )).root['props'] as Map;
    expect(assertion['operation'], 'assertion');
    expect(assertion['allowedCredentialIds'], ['Y3JlZA']);
    expect(assertion['userId'], isNull);
  });

  test(
      'local authentication policy serializes with typed capability and result events',
      () {
    BloomNativeLocalAuthenticationCapability? capability;
    BloomNativeLocalAuthenticationResult? result;
    final tree = BloomNativeTree(BloomNativeLocalAuthenticationButton(
      requestId: 'unlock-8',
      reason: 'Unlock private notes',
      policy: BloomNativeLocalAuthenticationPolicy.deviceOwner,
      onCapability: (value) => capability = value,
      onAuthenticated: (value) => result = value,
    ));
    expect((tree.root['props'] as Map)['policy'], 'deviceOwner');
    tree.dispatch({
      'id': 'root',
      'name': 'capability',
      'value': {
        'requestId': 'unlock-8',
        'canEvaluate': true,
        'biometryType': 'faceID',
      },
    });
    tree.dispatch({
      'id': 'root',
      'name': 'authenticated',
      'value': {'requestId': 'unlock-8', 'policy': 'deviceOwner'},
    });
    expect(capability?.canEvaluate, isTrue);
    expect(capability?.biometryType, 'faceID');
    expect(result?.policy, BloomNativeLocalAuthenticationPolicy.deviceOwner);
  });

  test(
      'authentication response codecs reject malformed and mismatched payloads',
      () {
    expect(
        BloomNativeAuthenticationError.tryParse({'code': 'cancelled'}), isNull);
    expect(
      BloomNativeWebAuthenticationResult.tryParse({
        'requestId': 'r',
        'callbackUrl': 'not a uri',
      }),
      isNull,
    );
    expect(
      BloomNativePasskeyCredential.tryParse({
        'requestId': 'r',
        'operation': 'registration',
        'credentialId': 'AQ',
        'clientDataJson': 'Ag',
      }),
      isNull,
    );
    expect(
      BloomNativePasskeyCredential.tryParse({
        'requestId': 'r',
        'operation': 'assertion',
        'credentialId': 'not base64url',
        'clientDataJson': 'Ag',
        'authenticatorData': 'Aw',
        'signature': 'BA',
        'userId': 'BQ',
      }),
      isNull,
    );
    expect(
      BloomNativePasskeyCredential.tryParse({
        'requestId': 'r',
        'operation': 'assertion',
        'credentialId': 'AQ',
        'clientDataJson': 'Ag',
        'authenticatorData': 'Aw',
        'signature': 'BA',
        'userId': 'BQ',
      })?.operation,
      BloomNativePasskeyOperation.assertion,
    );
    expect(
      BloomNativeLocalAuthenticationResult.tryParse({
        'requestId': 'r',
        'policy': 'madeUp',
      }),
      isNull,
    );
  });

  test(
      'authentication inputs validate URLs, relying party and base64url fields',
      () {
    expect(
      () => BloomNativeWebAuthenticationButton(
        requestId: 'r',
        url: Uri.http('login.example.com', '/authorize'),
        callbackUrlScheme: 'bloom-example',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWebAuthenticationButton(
        requestId: 'r',
        url: Uri.https('login.example.com', '/authorize'),
        callbackUrlScheme: '1-invalid',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePasskeyButton(
        requestId: 'r',
        relyingPartyIdentifier: 'https://login.example.com',
        challengeBase64Url: 'AQID',
        operation: BloomNativePasskeyOperation.assertion,
        title: 'Continue',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePasskeyButton(
        requestId: 'r',
        relyingPartyIdentifier: 'login.example.com',
        challengeBase64Url: 'not/base64url',
        operation: BloomNativePasskeyOperation.assertion,
        title: 'Continue',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePasskeyButton(
        requestId: 'r',
        relyingPartyIdentifier: 'login.example.com',
        challengeBase64Url: 'AQID',
        operation: BloomNativePasskeyOperation.registration,
        title: 'Create passkey',
        userIdBase64Url: List.filled(88, 'A').join(),
        userName: 'user@example.com',
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLocalAuthenticationButton(
        requestId: 'r',
        reason: '  ',
        policy: BloomNativeLocalAuthenticationPolicy.biometrics,
      ),
      throwsArgumentError,
    );
  });
}
