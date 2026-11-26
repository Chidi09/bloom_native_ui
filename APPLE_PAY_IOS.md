# Native Apple Pay authorization on iOS

`BloomNativeApplePay` presents Apple's real `PKPaymentAuthorizationController`
from a native view hierarchy. The wrapper builds a `PKPaymentRequest`, checks
device/card capability, and relays the encrypted payment token to Dart. Your
app's trusted backend or payment processor must authorize the token and return
the result. The package does not charge a card, decrypt or verify token data,
or report a successful financial transaction on its own.

## Host app setup

1. Configure an Apple Pay merchant ID in the Apple Developer account.
2. Add the **Apple Pay** capability to the iOS app target and select that
   merchant ID so Xcode places it in the app's `com.apple.developer.in-app-payments`
   entitlement.
3. Configure the merchant's payment processing certificate with the payment
   processor. Keep certificate private keys on a trusted server.
4. Create a request with the merchant ID, ISO 3166-1 alpha-2 country code,
   ISO 4217 three-letter currency code, a non-empty supported network set,
   merchant capabilities, and ordered summary items. The final item should
   represent the amount due.

Apple's [Apple Pay setup guide](https://developer.apple.com/documentation/passkit/setting-up-apple-pay),
[payment request fields](https://developer.apple.com/documentation/passkit/pkpaymentrequest),
and [authorization controller](https://developer.apple.com/documentation/passkit/pkpaymentauthorizationcontroller)
describe the host and request requirements.

## Controlled authorization flow

Set `isPresented` to `true` from your app's own payment action. The native
wrapper presents the sheet once for that `false` → `true` state change. On
authorization, Dart receives a stable `requestId`, an incrementing
`attemptId`, the token's `paymentDataBase64`, transaction identifier, payment
method metadata, and any requested billing/shipping contacts. Send the token
over TLS to your processor or trusted backend. Do not log the token or write it
to local storage.

When the backend responds, rebuild the node with a matching
`BloomNativeApplePayCompletion(requestId, attemptId, status, errors)`. Matching
both identifiers ensures a delayed reply cannot complete a later attempt. The
reply is one-shot. A timeout after 25 seconds reports an error and returns a
failure result to Apple Pay; the person may then retry or dismiss the sheet.
If PassKit delivers another authorization before the pending result is returned,
the previous handler receives a failure before the new attempt is emitted. Set
`isPresented` back to `false` after the `onFinished` callback, or to cancel the
presentation programmatically. `onFinished` reports that the system sheet closed;
it does not mean the transaction succeeded. `onCancelled` fires when the sheet
closed without an app-reported successful processor result. The native wrapper
waits for the false acknowledgement before starting a new sheet.

Summary item amounts are decimal strings, such as `'12.50'`, with up to 12
integer digits and 3 fractional digits. They are parsed directly into
`NSDecimalNumber`, avoiding binary floating-point rounding. The last item must
be a non-negative final total. Earlier line items may be negative for discounts.

## Shipping selection and live totals

Pass a typed `shippingMethods` list and a `shippingType` to show initial
fulfillment options. Method identifiers must be unique, labels non-empty, and
amounts non-negative exact decimal strings. The shipping type can be
`shipping`, `delivery`, `storePickup`, or `servicePickup`.

When the person changes their shipping address, `onShippingContactSelected`
receives a `BloomNativeApplePayShippingSelection` with the privacy-limited
contact, current `requestId`, and unique `selectionId`. Recalculate the quote
for that address and rebuild the node with a matching
`BloomNativeApplePayShippingCompletion`. Include the new summary items, available
shipping methods, and any address errors. `onShippingMethodSelected` works the
same way for a selected method identifier; return the recalculated summary. If
the available method list did not change, omit `shippingMethods` from the
completion to retain it. Pass an empty list to clear the available methods.

If a shipping selection callback is omitted, the native delegate immediately
returns the current summary and shipping methods without emitting an event or
waiting for a timeout. Supply the corresponding contact or method callback
whenever a changed address or rate can change shipping prices, taxes, discounts,
or the total; otherwise Apple Pay keeps showing the current values.

Both ids must match the active selection. Late or duplicate responses are
ignored, and every PassKit callback is completed once. If the app does not
respond within 25 seconds, Apple Pay receives a failure update with the current
summary and methods; `onError` receives `shippingSelectionTimedOut`. Contact
field, postal-address field, and unserviceable-address errors use PassKit's
native payment contact/address error factories so the sheet can identify the
field to correct. A shipping-method update that contains errors is returned to
PassKit with failure status.

```dart
BloomNativeApplePay(
  // Keep this latest response in State and pass it back to the native node.
  shippingCompletion: _shippingCompletion,
  onShippingContactSelected: (selection) {
    shippingService.quoteAddress(selection.contact!).then((quote) {
      if (!mounted) return;
      setState(() => _shippingCompletion = quoteForAddress(selection, quote));
    });
  },
  onShippingMethodSelected: (selection) {
    shippingService.quoteMethod(selection.shippingMethodIdentifier!).then((quote) {
      if (!mounted) return;
      setState(() {
        _shippingCompletion = BloomNativeApplePayShippingCompletion(
          requestId: selection.requestId,
          selectionId: selection.selectionId,
          summaryItems: quote.summaryItems,
          // Omit shippingMethods when the available options are unchanged.
        );
      });
    });
  },
  // Other required Apple Pay arguments and the payment button go here.
)

BloomNativeApplePayShippingCompletion quoteForAddress(
  BloomNativeApplePayShippingSelection selection,
  ShippingQuote quote,
) => BloomNativeApplePayShippingCompletion(
  requestId: selection.requestId,
  selectionId: selection.selectionId,
  summaryItems: [
    BloomNativeApplePaySummaryItem(label: 'Order', amount: '12.50'),
    BloomNativeApplePaySummaryItem(label: quote.totalLabel, amount: quote.total),
  ],
  shippingMethods: quote.methods.map((method) =>
    BloomNativeApplePayShippingMethod(
      identifier: method.id,
      label: method.label,
      amount: method.amount,
      detail: method.estimate,
    )).toList(),
  errors: quote.isAddressValid
      ? const []
      : const [BloomNativeApplePaySelectionError.shippingAddressField(
          field: BloomNativeApplePayAddressField.postalCode,
          message: 'Enter a valid postal code.',
        )],
);
```

Keep the latest shipping completion in app state until a new selection arrives,
then replace it with the response matching that event. `selectionId` is
different for each callback, including repeated selections of the same address
or method, so a delayed response cannot overwrite a newer quote.

```dart
class CheckoutState extends State<Checkout> {
  bool _isPresented = false;
  BloomNativeApplePayCompletion? _completion;

  void _sendToProcessor(BloomNativeApplePayAuthorization authorization) {
    // Verify and authorize paymentDataBase64 on your trusted server.
    // Return the processor's actual result; never infer success from the
    // presence of an Apple Pay token or transaction identifier.
    checkoutApi.authorizeApplePay(authorization.paymentDataBase64).then((result) {
      if (!mounted) return;
      setState(() {
        _completion = BloomNativeApplePayCompletion(
          requestId: authorization.requestId,
          attemptId: authorization.attemptId,
          status: result.approved
              ? BloomNativeApplePayResultStatus.success
              : BloomNativeApplePayResultStatus.failure,
          message: result.message,
          errors: result.errors,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) => BloomNativeView(
        child: BloomNativeApplePay(
          merchantIdentifier: 'merchant.example.checkout',
          countryCode: 'US',
          currencyCode: 'USD',
          summaryItems: [
            BloomNativeApplePaySummaryItem(label: 'Order', amount: '12.50'),
            BloomNativeApplePaySummaryItem(label: 'Example Shop', amount: '12.50'),
          ],
          supportedNetworks: const {
            BloomNativeApplePayNetwork.visa,
            BloomNativeApplePayNetwork.mastercard,
            BloomNativeApplePayNetwork.amex,
          },
          isPresented: _isPresented,
          completion: _completion,
          child: BloomNativeButton(
            label: 'Pay with Apple Pay',
            onPressed: () => setState(() => _isPresented = true),
          ),
          onAuthorized: _sendToProcessor,
          onFinished: (_) => setState(() => _isPresented = false),
          onCancelled: (_) => setState(() => _isPresented = false),
          onError: (error) => reportCheckoutError(error),
        ),
      );
}
```

The payment data is a base64 transport encoding of `PKPaymentToken.paymentData`,
not an authorization result. Apple documents the token fields and validation
steps in the [payment token format reference](https://developer.apple.com/documentation/passkit/payment-token-format-reference)
and the delegate flow in [Offering Apple Pay in Your App](https://developer.apple.com/documentation/passkit/offering-apple-pay-in-your-app).
The app should validate currency, amount, order identity, token signature, and
replay protection through its processor/backend before returning success.

## Contact fields and current limits

Billing and shipping contact fields are opt-in. Only requested fields are
included when PassKit returns them. Contact data can contain personal
information and should be handled according to your privacy policy.

### Coupon entry and payment-method changes

Set `onCouponCodeChanged` to enable the system coupon entry UI (iOS 15 and
later). The callback receives the current code and a unique `selectionId`; an
empty code means the person cleared it. Recalculate the summary and return a
matching `couponCompletion`. Use `errorType: invalidCoupon` or `expiredCoupon`
to show PassKit's native coupon errors. Coupon validation and discounts remain
merchant logic.

`onPaymentMethodSelected` receives the selected card's available network,
display name, and card type. If card choice changes a surcharge or discount,
return updated summary items in `paymentMethodCompletion`. If there is no
payment-method callback, PassKit gets the current summary immediately.

```dart
onCouponCodeChanged: (selection) async {
  final quote = await checkout.quoteCoupon(selection.code);
  if (!mounted) return;
  setState(() {
    _couponCompletion = BloomNativeApplePaySummaryUpdateCompletion(
      requestId: selection.requestId,
      selectionId: selection.selectionId,
      summaryItems: quote.summaryItems,
      shippingMethods: quote.shippingMethods,
      error: quote.error,
      errorType: quote.isExpired
          ? BloomNativeApplePayUpdateErrorType.expiredCoupon
          : BloomNativeApplePayUpdateErrorType.invalidCoupon,
    );
  });
},
onPaymentMethodSelected: (selection) async {
  final quote = await checkout.quotePaymentMethod(selection.paymentMethod);
  if (!mounted) return;
  setState(() {
    _paymentMethodCompletion = BloomNativeApplePaySummaryUpdateCompletion(
      requestId: selection.requestId,
      selectionId: selection.selectionId,
      summaryItems: quote.summaryItems,
    );
  });
},
```

Keep each completion in state until the next matching event replaces it. The
native side ignores stale and duplicate ids, times out each pending response
after 25 seconds, and invokes each PassKit completion exactly once.

### Merchant-session requests

PassKit may request a merchant session while presenting the payment sheet
(iOS 14 and later). Provide `onMerchantSessionRequested`; it receives a unique
`updateId`. Fetch the opaque merchant-session object through your trusted
merchant backend, then return it using
`BloomNativeApplePayMerchantSessionCompletion`. The delegate callback does not
provide a validation URL. The backend must apply the merchant's configured
validation process and must not expose merchant certificates or private keys
to Dart or the client. A missing callback, invalid response, or 25-second
timeout returns a failed merchant-session update to PassKit.
If the backend rejects validation, return
`BloomNativeApplePayMerchantSessionCompletion.failure(requestId: ..., updateId: ...)`
so PassKit is completed promptly.

```dart
onMerchantSessionRequested: (request) async {
  final session = await checkoutApi.createApplePayMerchantSession();
  if (!mounted) return;
  setState(() {
    _merchantSessionCompletion = BloomNativeApplePayMerchantSessionCompletion(
      requestId: request.requestId,
      updateId: request.updateId,
      merchantSession: session,
    );
  });
},
```

The response accepts a non-empty JSON object from the backend. It is passed to
PassKit as its native `PKPaymentMerchantSession`; the package does not create,
sign, or validate merchant sessions itself. See Apple's
[merchant-session update](https://developer.apple.com/documentation/passkit/pkpaymentauthorizationcontrollerdelegate/paymentauthorizationcontroller%28_%3Adidrequestmerchantsessionupdate%3A%29)
and [coupon-code update](https://developer.apple.com/documentation/passkit/pkpaymentauthorizationcontrollerdelegate/paymentauthorizationcontroller%28_%3Adidchangecouponcode%3Ahandler%3A%29)
delegate references.

On unsupported devices or cards, the native node reports an `error` and
finishes without showing a simulated sheet.

Apple Pay is not available for ordinary payment-sheet UI testing on every
simulator configuration. Validate entitlements and merchant setup in your own
Apple Pay environment; this package change was checked through Dart event tests
and iOS SDK typechecks only, without running financial transactions.
