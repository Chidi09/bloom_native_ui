import 'package:bloom_native_ui/src/native/apple_pay.dart';
import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Apple Pay wrapper serializes a controlled request and child content',
      () {
    final node = BloomNativeApplePay(
      merchantIdentifier: 'merchant.dev.example',
      countryCode: 'US',
      currencyCode: 'USD',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Book', amount: '12.50'),
        BloomNativeApplePaySummaryItem(label: 'Example Shop', amount: '12.50'),
      ],
      supportedNetworks: const {
        BloomNativeApplePayNetwork.visa,
        BloomNativeApplePayNetwork.mastercard,
      },
      shippingMethods: [
        BloomNativeApplePayShippingMethod(
          identifier: 'ground',
          label: 'Ground shipping',
          amount: '4.25',
          detail: 'Arrives in 3–5 days',
        ),
      ],
      shippingType: BloomNativeApplePayShippingType.delivery,
      merchantCapabilities: const {
        BloomNativeApplePayCapability.threeDSecure,
        BloomNativeApplePayCapability.credit,
      },
      requiredShippingContactFields: const {
        BloomNativeApplePayContactField.name,
        BloomNativeApplePayContactField.postalAddress,
      },
      requiredBillingContactFields: const {
        BloomNativeApplePayContactField.postalAddress,
      },
      isPresented: true,
      completion: const BloomNativeApplePayCompletion(
        requestId: 'payment-1',
        attemptId: 1,
        status: BloomNativeApplePayResultStatus.success,
      ),
      child: BloomNativeText('Pay'),
    );
    final tree = BloomNativeTree(node);
    final props = tree.root['props'] as Map;
    expect(tree.root['type'], 'applePayAuthorization');
    expect(props['merchantIdentifier'], 'merchant.dev.example');
    expect(props['countryCode'], 'US');
    expect(props['currencyCode'], 'USD');
    expect(props['isPresented'], isTrue);
    expect(props['hasShippingContactHandler'], isFalse);
    expect(props['hasShippingMethodHandler'], isFalse);
    expect(props['supportedNetworks'], containsAll(['visa', 'mastercard']));
    expect(props['shippingType'], 'delivery');
    expect(props['shippingMethods'], [
      {
        'identifier': 'ground',
        'label': 'Ground shipping',
        'amount': '4.25',
        'detail': 'Arrives in 3–5 days',
      },
    ]);
    expect(props['summaryItems'], [
      {'label': 'Book', 'amount': '12.50', 'type': 'finalAmount'},
      {'label': 'Example Shop', 'amount': '12.50', 'type': 'finalAmount'},
    ]);
    expect((props['completion'] as Map)['attemptId'], 1);
    expect((tree.root['slots'] as Map)['content']['type'], 'text');
    expect(
      const StandardMessageCodec().decodeMessage(
        const StandardMessageCodec().encodeMessage(tree.root),
      ),
      tree.root,
    );
  });

  test('shipping selections dispatch separately with stable response ids', () {
    final contactSelections = <BloomNativeApplePayShippingSelection>[];
    final methodSelections = <BloomNativeApplePayShippingSelection>[];
    final completion = BloomNativeApplePayShippingCompletion(
      requestId: 'request-1',
      selectionId: 'selection-1',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Total', amount: '16.75'),
      ],
      shippingMethods: [
        BloomNativeApplePayShippingMethod(
          identifier: 'express',
          label: 'Express',
          amount: '6.75',
        ),
      ],
      errors: const [
        BloomNativeApplePaySelectionError.contactField(
          field: BloomNativeApplePayContactField.postalAddress,
          message: 'Enter a valid delivery address.',
        ),
      ],
    );
    final tree = BloomNativeTree(BloomNativeApplePay(
      merchantIdentifier: 'merchant.dev.example',
      countryCode: 'US',
      currencyCode: 'USD',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Total', amount: '10.00'),
      ],
      supportedNetworks: const {BloomNativeApplePayNetwork.visa},
      isPresented: true,
      shippingCompletion: completion,
      child: BloomNativeText('Pay'),
      onShippingContactSelected: contactSelections.add,
      onShippingMethodSelected: methodSelections.add,
    ));
    final props = tree.root['props'] as Map;
    expect(props['hasShippingContactHandler'], isTrue);
    expect(props['hasShippingMethodHandler'], isTrue);
    expect((props['shippingCompletion'] as Map)['selectionId'], 'selection-1');
    expect(
      ((props['shippingCompletion'] as Map)['errors'] as List).single,
      {
        'type': 'contactField',
        'message': 'Enter a valid delivery address.',
        'contactField': 'postalAddress',
      },
    );
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'shippingContactSelected',
        'value': {
          'requestId': 'request-1',
          'selectionId': 'selection-2',
          'type': 'contact',
          'contact': {
            'givenName': 'Ada',
            'postalAddress': {'postalCode': '10001'},
          },
        },
      }),
      isTrue,
    );
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'shippingMethodSelected',
        'value': {
          'requestId': 'request-1',
          'selectionId': 'selection-3',
          'type': 'method',
          'shippingMethodIdentifier': 'express',
        },
      }),
      isTrue,
    );
    expect(contactSelections.single.selectionId, 'selection-2');
    expect(contactSelections.single.contact?.givenName, 'Ada');
    expect(methodSelections.single.selectionId, 'selection-3');
    expect(methodSelections.single.shippingMethodIdentifier, 'express');
    expect(methodSelections.single.type,
        BloomNativeApplePayShippingSelectionType.method);
  });

  test('shipping handler-presence flags are independent', () {
    final tree = BloomNativeTree(BloomNativeApplePay(
      merchantIdentifier: 'merchant.dev.example',
      countryCode: 'US',
      currencyCode: 'USD',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Total', amount: '1'),
      ],
      supportedNetworks: const {BloomNativeApplePayNetwork.visa},
      isPresented: false,
      child: BloomNativeText('Pay'),
      onShippingContactSelected: (_) {},
    ));
    final props = tree.root['props'] as Map;
    expect(props['hasShippingContactHandler'], isTrue);
    expect(props['hasShippingMethodHandler'], isFalse);
  });

  test('payment method, coupon, and merchant updates use typed one-shot ids', () {
    BloomNativeApplePayPaymentMethodSelection? paymentMethod;
    BloomNativeApplePayCouponSelection? coupon;
    BloomNativeApplePayMerchantSessionRequest? merchantRequest;
    final tree = BloomNativeTree(BloomNativeApplePay(
      merchantIdentifier: 'merchant.dev.example',
      countryCode: 'US',
      currencyCode: 'USD',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Total', amount: '10.00'),
      ],
      supportedNetworks: const {BloomNativeApplePayNetwork.visa},
      isPresented: true,
      paymentMethodCompletion: BloomNativeApplePaySummaryUpdateCompletion(
        requestId: 'request-1',
        selectionId: 'method-1',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '11.25'),
        ],
        error: 'This card is not accepted.',
      ),
      couponCompletion: BloomNativeApplePaySummaryUpdateCompletion(
        requestId: 'request-1',
        selectionId: 'coupon-1',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '8.50'),
        ],
        error: 'Code expired.',
        errorType: BloomNativeApplePayUpdateErrorType.expiredCoupon,
      ),
      merchantSessionCompletion: BloomNativeApplePayMerchantSessionCompletion(
        requestId: 'request-1',
        updateId: 'merchant-1',
        merchantSession: const {
          'epochTimestamp': 123,
          'merchantSessionIdentifier': 'opaque-session',
          'nested': {'value': true},
        },
      ),
      child: BloomNativeText('Pay'),
      onPaymentMethodSelected: (value) => paymentMethod = value,
      onCouponCodeChanged: (value) => coupon = value,
      onMerchantSessionRequested: (value) => merchantRequest = value,
    ));
    final props = tree.root['props'] as Map;
    expect(props['hasPaymentMethodHandler'], isTrue);
    expect(props['supportsCouponCode'], isTrue);
    expect(props['hasMerchantSessionHandler'], isTrue);
    expect((props['paymentMethodCompletion'] as Map)['selectionId'], 'method-1');
    expect((props['couponCompletion'] as Map)['errorType'], 'expiredCoupon');
    expect(
      (props['merchantSessionCompletion'] as Map)['merchantSession'],
      containsPair('merchantSessionIdentifier', 'opaque-session'),
    );

    expect(tree.dispatch({
      'id': 'root',
      'name': 'paymentMethodSelected',
      'value': {
        'requestId': 'request-1',
        'selectionId': 'method-2',
        'paymentMethod': {
          'network': 'Visa',
          'displayName': 'Visa 1234',
          'type': 'credit',
        },
      },
    }), isTrue);
    expect(tree.dispatch({
      'id': 'root',
      'name': 'couponCodeChanged',
      'value': {
        'requestId': 'request-1',
        'selectionId': 'coupon-2',
        'code': 'SAVE10',
      },
    }), isTrue);
    expect(tree.dispatch({
      'id': 'root',
      'name': 'merchantSessionRequested',
      'value': {'requestId': 'request-1', 'updateId': 'merchant-2'},
    }), isTrue);
    expect(paymentMethod?.selectionId, 'method-2');
    expect(paymentMethod?.paymentMethod.type,
        BloomNativeApplePayPaymentMethodType.credit);
    expect(coupon?.code, 'SAVE10');
    expect(merchantRequest?.updateId, 'merchant-2');
  });

  test('merchant session response accepts only JSON dictionaries', () {
    expect(
      () => BloomNativeApplePayMerchantSessionCompletion(
        requestId: 'request-1',
        updateId: 'merchant-1',
        merchantSession: const {'invalid': Object()},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePayMerchantSessionCompletion(
        requestId: 'request-1',
        updateId: 'merchant-1',
        merchantSession: const {},
      ),
      throwsArgumentError,
    );
    expect(
      BloomNativeApplePayMerchantSessionCompletion.failure(
        requestId: 'request-1',
        updateId: 'merchant-2',
      ).toMap(),
      {
        'requestId': 'request-1',
        'updateId': 'merchant-2',
        'status': 'failure',
      },
    );
  });

  test('shipping methods and completion totals retain exact decimal strings',
      () {
    final method = BloomNativeApplePayShippingMethod(
        identifier: 'local', label: 'Local pickup', amount: '0.00');
    expect(method.toMap()['amount'], '0.00');
    expect(
      () => BloomNativeApplePayShippingMethod(
          identifier: 'invalid', label: 'Invalid', amount: '-0.01'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePay(
        merchantIdentifier: 'merchant.dev.example',
        countryCode: 'US',
        currencyCode: 'USD',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '1')
        ],
        supportedNetworks: const {BloomNativeApplePayNetwork.visa},
        shippingMethods: [method, method],
        isPresented: false,
        child: BloomNativeText('Pay'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePayShippingCompletion(
        requestId: 'request-1',
        selectionId: 'selection-1',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '-0.01'),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('authorization callback decodes token and privacy-limited contacts', () {
    BloomNativeApplePayAuthorization? authorization;
    String? finished;
    String? cancelled;
    BloomNativeApplePayError? error;
    final tree = BloomNativeTree(BloomNativeApplePay(
      merchantIdentifier: 'merchant.dev.example',
      countryCode: 'GB',
      currencyCode: 'GBP',
      summaryItems: [
        BloomNativeApplePaySummaryItem(label: 'Total', amount: '10')
      ],
      supportedNetworks: const {BloomNativeApplePayNetwork.visa},
      isPresented: false,
      child: BloomNativeText('Pay'),
      onAuthorized: (value) => authorization = value,
      onFinished: (value) => finished = value,
      onCancelled: (value) => cancelled = value,
      onError: (value) => error = value,
    ));
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'authorized',
        'value': {
          'requestId': 'request-a',
          'attemptId': 2,
          'paymentDataBase64': 'eyJ2ZXJzaW9uIjoiRUNfdjEifQ==',
          'transactionIdentifier': 'txn-123',
          'network': 'Visa',
          'displayName': 'Visa 1234',
          'billingContact': {
            'givenName': 'Ada',
            'emailAddress': 'ada@example.com',
            'postalAddress': {'isoCountryCode': 'GB', 'postalCode': 'SW1A 1AA'},
          },
          'shippingContact': null,
        },
      }),
      isTrue,
    );
    expect(authorization?.requestId, 'request-a');
    expect(authorization?.attemptId, 2);
    expect(authorization?.transactionIdentifier, 'txn-123');
    expect(authorization?.billingContact?.givenName, 'Ada');
    expect(
        authorization?.billingContact?.postalAddress['isoCountryCode'], 'GB');

    expect(
        tree.dispatch({'id': 'root', 'name': 'finished', 'value': 'request-a'}),
        isTrue);
    expect(
        tree.dispatch(
            {'id': 'root', 'name': 'cancelled', 'value': 'request-a'}),
        isTrue);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'error',
        'value': {
          'requestId': 'request-a',
          'code': 'authorizationTimedOut',
          'message': 'timed out',
        },
      }),
      isTrue,
    );
    expect(finished, 'request-a');
    expect(cancelled, 'request-a');
    expect(error?.code, 'authorizationTimedOut');
  });

  test(
      'malformed authorization payloads and request configuration are rejected',
      () {
    expect(
      BloomNativeApplePayAuthorization.tryParse({
        'requestId': 'request-a',
        'attemptId': 1,
        'paymentDataBase64': 'data',
        'transactionIdentifier': 'txn',
        'billingContact': {'emailAddress': 12},
      }),
      isNull,
    );
    expect(
      BloomNativeApplePayContact.tryParse({'postalAddress': 'not a map'}),
      isNull,
    );
    expect(
      () => BloomNativeApplePaySummaryItem(label: '', amount: '1'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePaySummaryItem(label: 'Total', amount: 'NaN'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePaySummaryItem(label: 'Total', amount: '1e3'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePaySummaryItem(label: 'Total', amount: '1.0000'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePay(
        merchantIdentifier: 'merchant.dev.example',
        countryCode: 'US',
        currencyCode: 'USD',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '-0.01')
        ],
        supportedNetworks: const {BloomNativeApplePayNetwork.visa},
        isPresented: false,
        child: BloomNativeText('Pay'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePay(
        merchantIdentifier: '',
        countryCode: 'USA',
        currencyCode: 'USD',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '1')
        ],
        supportedNetworks: const {BloomNativeApplePayNetwork.visa},
        isPresented: false,
        child: BloomNativeText('Pay'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplePay(
        merchantIdentifier: 'merchant.dev.example',
        countryCode: 'US',
        currencyCode: 'US',
        summaryItems: [
          BloomNativeApplePaySummaryItem(label: 'Total', amount: '1')
        ],
        supportedNetworks: const {BloomNativeApplePayNetwork.visa},
        isPresented: false,
        child: BloomNativeText('Pay'),
      ),
      throwsArgumentError,
    );
  });
}
