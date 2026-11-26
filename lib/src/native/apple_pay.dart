import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativeApplePayNetwork {
  visa,
  mastercard,
  amex,
  discover,
  chinaUnionPay,
  interac,
  jcb,
  maestro,
}

enum BloomNativeApplePayCapability { threeDSecure, emv, credit, debit }

enum BloomNativeApplePayContactField {
  name,
  emailAddress,
  phoneNumber,
  postalAddress
}

enum BloomNativeApplePayItemType { finalAmount, pending }

/// The localized kind of fulfillment shown by the Apple Pay sheet.
enum BloomNativeApplePayShippingType {
  shipping,
  delivery,
  storePickup,
  servicePickup,
}

@immutable
class BloomNativeApplePayShippingMethod {
  BloomNativeApplePayShippingMethod({
    required this.identifier,
    required this.label,
    required this.amount,
    this.detail,
  }) {
    if (identifier.trim().isEmpty) {
      throw ArgumentError.value(identifier, 'identifier', 'Must not be empty.');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'Must not be empty.');
    }
    if (!_isNonNegativeApplePayMoney(amount)) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Use a non-negative decimal string with up to 12 integer and 3 fraction digits.',
      );
    }
  }

  /// Merchant-defined identifier returned by PassKit after authorization.
  final String identifier;
  final String label;

  /// Exact decimal amount, such as `4.95`; no binary floating-point conversion.
  final String amount;
  final String? detail;

  Map<String, Object?> toMap() => {
        'identifier': identifier,
        'label': label,
        'amount': amount,
        'detail': detail,
      };
}

enum BloomNativeApplePayAddressField {
  street,
  city,
  subAdministrativeArea,
  state,
  postalCode,
  country,
  isoCountryCode,
  subLocality,
}

enum BloomNativeApplePaySelectionErrorType {
  contactField,
  shippingAddressField,
  shippingAddressUnserviceable,
  message,
}

/// A PassKit display error returned for a shipping selection.
@immutable
class BloomNativeApplePaySelectionError {
  const BloomNativeApplePaySelectionError({
    required this.type,
    required this.message,
    this.contactField,
    this.addressField,
  })  : assert(message != ''),
        assert(
          (type == BloomNativeApplePaySelectionErrorType.contactField) ==
                  (contactField != null) &&
              (type ==
                      BloomNativeApplePaySelectionErrorType
                          .shippingAddressField) ==
                  (addressField != null),
        );

  const BloomNativeApplePaySelectionError.contactField({
    required BloomNativeApplePayContactField field,
    required String message,
  }) : this(
          type: BloomNativeApplePaySelectionErrorType.contactField,
          message: message,
          contactField: field,
        );

  const BloomNativeApplePaySelectionError.shippingAddressField({
    required BloomNativeApplePayAddressField field,
    required String message,
  }) : this(
          type: BloomNativeApplePaySelectionErrorType.shippingAddressField,
          message: message,
          addressField: field,
        );

  const BloomNativeApplePaySelectionError.unserviceable(String message)
      : this(
          type: BloomNativeApplePaySelectionErrorType
              .shippingAddressUnserviceable,
          message: message,
        );

  const BloomNativeApplePaySelectionError.message(String message)
      : this(
          type: BloomNativeApplePaySelectionErrorType.message,
          message: message,
        );

  final BloomNativeApplePaySelectionErrorType type;
  final String message;
  final BloomNativeApplePayContactField? contactField;
  final BloomNativeApplePayAddressField? addressField;

  Map<String, Object?> toMap() => {
        'type': type.name,
        'message': message,
        if (contactField != null) 'contactField': contactField!.name,
        if (addressField != null) 'addressField': addressField!.name,
      };
}

enum BloomNativeApplePayShippingSelectionType { contact, method }

enum BloomNativeApplePayPaymentMethodType { debit, credit, prepaid, store }
enum BloomNativeApplePayUpdateErrorType { message, invalidCoupon, expiredCoupon }

@immutable
class BloomNativeApplePayPaymentMethod {
  const BloomNativeApplePayPaymentMethod({
    this.network,
    this.displayName,
    this.type,
  });

  final String? network;
  final String? displayName;
  final BloomNativeApplePayPaymentMethodType? type;

  static BloomNativeApplePayPaymentMethod? tryParse(Object? value) {
    if (value is! Map) return null;
    for (final key in ['network', 'displayName', 'type']) {
      if (value[key] != null && value[key] is! String) return null;
    }
    final rawType = value['type'] as String?;
    BloomNativeApplePayPaymentMethodType? type;
    if (rawType != null) {
      for (final candidate in BloomNativeApplePayPaymentMethodType.values) {
        if (candidate.name == rawType) type = candidate;
      }
    }
    if (rawType != null && type == null) return null;
    return BloomNativeApplePayPaymentMethod(
      network: value['network'] as String?,
      displayName: value['displayName'] as String?,
      type: type,
    );
  }
}

@immutable
class BloomNativeApplePayPaymentMethodSelection {
  const BloomNativeApplePayPaymentMethodSelection({
    required this.requestId,
    required this.selectionId,
    required this.paymentMethod,
  });

  final String requestId;
  final String selectionId;
  final BloomNativeApplePayPaymentMethod paymentMethod;

  static BloomNativeApplePayPaymentMethodSelection? tryParse(Object? value) {
    if (value is! Map || value['requestId'] is! String ||
        value['selectionId'] is! String) {
      return null;
    }
    final method = BloomNativeApplePayPaymentMethod.tryParse(value['paymentMethod']);
    if (method == null) return null;
    return BloomNativeApplePayPaymentMethodSelection(
      requestId: value['requestId'] as String,
      selectionId: value['selectionId'] as String,
      paymentMethod: method,
    );
  }
}

@immutable
class BloomNativeApplePayCouponSelection {
  const BloomNativeApplePayCouponSelection({
    required this.requestId,
    required this.selectionId,
    required this.code,
  });

  final String requestId;
  final String selectionId;
  /// Empty means the person cleared the code.
  final String code;

  static BloomNativeApplePayCouponSelection? tryParse(Object? value) {
    if (value is! Map || value['requestId'] is! String ||
        value['selectionId'] is! String || value['code'] is! String) {
      return null;
    }
    return BloomNativeApplePayCouponSelection(
      requestId: value['requestId'] as String,
      selectionId: value['selectionId'] as String,
      code: value['code'] as String,
    );
  }
}

@immutable
class BloomNativeApplePayMerchantSessionRequest {
  const BloomNativeApplePayMerchantSessionRequest({
    required this.requestId,
    required this.updateId,
  });

  final String requestId;
  final String updateId;

  static BloomNativeApplePayMerchantSessionRequest? tryParse(Object? value) {
    if (value is! Map || value['requestId'] is! String ||
        value['updateId'] is! String) {
      return null;
    }
    return BloomNativeApplePayMerchantSessionRequest(
      requestId: value['requestId'] as String,
      updateId: value['updateId'] as String,
    );
  }
}

/// A JSON merchant session returned by the app's trusted merchant backend.
enum BloomNativeApplePayMerchantSessionStatus { success, failure }

@immutable
class BloomNativeApplePayMerchantSessionCompletion {
  BloomNativeApplePayMerchantSessionCompletion({
    required this.requestId,
    required this.updateId,
    required Map<String, Object?> merchantSession,
  })  : status = BloomNativeApplePayMerchantSessionStatus.success,
        merchantSession = Map.unmodifiable(merchantSession) {
    if (requestId.isEmpty || updateId.isEmpty || merchantSession.isEmpty ||
        !_isJsonObject(merchantSession)) {
      throw ArgumentError('A successful merchant session needs matching ids and a non-empty JSON object.');
    }
  }

  const BloomNativeApplePayMerchantSessionCompletion.failure({
    required this.requestId,
    required this.updateId,
  })  : status = BloomNativeApplePayMerchantSessionStatus.failure,
        merchantSession = null;

  final String requestId;
  final String updateId;
  final BloomNativeApplePayMerchantSessionStatus status;
  final Map<String, Object?>? merchantSession;

  Map<String, Object?> toMap() => {
        'requestId': requestId,
        'updateId': updateId,
        'status': status.name,
        if (merchantSession != null) 'merchantSession': merchantSession,
      };
}

bool _isJsonObject(Object? value) {
  if (value == null || value is String || value is bool || value is num) return true;
  if (value is List) return value.every(_isJsonObject);
  if (value is Map) {
    return value.entries.every((entry) =>
        entry.key is String && _isJsonObject(entry.value));
  }
  return false;
}

@immutable
class BloomNativeApplePaySummaryUpdateCompletion {
  BloomNativeApplePaySummaryUpdateCompletion({
    required this.requestId,
    required this.selectionId,
    required List<BloomNativeApplePaySummaryItem> summaryItems,
    List<BloomNativeApplePayShippingMethod>? shippingMethods,
    this.error,
    this.errorType = BloomNativeApplePayUpdateErrorType.message,
  })  : summaryItems = List.unmodifiable(summaryItems),
        shippingMethods = shippingMethods == null
            ? null
            : List.unmodifiable(shippingMethods) {
    if (requestId.isEmpty || selectionId.isEmpty || summaryItems.isEmpty ||
        summaryItems.last.type != BloomNativeApplePayItemType.finalAmount ||
        !_isNonNegativeApplePayMoney(summaryItems.last.amount)) {
      throw ArgumentError('A summary update needs matching ids and a non-negative final total.');
    }
  }

  final String requestId;
  final String selectionId;
  final List<BloomNativeApplePaySummaryItem> summaryItems;
  final List<BloomNativeApplePayShippingMethod>? shippingMethods;
  final String? error;
  final BloomNativeApplePayUpdateErrorType errorType;

  Map<String, Object?> toMap() => {
        'requestId': requestId,
        'selectionId': selectionId,
        'summaryItems': summaryItems.map((item) => item.toMap()).toList(),
        if (shippingMethods != null)
          'shippingMethods': shippingMethods!.map((method) => method.toMap()).toList(),
        'error': error,
        'errorType': error == null ? null : errorType.name,
      };
}

@immutable
class BloomNativeApplePayShippingSelection {
  const BloomNativeApplePayShippingSelection({
    required this.requestId,
    required this.selectionId,
    required this.type,
    this.contact,
    this.shippingMethodIdentifier,
  });

  final String requestId;

  /// Unique to this PassKit selection callback and echoed to its completion.
  final String selectionId;
  final BloomNativeApplePayShippingSelectionType type;
  final BloomNativeApplePayContact? contact;
  final String? shippingMethodIdentifier;

  static BloomNativeApplePayShippingSelection? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        value['selectionId'] is! String ||
        value['type'] is! String) {
      return null;
    }
    BloomNativeApplePayShippingSelectionType? type;
    for (final candidate in BloomNativeApplePayShippingSelectionType.values) {
      if (candidate.name == value['type']) {
        type = candidate;
        break;
      }
    }
    if (type == null) return null;
    final contact = BloomNativeApplePayContact.tryParse(value['contact']);
    if (value['contact'] != null && contact == null) return null;
    if (value['shippingMethodIdentifier'] != null &&
        value['shippingMethodIdentifier'] is! String) {
      return null;
    }
    if (type == BloomNativeApplePayShippingSelectionType.contact &&
        (contact == null || value['shippingMethodIdentifier'] != null)) {
      return null;
    }
    if (type == BloomNativeApplePayShippingSelectionType.method &&
        (value['shippingMethodIdentifier'] is! String || contact != null)) {
      return null;
    }
    return BloomNativeApplePayShippingSelection(
      requestId: value['requestId'] as String,
      selectionId: value['selectionId'] as String,
      type: type,
      contact: contact,
      shippingMethodIdentifier: value['shippingMethodIdentifier'] as String?,
    );
  }
}

/// One-shot response to a shipping contact or method selection.
@immutable
class BloomNativeApplePayShippingCompletion {
  BloomNativeApplePayShippingCompletion({
    required this.requestId,
    required this.selectionId,
    required List<BloomNativeApplePaySummaryItem> summaryItems,
    List<BloomNativeApplePayShippingMethod>? shippingMethods,
    List<BloomNativeApplePaySelectionError> errors = const [],
  })  : summaryItems = List.unmodifiable(summaryItems),
        shippingMethods =
            shippingMethods == null ? null : List.unmodifiable(shippingMethods),
        errors = List.unmodifiable(errors) {
    if (requestId.isEmpty || selectionId.isEmpty) {
      throw ArgumentError('requestId and selectionId must not be empty.');
    }
    if (summaryItems.isEmpty ||
        summaryItems.last.type != BloomNativeApplePayItemType.finalAmount ||
        !_isNonNegativeApplePayMoney(summaryItems.last.amount)) {
      throw ArgumentError(
        'The final Apple Pay summary item must be a non-negative total.',
      );
    }
  }

  final String requestId;
  final String selectionId;
  final List<BloomNativeApplePaySummaryItem> summaryItems;

  /// When omitted, retain the current options (use an empty list to clear them).
  final List<BloomNativeApplePayShippingMethod>? shippingMethods;
  final List<BloomNativeApplePaySelectionError> errors;

  Map<String, Object?> toMap() => {
        'requestId': requestId,
        'selectionId': selectionId,
        'summaryItems': summaryItems.map((item) => item.toMap()).toList(),
        if (shippingMethods != null)
          'shippingMethods':
              shippingMethods!.map((method) => method.toMap()).toList(),
        'errors': errors.map((error) => error.toMap()).toList(),
      };
}

@immutable
class BloomNativeApplePaySummaryItem {
  BloomNativeApplePaySummaryItem({
    required this.label,
    required this.amount,
    this.type = BloomNativeApplePayItemType.finalAmount,
  }) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'Must not be empty.');
    }
    if (!_applePayMoneyPattern.hasMatch(amount)) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Use a decimal string with up to 12 integer and 3 fraction digits.',
      );
    }
  }

  final String label;

  /// Exact decimal representation, such as `9.99`; avoids binary float drift.
  final String amount;
  final BloomNativeApplePayItemType type;

  Map<String, Object?> toMap() => {
        'label': label,
        'amount': amount,
        'type': type.name,
      };
}

final _applePayMoneyPattern =
    RegExp(r'^-?(?:0|[1-9][0-9]{0,11})(?:\.[0-9]{1,3})?$');

@immutable
class BloomNativeApplePayContact {
  const BloomNativeApplePayContact({
    this.givenName,
    this.middleName,
    this.familyName,
    this.emailAddress,
    this.phoneNumber,
    this.postalAddress = const {},
  });

  final String? givenName;
  final String? middleName;
  final String? familyName;
  final String? emailAddress;
  final String? phoneNumber;
  final Map<String, Object?> postalAddress;

  static BloomNativeApplePayContact? tryParse(Object? value) {
    if (value == null) return null;
    if (value is! Map) return null;
    const stringFields = [
      'givenName',
      'middleName',
      'familyName',
      'emailAddress',
      'phoneNumber',
    ];
    for (final key in stringFields) {
      if (value[key] != null && value[key] is! String) return null;
    }
    final rawPostal = value['postalAddress'];
    if (rawPostal != null && rawPostal is! Map) return null;
    final postal = <String, Object?>{};
    if (rawPostal is Map) {
      for (final entry in rawPostal.entries) {
        if (entry.key is! String || entry.value is! String) return null;
        postal[entry.key as String] = entry.value as String;
      }
    }
    return BloomNativeApplePayContact(
      givenName: value['givenName'] as String?,
      middleName: value['middleName'] as String?,
      familyName: value['familyName'] as String?,
      emailAddress: value['emailAddress'] as String?,
      phoneNumber: value['phoneNumber'] as String?,
      postalAddress: Map.unmodifiable(postal),
    );
  }
}

@immutable
class BloomNativeApplePayAuthorization {
  const BloomNativeApplePayAuthorization({
    required this.requestId,
    required this.attemptId,
    required this.paymentDataBase64,
    required this.transactionIdentifier,
    this.network,
    this.displayName,
    this.billingContact,
    this.shippingContact,
  });

  final String requestId;
  final int attemptId;

  /// Base64 encoding of PassKit's encrypted payment token data.
  final String paymentDataBase64;
  final String transactionIdentifier;
  final String? network;
  final String? displayName;
  final BloomNativeApplePayContact? billingContact;
  final BloomNativeApplePayContact? shippingContact;

  static BloomNativeApplePayAuthorization? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        value['attemptId'] is! int ||
        value['paymentDataBase64'] is! String ||
        value['transactionIdentifier'] is! String) {
      return null;
    }
    for (final key in ['network', 'displayName']) {
      if (value[key] != null && value[key] is! String) return null;
    }
    final billing =
        BloomNativeApplePayContact.tryParse(value['billingContact']);
    final shipping =
        BloomNativeApplePayContact.tryParse(value['shippingContact']);
    if (value['billingContact'] != null && billing == null) return null;
    if (value['shippingContact'] != null && shipping == null) return null;
    return BloomNativeApplePayAuthorization(
      requestId: value['requestId'] as String,
      attemptId: value['attemptId'] as int,
      paymentDataBase64: value['paymentDataBase64'] as String,
      transactionIdentifier: value['transactionIdentifier'] as String,
      network: value['network'] as String?,
      displayName: value['displayName'] as String?,
      billingContact: billing,
      shippingContact: shipping,
    );
  }
}

enum BloomNativeApplePayResultStatus { success, failure }

/// A controlled, one-shot response to a native authorization event. Echo the
/// `requestId` from [BloomNativeApplePayAuthorization] to prevent stale replies
/// from completing another authorization sheet.
@immutable
class BloomNativeApplePayCompletion {
  const BloomNativeApplePayCompletion({
    required this.requestId,
    required this.attemptId,
    required this.status,
    this.message,
    this.errors = const [],
  })  : assert(requestId != ''),
        assert(attemptId > 0);

  final String requestId;
  final int attemptId;
  final BloomNativeApplePayResultStatus status;
  final String? message;
  final List<String> errors;

  Map<String, Object?> toMap() => {
        'requestId': requestId,
        'attemptId': attemptId,
        'status': status.name,
        'message': message,
        'errors': errors,
      };
}

@immutable
class BloomNativeApplePayError {
  const BloomNativeApplePayError({
    required this.requestId,
    required this.code,
    required this.message,
  });

  final String requestId;
  final String code;
  final String message;

  static BloomNativeApplePayError? tryParse(Object? value) {
    if (value is! Map ||
        value['requestId'] is! String ||
        value['code'] is! String ||
        value['message'] is! String) {
      return null;
    }
    return BloomNativeApplePayError(
      requestId: value['requestId'] as String,
      code: value['code'] as String,
      message: value['message'] as String,
    );
  }
}

/// Hosts the system Apple Pay authorization sheet as a controlled native
/// presentation. Set [isPresented] to true from the app's own payment action,
/// process the returned encrypted token on a trusted backend, and pass a
/// matching [completion] result back through state.
class BloomNativeApplePay extends BloomNativeNode {
  BloomNativeApplePay({
    super.key,
    required String merchantIdentifier,
    required String countryCode,
    required String currencyCode,
    required List<BloomNativeApplePaySummaryItem> summaryItems,
    required Set<BloomNativeApplePayNetwork> supportedNetworks,
    List<BloomNativeApplePayShippingMethod> shippingMethods = const [],
    BloomNativeApplePayShippingType shippingType =
        BloomNativeApplePayShippingType.shipping,
    required BloomNativeNode child,
    required bool isPresented,
    Set<BloomNativeApplePayCapability> merchantCapabilities = const {
      BloomNativeApplePayCapability.threeDSecure,
    },
    Set<BloomNativeApplePayContactField> requiredBillingContactFields =
        const {},
    Set<BloomNativeApplePayContactField> requiredShippingContactFields =
        const {},
    BloomNativeApplePayCompletion? completion,
    BloomNativeApplePayShippingCompletion? shippingCompletion,
    BloomNativeApplePaySummaryUpdateCompletion? paymentMethodCompletion,
    BloomNativeApplePaySummaryUpdateCompletion? couponCompletion,
    BloomNativeApplePayMerchantSessionCompletion? merchantSessionCompletion,
    ValueChanged<String>? onPresented,
    ValueChanged<BloomNativeApplePayAuthorization>? onAuthorized,
    ValueChanged<BloomNativeApplePayShippingSelection>?
        onShippingContactSelected,
    ValueChanged<BloomNativeApplePayShippingSelection>?
        onShippingMethodSelected,
    ValueChanged<BloomNativeApplePayPaymentMethodSelection>?
        onPaymentMethodSelected,
    ValueChanged<BloomNativeApplePayCouponSelection>? onCouponCodeChanged,
    ValueChanged<BloomNativeApplePayMerchantSessionRequest>?
        onMerchantSessionRequested,
    ValueChanged<String>? onFinished,
    ValueChanged<String>? onCancelled,
    ValueChanged<BloomNativeApplePayError>? onError,
  }) : super(
          type: 'applePayAuthorization',
          props: {
            'merchantIdentifier': merchantIdentifier,
            'countryCode': countryCode,
            'currencyCode': currencyCode,
            'summaryItems': summaryItems.map((item) => item.toMap()).toList(),
            'supportedNetworks':
                supportedNetworks.map((item) => item.name).toList(),
            'shippingMethods':
                shippingMethods.map((method) => method.toMap()).toList(),
            'shippingType': shippingType.name,
            'merchantCapabilities':
                merchantCapabilities.map((item) => item.name).toList(),
            'requiredBillingContactFields':
                requiredBillingContactFields.map((item) => item.name).toList(),
            'requiredShippingContactFields':
                requiredShippingContactFields.map((item) => item.name).toList(),
            'isPresented': isPresented,
            'hasShippingContactHandler': onShippingContactSelected != null,
            'hasShippingMethodHandler': onShippingMethodSelected != null,
            'hasPaymentMethodHandler': onPaymentMethodSelected != null,
            'hasCouponCodeHandler': onCouponCodeChanged != null,
            'supportsCouponCode': onCouponCodeChanged != null,
            'hasMerchantSessionHandler': onMerchantSessionRequested != null,
            'completion': completion?.toMap(),
            'shippingCompletion': shippingCompletion?.toMap(),
            'paymentMethodCompletion': paymentMethodCompletion?.toMap(),
            'couponCompletion': couponCompletion?.toMap(),
            'merchantSessionCompletion': merchantSessionCompletion?.toMap(),
          },
          slots: {'content': child},
          events: {
            if (onPresented != null)
              'presented': (event) {
                if (event is String) onPresented(event);
              },
            if (onAuthorized != null)
              'authorized': (event) {
                final authorization =
                    BloomNativeApplePayAuthorization.tryParse(event);
                if (authorization != null) onAuthorized(authorization);
              },
            if (onShippingContactSelected != null)
              'shippingContactSelected': (event) {
                final selection =
                    BloomNativeApplePayShippingSelection.tryParse(event);
                if (selection?.type ==
                    BloomNativeApplePayShippingSelectionType.contact) {
                  onShippingContactSelected(selection!);
                }
              },
            if (onShippingMethodSelected != null)
              'shippingMethodSelected': (event) {
                final selection =
                    BloomNativeApplePayShippingSelection.tryParse(event);
                if (selection?.type ==
                    BloomNativeApplePayShippingSelectionType.method) {
                  onShippingMethodSelected(selection!);
                }
              },
            if (onPaymentMethodSelected != null)
              'paymentMethodSelected': (event) {
                final selection =
                    BloomNativeApplePayPaymentMethodSelection.tryParse(event);
                if (selection != null) onPaymentMethodSelected(selection);
              },
            if (onCouponCodeChanged != null)
              'couponCodeChanged': (event) {
                final selection = BloomNativeApplePayCouponSelection.tryParse(event);
                if (selection != null) onCouponCodeChanged(selection);
              },
            if (onMerchantSessionRequested != null)
              'merchantSessionRequested': (event) {
                final request =
                    BloomNativeApplePayMerchantSessionRequest.tryParse(event);
                if (request != null) onMerchantSessionRequested(request);
              },
            if (onFinished != null)
              'finished': (event) {
                if (event is String) onFinished(event);
              },
            if (onCancelled != null)
              'cancelled': (event) {
                if (event is String) onCancelled(event);
              },
            if (onError != null)
              'error': (event) {
                final error = BloomNativeApplePayError.tryParse(event);
                if (error != null) onError(error);
              },
          },
        ) {
    if (merchantIdentifier.trim().isEmpty) {
      throw ArgumentError.value(
        merchantIdentifier,
        'merchantIdentifier',
        'Must not be empty.',
      );
    }
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(countryCode)) {
      throw ArgumentError.value(
          countryCode, 'countryCode', 'Use a two-letter ISO country code.');
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currencyCode)) {
      throw ArgumentError.value(currencyCode, 'currencyCode',
          'Use a three-letter ISO 4217 currency code.');
    }
    if (summaryItems.isEmpty ||
        supportedNetworks.isEmpty ||
        merchantCapabilities.isEmpty) {
      throw ArgumentError(
          'Apple Pay requires summary items, networks and capabilities.');
    }
    final total = summaryItems.last;
    if (total.type != BloomNativeApplePayItemType.finalAmount ||
        !_isNonNegativeApplePayMoney(total.amount)) {
      throw ArgumentError(
          'The final Apple Pay summary item must be a non-negative total.');
    }
    if (shippingMethods.map((method) => method.identifier).toSet().length !=
        shippingMethods.length) {
      throw ArgumentError(
          'Apple Pay shipping method identifiers must be unique.');
    }
  }
}

bool _isNonNegativeApplePayMoney(String amount) {
  if (!amount.startsWith('-')) return true;
  return RegExp(r'^-0(?:\.0{1,3})?$').hasMatch(amount);
}
