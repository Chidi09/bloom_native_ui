import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativeAppleScope { email, fullName }

enum BloomNativeAppleButtonType { signIn, continueSignIn, signUp }

enum BloomNativeAppleButtonStyle { black, white, whiteOutline }

/// Credential data returned by AuthenticationServices after user approval.
/// Identity tokens and authorization codes are sensitive; send them only to
/// the app's trusted authentication backend and never log them.
@immutable
class BloomNativeAppleCredential {
  const BloomNativeAppleCredential({
    required this.userIdentifier,
    this.state,
    this.email,
    this.givenName,
    this.familyName,
    this.identityToken,
    this.authorizationCode,
    this.realUserStatus,
  });

  final String userIdentifier;
  final String? state;
  final String? email;
  final String? givenName;
  final String? familyName;
  final String? identityToken;
  final String? authorizationCode;
  final String? realUserStatus;

  static BloomNativeAppleCredential? tryParse(Object? value) {
    if (value is! Map || value['userIdentifier'] is! String) return null;
    for (final key in [
      'state',
      'email',
      'givenName',
      'familyName',
      'identityToken',
      'authorizationCode',
      'realUserStatus',
    ]) {
      if (value[key] != null && value[key] is! String) return null;
    }
    return BloomNativeAppleCredential(
      userIdentifier: value['userIdentifier'] as String,
      state: value['state'] as String?,
      email: value['email'] as String?,
      givenName: value['givenName'] as String?,
      familyName: value['familyName'] as String?,
      identityToken: value['identityToken'] as String?,
      authorizationCode: value['authorizationCode'] as String?,
      realUserStatus: value['realUserStatus'] as String?,
    );
  }
}

@immutable
class BloomNativeAppleAuthorizationError {
  const BloomNativeAppleAuthorizationError({
    required this.code,
    required this.message,
    this.cancelled = false,
  });

  final int code;
  final String message;
  final bool cancelled;

  static BloomNativeAppleAuthorizationError? tryParse(Object? value) {
    if (value is! Map || value['code'] is! int || value['message'] is! String) {
      return null;
    }
    if (value['cancelled'] != null && value['cancelled'] is! bool) return null;
    return BloomNativeAppleAuthorizationError(
      code: value['code'] as int,
      message: value['message'] as String,
      cancelled: value['cancelled'] == true,
    );
  }
}

/// Starts the system Sign in with Apple flow only after the person taps this
/// AuthenticationServices button. [nonce] must be the SHA-256 hash expected by
/// Apple's request; retain the raw nonce separately for server verification.
class BloomNativeSignInWithApple extends BloomNativeNode {
  BloomNativeSignInWithApple({
    super.key,
    BloomNativeAppleButtonType buttonType = BloomNativeAppleButtonType.signIn,
    BloomNativeAppleButtonStyle buttonStyle = BloomNativeAppleButtonStyle.black,
    Set<BloomNativeAppleScope> scopes = const {
      BloomNativeAppleScope.email,
      BloomNativeAppleScope.fullName,
    },
    String? state,
    String? nonce,
    double? cornerRadius,
    ValueChanged<BloomNativeAppleCredential>? onCredential,
    ValueChanged<BloomNativeAppleAuthorizationError>? onError,
  }) : super(
          type: 'signInWithApple',
          props: {
            'buttonType': buttonType.name,
            'buttonStyle': buttonStyle.name,
            'scopes': scopes.map((scope) => scope.name).toList(),
            'state': state,
            'nonce': nonce,
            'cornerRadius': cornerRadius,
          },
          events: {
            if (onCredential != null)
              'credential': (event) {
                final credential = BloomNativeAppleCredential.tryParse(event);
                if (credential != null) onCredential(credential);
              },
            if (onError != null)
              'error': (event) {
                final error =
                    BloomNativeAppleAuthorizationError.tryParse(event);
                if (error != null) onError(error);
              },
          },
        ) {
    if (state != null && state.isEmpty) {
      throw ArgumentError.value(state, 'state', 'Must not be empty when set.');
    }
    if (nonce != null && nonce.isEmpty) {
      throw ArgumentError.value(nonce, 'nonce', 'Must not be empty when set.');
    }
    if (cornerRadius != null && (!cornerRadius.isFinite || cornerRadius < 0)) {
      throw ArgumentError.value(
          cornerRadius, 'cornerRadius', 'Must be finite and non-negative.');
    }
  }
}

enum BloomNativePurchaseStatus {
  verified,
  unverified,
  cancelled,
  pending,
  error,
  unknown,
}

@immutable
class BloomNativePurchaseEvent {
  const BloomNativePurchaseEvent({
    required this.productId,
    required this.status,
    this.transactionId,
    this.message,
  });

  final String productId;
  final BloomNativePurchaseStatus status;
  final String? transactionId;
  final String? message;

  static BloomNativePurchaseEvent? tryParse(Object? value) {
    if (value is! Map || value['productId'] is! String) return null;
    for (final key in ['transactionId', 'message']) {
      if (value[key] != null && value[key] is! String) return null;
    }
    final statusName = value['status'];
    final status = BloomNativePurchaseStatus.values
        .where((item) => item.name == statusName);
    if (status.isEmpty) return null;
    return BloomNativePurchaseEvent(
      productId: value['productId'] as String,
      status: status.first,
      transactionId: value['transactionId'] as String?,
      message: value['message'] as String?,
    );
  }
}

/// Displays a native StoreKit product row. The purchase begins only when the
/// person uses StoreKit's own purchase control.
class BloomNativeProductView extends BloomNativeNode {
  BloomNativeProductView({
    super.key,
    required String productId,
    bool prefersPromotionalIcon = false,
    ValueChanged<BloomNativePurchaseEvent>? onPurchaseCompletion,
    ValueChanged<String>? onUnavailable,
  }) : super(
          type: 'storeProduct',
          props: {
            'productId': productId,
            'prefersPromotionalIcon': prefersPromotionalIcon,
          },
          events: _purchaseEvents(onPurchaseCompletion, onUnavailable),
        ) {
    _validateProductIds([productId]);
  }
}

/// Displays Apple's localized StoreKit merchandise and purchase controls.
class BloomNativeStoreView extends BloomNativeNode {
  BloomNativeStoreView({
    super.key,
    required List<String> productIds,
    bool prefersPromotionalIcon = false,
    ValueChanged<BloomNativePurchaseEvent>? onPurchaseCompletion,
    ValueChanged<String>? onUnavailable,
  }) : super(
          type: 'store',
          props: {
            'productIds': List<String>.unmodifiable(productIds),
            'prefersPromotionalIcon': prefersPromotionalIcon,
          },
          events: _purchaseEvents(onPurchaseCompletion, onUnavailable),
        ) {
    _validateProductIds(productIds);
  }
}

/// Displays a native StoreKit subscription group for its product identifiers.
class BloomNativeSubscriptionStoreView extends BloomNativeNode {
  BloomNativeSubscriptionStoreView({
    super.key,
    required List<String> productIds,
    String? marketingContent,
    ValueChanged<BloomNativePurchaseEvent>? onPurchaseCompletion,
    ValueChanged<String>? onUnavailable,
  }) : super(
          type: 'subscriptionStore',
          props: {
            'productIds': List<String>.unmodifiable(productIds),
            'marketingContent': marketingContent,
          },
          events: _purchaseEvents(onPurchaseCompletion, onUnavailable),
        ) {
    _validateProductIds(productIds);
  }
}

Map<String, ValueChanged<Object?>> _purchaseEvents(
  ValueChanged<BloomNativePurchaseEvent>? callback,
  ValueChanged<String>? onUnavailable,
) =>
    {
      if (callback != null)
        'purchaseCompletion': (event) {
          final purchase = BloomNativePurchaseEvent.tryParse(event);
          if (purchase != null) callback(purchase);
        },
      if (onUnavailable != null)
        'unavailable': (event) {
          if (event is String) onUnavailable(event);
        },
    };

void _validateProductIds(List<String> productIds) {
  if (productIds.isEmpty || productIds.any((id) => id.trim().isEmpty)) {
    throw ArgumentError(
        'StoreKit views require non-empty product identifiers.');
  }
  if (productIds.toSet().length != productIds.length) {
    throw ArgumentError('StoreKit product identifiers must be unique.');
  }
}

enum BloomNativePaymentButtonType {
  plain,
  buy,
  setUp,
  inStore,
  donate,
  checkout,
  book,
  subscribe,
  reload,
  addMoney,
  topUp,
  order,
  rent,
  support,
  contribute,
  tip,
  continuePayment,
}

enum BloomNativePaymentButtonStyle { automatic, black, white, whiteOutline }

/// Displays the official Apple Pay button and emits a tap event. This package
/// does not create a payment request or authorize/complete a transaction.
class BloomNativePaymentButton extends BloomNativeNode {
  BloomNativePaymentButton({
    super.key,
    BloomNativePaymentButtonType type = BloomNativePaymentButtonType.buy,
    BloomNativePaymentButtonStyle style = BloomNativePaymentButtonStyle.black,
    double? cornerRadius,
    VoidCallback? onPressed,
  }) : super(
          type: 'applePayButton',
          props: {
            'buttonType': type.name,
            'buttonStyle': style.name,
            'cornerRadius': cornerRadius,
          },
          events: {
            if (onPressed != null) 'press': (_) => onPressed(),
          },
        ) {
    if (cornerRadius != null && (!cornerRadius.isFinite || cornerRadius < 0)) {
      throw ArgumentError.value(
          cornerRadius, 'cornerRadius', 'Must be finite and non-negative.');
    }
  }
}

/// An explicit, invisible review-request service node. Add it only after a
/// meaningful in-app milestone; StoreKit may suppress the system prompt.
class BloomNativeRequestReview extends BloomNativeNode {
  BloomNativeRequestReview({
    super.key,
    VoidCallback? onRequested,
  }) : super(
          type: 'requestReview',
          events: {
            if (onRequested != null) 'requested': (_) => onRequested(),
          },
        );
}
