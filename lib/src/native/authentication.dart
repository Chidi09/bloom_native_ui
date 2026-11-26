import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativePasskeyOperation { registration, assertion }

enum BloomNativePasskeyUserVerification { required, preferred, discouraged }

enum BloomNativeLocalAuthenticationPolicy { biometrics, deviceOwner }

@immutable
class BloomNativeAuthenticationError {
  const BloomNativeAuthenticationError({
    required this.requestId,
    required this.code,
    required this.message,
    this.cancelled = false,
  });

  final String requestId;
  final String code;
  final String message;
  final bool cancelled;

  static BloomNativeAuthenticationError? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['code'] is! String ||
        value['message'] is! String ||
        (value['code'] as String).isEmpty ||
        (value['cancelled'] != null && value['cancelled'] is! bool)) {
      return null;
    }
    return BloomNativeAuthenticationError(
      requestId: value['requestId'] as String,
      code: value['code'] as String,
      message: value['message'] as String,
      cancelled: value['cancelled'] == true,
    );
  }
}

@immutable
class BloomNativeWebAuthenticationResult {
  const BloomNativeWebAuthenticationResult({
    required this.requestId,
    required this.callbackUri,
  });

  final String requestId;
  final Uri callbackUri;

  static BloomNativeWebAuthenticationResult? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['callbackUrl'] is! String) {
      return null;
    }
    final callback = Uri.tryParse(value['callbackUrl'] as String);
    if (callback == null || callback.scheme.isEmpty) return null;
    return BloomNativeWebAuthenticationResult(
      requestId: value['requestId'] as String,
      callbackUri: callback,
    );
  }
}

/// A passkey registration or assertion returned by AuthenticationServices.
/// Binary WebAuthn values use unpadded base64url. Send them to the relying
/// party backend for verification; this widget never treats them as verified.
@immutable
class BloomNativePasskeyCredential {
  const BloomNativePasskeyCredential({
    required this.requestId,
    required this.operation,
    required this.credentialId,
    required this.clientDataJson,
    this.attestationObject,
    this.authenticatorData,
    this.signature,
    this.userId,
  });

  final String requestId;
  final BloomNativePasskeyOperation operation;
  final String credentialId;
  final String clientDataJson;
  final String? attestationObject;
  final String? authenticatorData;
  final String? signature;
  final String? userId;

  static BloomNativePasskeyCredential? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['operation'] is! String ||
        value['credentialId'] is! String ||
        value['clientDataJson'] is! String) {
      return null;
    }
    if (!_isBase64Url(value['credentialId']) ||
        !_isBase64Url(value['clientDataJson'])) {
      return null;
    }
    for (final key in [
      'attestationObject',
      'authenticatorData',
      'signature',
      'userId',
    ]) {
      if (value[key] != null &&
          !(key == 'userId' && value[key] == '') &&
          !_isBase64Url(value[key])) {
        return null;
      }
    }
    final operation = BloomNativePasskeyOperation.values
        .where((item) => item.name == value['operation']);
    if (operation.isEmpty) return null;
    final registration =
        operation.single == BloomNativePasskeyOperation.registration;
    if (registration && value['attestationObject'] is! String) return null;
    if (!registration &&
        (value['authenticatorData'] is! String ||
            value['signature'] is! String ||
            value['userId'] is! String)) {
      return null;
    }
    return BloomNativePasskeyCredential(
      requestId: value['requestId'] as String,
      operation: operation.single,
      credentialId: value['credentialId'] as String,
      clientDataJson: value['clientDataJson'] as String,
      attestationObject: value['attestationObject'] as String?,
      authenticatorData: value['authenticatorData'] as String?,
      signature: value['signature'] as String?,
      userId: value['userId'] as String?,
    );
  }
}

@immutable
class BloomNativeLocalAuthenticationCapability {
  const BloomNativeLocalAuthenticationCapability({
    required this.requestId,
    required this.canEvaluate,
    required this.biometryType,
  });

  final String requestId;
  final bool canEvaluate;
  final String biometryType;

  static BloomNativeLocalAuthenticationCapability? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['canEvaluate'] is! bool ||
        value['biometryType'] is! String) {
      return null;
    }
    return BloomNativeLocalAuthenticationCapability(
      requestId: value['requestId'] as String,
      canEvaluate: value['canEvaluate'] as bool,
      biometryType: value['biometryType'] as String,
    );
  }
}

@immutable
class BloomNativeLocalAuthenticationResult {
  const BloomNativeLocalAuthenticationResult({
    required this.requestId,
    required this.policy,
  });

  final String requestId;
  final BloomNativeLocalAuthenticationPolicy policy;

  static BloomNativeLocalAuthenticationResult? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        (value['requestId'] as String).trim().isEmpty ||
        value['policy'] is! String) {
      return null;
    }
    final policies = BloomNativeLocalAuthenticationPolicy.values
        .where((item) => item.name == value['policy']);
    if (policies.isEmpty) return null;
    return BloomNativeLocalAuthenticationResult(
      requestId: value['requestId'] as String,
      policy: policies.single,
    );
  }
}

/// Starts ASWebAuthenticationSession only from this native button's tap.
/// Disabling or removing the node cancels an active session.
class BloomNativeWebAuthenticationButton extends BloomNativeNode {
  BloomNativeWebAuthenticationButton({
    super.key,
    required String requestId,
    required Uri url,
    required String callbackUrlScheme,
    String title = 'Continue with web sign in',
    bool prefersEphemeralWebBrowserSession = false,
    bool enabled = true,
    ValueChanged<BloomNativeWebAuthenticationResult>? onCallback,
    ValueChanged<BloomNativeAuthenticationError>? onError,
  }) : super(
          type: 'authentication.webSession',
          props: {
            'requestId': requestId,
            'url': url.toString(),
            'callbackUrlScheme': callbackUrlScheme,
            'title': title,
            'prefersEphemeralWebBrowserSession':
                prefersEphemeralWebBrowserSession,
            'enabled': enabled,
          },
          events: {
            if (onCallback != null)
              'callback': (value) {
                final result =
                    BloomNativeWebAuthenticationResult.tryParse(value);
                if (result != null) onCallback(result);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeAuthenticationError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        ) {
    if (requestId.trim().isEmpty) {
      throw ArgumentError.value(requestId, 'requestId', 'Must not be empty.');
    }
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'Must not be empty.');
    }
    if (url.scheme != 'https' || url.host.isEmpty) {
      throw ArgumentError.value(
          url, 'url', 'Authentication URL must use HTTPS.');
    }
    if (!_isUrlScheme(callbackUrlScheme)) {
      throw ArgumentError.value(
        callbackUrlScheme,
        'callbackUrlScheme',
        'Expected a valid custom URL scheme.',
      );
    }
  }
}

/// Starts a platform passkey registration or assertion after a button tap.
/// The challenge and registration user ID are unpadded base64url from the
/// relying-party server. AuthenticationServices returns signed bytes; the
/// relying-party server must verify the complete WebAuthn response.
class BloomNativePasskeyButton extends BloomNativeNode {
  BloomNativePasskeyButton({
    super.key,
    required String requestId,
    required String relyingPartyIdentifier,
    required String challengeBase64Url,
    required BloomNativePasskeyOperation operation,
    required String title,
    String? userIdBase64Url,
    String? userName,
    List<String> allowedCredentialIdsBase64Url = const [],
    BloomNativePasskeyUserVerification userVerification =
        BloomNativePasskeyUserVerification.preferred,
    bool enabled = true,
    ValueChanged<BloomNativePasskeyCredential>? onCredential,
    ValueChanged<BloomNativeAuthenticationError>? onError,
  }) : super(
          type: 'authentication.passkey',
          props: {
            'requestId': requestId,
            'relyingPartyIdentifier': relyingPartyIdentifier,
            'challenge': challengeBase64Url,
            'operation': operation.name,
            'title': title,
            'userId': userIdBase64Url,
            'userName': userName,
            'allowedCredentialIds': allowedCredentialIdsBase64Url,
            'userVerification': userVerification.name,
            'enabled': enabled,
          },
          events: {
            if (onCredential != null)
              'credential': (value) {
                final credential = BloomNativePasskeyCredential.tryParse(value);
                if (credential != null) onCredential(credential);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeAuthenticationError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        ) {
    if (requestId.trim().isEmpty || title.trim().isEmpty) {
      throw ArgumentError('Passkey requestId and title must not be empty.');
    }
    if (!_isRelyingParty(relyingPartyIdentifier)) {
      throw ArgumentError.value(
        relyingPartyIdentifier,
        'relyingPartyIdentifier',
        'Expected a DNS relying-party identifier without a scheme or path.',
      );
    }
    _decodeBase64Url(challengeBase64Url, 'challengeBase64Url');
    if (operation == BloomNativePasskeyOperation.registration) {
      if (userIdBase64Url == null ||
          userName == null ||
          userName.trim().isEmpty) {
        throw ArgumentError(
          'Registration requires a base64url user ID and non-empty user name.',
        );
      }
      final userId = _decodeBase64Url(userIdBase64Url, 'userIdBase64Url');
      if (userId.length > 64) {
        throw ArgumentError.value(
          userIdBase64Url,
          'userIdBase64Url',
          'WebAuthn user IDs must be at most 64 bytes.',
        );
      }
    } else if (userIdBase64Url != null || userName != null) {
      throw ArgumentError(
          'Assertion requests do not accept registration user data.');
    }
    final decodedCredentials = allowedCredentialIdsBase64Url
        .map(
            (value) => _decodeBase64Url(value, 'allowedCredentialIdsBase64Url'))
        .map((value) => base64Url.encode(value).replaceAll('=', ''))
        .toList();
    if (decodedCredentials.toSet().length != decodedCredentials.length) {
      throw ArgumentError('Allowed credential IDs must be unique.');
    }
  }
}

/// Starts a LocalAuthentication policy evaluation only after a button tap.
/// A success event is sent only after `LAContext` reports success. Disabling
/// or removing the node invalidates an active context.
class BloomNativeLocalAuthenticationButton extends BloomNativeNode {
  BloomNativeLocalAuthenticationButton({
    super.key,
    required String requestId,
    required String reason,
    required BloomNativeLocalAuthenticationPolicy policy,
    String title = 'Unlock',
    bool enabled = true,
    ValueChanged<BloomNativeLocalAuthenticationCapability>? onCapability,
    ValueChanged<BloomNativeLocalAuthenticationResult>? onAuthenticated,
    ValueChanged<BloomNativeAuthenticationError>? onError,
  }) : super(
          type: 'authentication.local',
          props: {
            'requestId': requestId,
            'reason': reason,
            'policy': policy.name,
            'title': title,
            'enabled': enabled,
          },
          events: {
            if (onCapability != null)
              'capability': (value) {
                final capability =
                    BloomNativeLocalAuthenticationCapability.tryParse(value);
                if (capability != null) onCapability(capability);
              },
            if (onAuthenticated != null)
              'authenticated': (value) {
                final result =
                    BloomNativeLocalAuthenticationResult.tryParse(value);
                if (result != null) onAuthenticated(result);
              },
            if (onError != null)
              'error': (value) {
                final error = BloomNativeAuthenticationError.tryParse(value);
                if (error != null) onError(error);
              },
          },
        ) {
    if (requestId.trim().isEmpty ||
        reason.trim().isEmpty ||
        title.trim().isEmpty) {
      throw ArgumentError(
          'Local Authentication needs requestId, reason, and title.');
    }
  }
}

Uint8List _decodeBase64Url(String value, String name) {
  if (value.isEmpty || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value)) {
    throw ArgumentError.value(value, name, 'Expected unpadded base64url data.');
  }
  try {
    return base64Url.decode(base64Url.normalize(value));
  } on FormatException {
    throw ArgumentError.value(value, name, 'Expected valid base64url data.');
  }
}

bool _isBase64Url(Object? value) {
  if (value is! String || value.isEmpty) return false;
  try {
    _decodeBase64Url(value, 'value');
    return true;
  } on ArgumentError {
    return false;
  }
}

bool _isUrlScheme(String value) =>
    RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*$').hasMatch(value);

bool _isRelyingParty(String value) {
  if (value.length > 253 || value.isEmpty || value.endsWith('.')) return false;
  final labels = value.split('.');
  return labels.length >= 2 &&
      labels.every(
        (label) =>
            label.length <= 63 &&
            RegExp(r'^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$')
                .hasMatch(label),
      );
}
