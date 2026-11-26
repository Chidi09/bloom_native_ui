import 'package:bloom_native_ui/src/native/commerce_auth.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'Apple authorization serializes scopes, state and nonce and decodes events',
      () {
    BloomNativeAppleCredential? credential;
    BloomNativeAppleAuthorizationError? error;
    final node = BloomNativeSignInWithApple(
      state: 'csrf-token',
      nonce: 'sha256-nonce',
      scopes: const {BloomNativeAppleScope.email},
      buttonType: BloomNativeAppleButtonType.continueSignIn,
      buttonStyle: BloomNativeAppleButtonStyle.whiteOutline,
      cornerRadius: 10,
      onCredential: (value) => credential = value,
      onError: (value) => error = value,
    );
    final tree = BloomNativeTree(node);
    final props = tree.root['props'] as Map;
    expect(tree.root['type'], 'signInWithApple');
    expect(props['scopes'], ['email']);
    expect(props['state'], 'csrf-token');
    expect(props['nonce'], 'sha256-nonce');
    expect(props['buttonType'], 'continueSignIn');
    expect(props['buttonStyle'], 'whiteOutline');
    expect(
      const StandardMessageCodec().decodeMessage(
        const StandardMessageCodec().encodeMessage(tree.root),
      ),
      tree.root,
    );

    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'credential',
        'value': {
          'userIdentifier': 'apple-user',
          'state': 'csrf-token',
          'email': 'person@example.com',
          'givenName': 'Ada',
          'familyName': 'Lovelace',
          'identityToken': 'signed-jwt',
          'authorizationCode': 'one-time-code',
          'realUserStatus': 'likelyReal',
        },
      }),
      isTrue,
    );
    expect(credential?.userIdentifier, 'apple-user');
    expect(credential?.email, 'person@example.com');
    expect(credential?.identityToken, 'signed-jwt');
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'error',
        'value': {'code': 1001, 'message': 'cancelled', 'cancelled': true},
      }),
      isTrue,
    );
    expect(error?.cancelled, isTrue);
    expect(
      BloomNativeAppleCredential.tryParse({
        'userIdentifier': 'apple-user',
        'email': 42,
      }),
      isNull,
    );
    expect(
      BloomNativeAppleAuthorizationError.tryParse({
        'code': 1,
        'message': 'bad event',
        'cancelled': 'yes',
      }),
      isNull,
    );
  });

  test('StoreKit nodes validate product ids and report verification result',
      () {
    BloomNativePurchaseEvent? purchase;
    final product = BloomNativeProductView(
      productId: 'pro.lifetime',
      onPurchaseCompletion: (value) => purchase = value,
    );
    expect(product.props['productId'], 'pro.lifetime');
    final tree = BloomNativeTree(product);
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'purchaseCompletion',
        'value': {
          'productId': 'pro.lifetime',
          'status': 'verified',
          'transactionId': '987654321',
        },
      }),
      isTrue,
    );
    expect(purchase?.status, BloomNativePurchaseStatus.verified);
    expect(purchase?.transactionId, '987654321');
    expect(
      BloomNativePurchaseEvent.tryParse({
        'productId': 'pro.lifetime',
        'status': 'verified',
        'transactionId': 7,
      }),
      isNull,
    );

    expect(
      () => BloomNativeStoreView(productIds: const []),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeSubscriptionStoreView(
        productIds: const ['monthly', 'monthly'],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeProductView(productId: ' '),
      throwsArgumentError,
    );
  });

  test('Apple Pay button emits only the explicit tap event', () {
    var pressed = false;
    final button = BloomNativePaymentButton(
      type: BloomNativePaymentButtonType.continuePayment,
      style: BloomNativePaymentButtonStyle.automatic,
      onPressed: () => pressed = true,
    );
    final tree = BloomNativeTree(button);
    expect(tree.root['type'], 'applePayButton');
    expect((tree.root['props'] as Map)['buttonType'], 'continuePayment');
    expect(
        tree.dispatch({'id': 'root', 'name': 'press', 'value': true}), isTrue);
    expect(pressed, isTrue);
    expect(
        tree.dispatch(
            {'id': 'root', 'name': 'paymentCompleted', 'value': true}),
        isFalse);
  });

  test('review request node represents an explicit service request', () {
    var requested = false;
    final tree = BloomNativeTree(BloomNativeRequestReview(
      onRequested: () => requested = true,
    ));
    expect(tree.root['type'], 'requestReview');
    expect(tree.dispatch({'id': 'root', 'name': 'requested', 'value': true}),
        isTrue);
    expect(requested, isTrue);
  });
}
