# Native sign-in and commerce on iOS

`bloom_native_ui` offers Apple's native Sign in with Apple button, StoreKit
merchandising views, Apple Pay button, and an explicit StoreKit review request.
These views do not replace your app's authentication backend, entitlement
handling, payment authorization, or App Store configuration.

## Sign in with Apple

Add the **Sign in with Apple** capability to the app's target in Xcode and
configure the associated App ID in the Apple Developer account. Use
`BloomNativeSignInWithApple` where the person chooses to sign in. The native
button starts an `ASAuthorizationController` request only after a tap.

Pass a server-created `state` value and a SHA-256 hashed `nonce`. Preserve the
matching raw nonce on the trusted server side and verify the signed identity
token, nonce, issuer, audience, expiry, and authorization code there. The
`credential` callback contains the user identifier and, when returned by Apple,
the email/name, identity token, and one-time authorization code. Treat tokens
and codes as secrets: do not log or store them in plaintext. Apple only returns
name and email on the first authorization in some flows; retain the values
after a successful first sign-in. The `error` callback reports cancellation as
well as failures.

See Apple's [Sign in with Apple implementation guide](https://developer.apple.com/documentation/authenticationservices/implementing-user-authentication-with-sign-in-with-apple)
and [authorization controller documentation](https://developer.apple.com/documentation/authenticationservices/asauthorizationcontroller).

## StoreKit product and subscription views

Create matching in-app purchase products in App Store Connect (or use an Xcode
StoreKit configuration for local UI development), then use
`BloomNativeProductView`, `BloomNativeStoreView`, or
`BloomNativeSubscriptionStoreView` with those product identifiers. StoreKit
renders its localized product details and its own purchase controls. The
`onPurchaseCompletion` callback reports the product identifier, transaction
identifier when available, and one of `verified`, `unverified`, `cancelled`,
`pending`, or `error`. A transaction ID is diagnostic data, not proof of access:
validate and fulfill purchases using StoreKit transaction verification and
your app's entitlement policy. The composed StoreKit purchase views require
iOS 17 or later.

Apple documents [StoreKit views](https://developer.apple.com/documentation/storekit/storeview),
[purchase completion](https://developer.apple.com/documentation/swiftui/view/oninapppurchasecompletion(perform:)),
and [StoreKit testing](https://developer.apple.com/documentation/storekit/in-app_purchase/testing_in-app_purchases_with_storekit_testing).

## Apple Pay button

`BloomNativePaymentButton` renders `PKPaymentButton` with a selected Apple Pay
action and appearance. Its `onPressed` callback means only that the native
button was tapped. This package does not create a `PKPaymentRequest`, present
payment authorization, contact a processor, or report a completed payment.

To implement payments, add the Apple Pay capability and a merchant identifier
to your app's target, configure the merchant ID in the Apple Developer account,
and implement your own authorization flow, processor integration, and server
verification. The Apple Pay `donate` button type is reserved for approved
nonprofit use. Keep the native button at its system minimum height and do not
shrink its intrinsic size. See [PKPaymentButton](https://developer.apple.com/documentation/passkit/pkpaymentbutton)
and [Apple Pay setup](https://developer.apple.com/documentation/passkit/apple_pay/setting_up_apple_pay).

## App Store review request

`BloomNativeRequestReview` is an explicit, zero-size request node. Insert it
only after an app-defined meaningful milestone, such as a completed task; do
not attach it to a button that directly asks the person to review. StoreKit
decides whether a prompt can be shown and may suppress it. The SwiftUI request
action requires iOS 16 or later; on older iOS versions the node does not show a
prompt. See Apple's [review request guidance](https://developer.apple.com/documentation/storekit/requesting-app-store-reviews).

## Availability and testing

The Sign in with Apple control requires iOS 13 or later and Apple Pay controls
require iOS 8.3 or later (the `automatic` Apple Pay style requires iOS 14). The
StoreKit purchase views require iOS 17; the review request action requires iOS
16. On unsupported systems, StoreKit views show a short availability message
and review requests are a no-op with no simulated substitute. This module was
typechecked against iOS 15 and iOS 26 SDK interfaces; configure sandbox
products and Apple entitlements in your host app before testing those flows.
