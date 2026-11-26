# Native iOS authentication views

`BloomNativeWebAuthenticationButton`, `BloomNativePasskeyButton`, and
`BloomNativeLocalAuthenticationButton` compose inside `BloomNativeView`. Each
renders an accessible UIKit button and starts its system authentication UI only
after the person taps it. The native coordinators bind presentation to the
button's own scene, allow one active request per node, and cancel/invalidate a
request when its node is removed, disabled, or assigned a new request ID where
the system exposes cancellation. On iOS 15, `ASAuthorizationController` has no
public cancellation method: the passkey coordinator detaches and ignores late
results, while the system authorization UI remains until the person dismisses
it. Web sessions and Local Authentication can be cancelled on iOS 15.

Authentication responses are events, not app sessions. Use the returned
request ID to associate them with the server challenge that started the flow.
Errors include a stable code, localized message, and cancellation flag.

## OAuth and other web sign-in

```dart
BloomNativeWebAuthenticationButton(
  requestId: 'login-2026-01',
  url: Uri.https('login.example.com', '/oauth/authorize', {
    'client_id': 'ios-client',
    'redirect_uri': 'bloom-example://oauth/callback',
    'response_type': 'code',
    'state': serverIssuedState,
  }),
  callbackUrlScheme: 'bloom-example',
  prefersEphemeralWebBrowserSession: true,
  onCallback: (result) {
    // Send result.callbackUri and the matching server-issued state to your
    // backend. Validate the redirect and exchange the code on the backend.
  },
  onError: showSignInError,
)
```

Register the callback URL scheme in the containing app's `CFBundleURLTypes`.
The authorization server should use the exact redirect URI and validate state
and PKCE on the backend. `prefersEphemeralWebBrowserSession` asks the system
browser not to reuse its existing website session when supported; it does not
replace OAuth state validation or server-side code exchange. Authentication
Services owns the browser sheet and callback handoff.

## Passkeys

Get a fresh WebAuthn challenge and creation/request options from the relying
party server immediately before showing the button. The example below receives
these values from an application backend; they are not locally generated.

```dart
BloomNativePasskeyButton(
  requestId: options.requestId,
  relyingPartyIdentifier: 'login.example.com',
  challengeBase64Url: options.challenge,
  operation: BloomNativePasskeyOperation.assertion,
  allowedCredentialIdsBase64Url: options.allowedCredentialIds,
  title: 'Sign in with passkey',
  onCredential: (credential) {
    // POST the whole response and requestId to the relying-party backend.
    // The backend validates challenge, origin, RP ID, signature and counters.
  },
  onError: showSignInError,
)
```

Registration uses `operation: BloomNativePasskeyOperation.registration` and
also requires a server-provided `userIdBase64Url` (up to 64 decoded bytes) and
`userName`. Assertion requests accept optional allowed credential IDs; the
user-verification preference is forwarded for both request types. Binary
credential IDs, client data, attestation,
authenticator data, signatures, and user IDs are returned as unpadded base64url.
The package does not verify credentials, invent challenges, or create an
account session.

For Associated Domains, add the `webcredentials:login.example.com` capability
to the app target and serve Apple's
[apple-app-site-association file](https://developer.apple.com/documentation/xcode/supporting-associated-domains)
from `https://login.example.com/.well-known/apple-app-site-association`. Its
`webcredentials.apps` array must contain the app's `TEAMID.bundle.identifier`.
The relying-party backend must create and verify WebAuthn challenges and
credentials for that same RP ID. Apple documents the native platform credential
provider in
[AuthenticationServices](https://developer.apple.com/documentation/authenticationservices/asauthorizationplatformpublickeycredentialprovider).

## Local device authentication

```dart
BloomNativeLocalAuthenticationButton(
  requestId: 'unlock-private-notes',
  reason: 'Unlock private notes',
  policy: BloomNativeLocalAuthenticationPolicy.biometrics,
  onCapability: (capability) {
    // Use canEvaluate and biometryType to update explanatory UI.
  },
  onAuthenticated: (result) {
    // Reveal the locally protected UI after this device prompt succeeds.
  },
  onError: showUnlockError,
)
```

Capability is checked when the user taps; the widget never prompts on build.
`biometrics` requires available biometrics. `deviceOwner` allows Local
Authentication's device-owner policy, which can use the passcode fallback.
Only `onAuthenticated` reports success, and only after `LAContext` returns
success. This proves local device authentication, not the user's identity to a
remote service. Add `NSFaceIDUsageDescription` to the app's Info.plist when the
app uses Face ID. Touch ID and passcode do not require that key. The containing
app controls access to secrets and any server-side session.

The web and passkey views use AuthenticationServices presentation anchors from
the tapped native control. They do not search for or take over another window.
These native views target iOS 15 and later; the newer custom-scheme callback
initializer is used when available, with the system callback-scheme initializer
as the iOS 15-compatible path. Consult Apple's current guides for platform and
entitlement requirements: [web authentication sessions](https://developer.apple.com/documentation/authenticationservices/authenticating-a-user-through-a-web-service),
[LocalAuthentication](https://developer.apple.com/documentation/localauthentication/lacontext),
and [Face ID privacy key](https://developer.apple.com/documentation/bundleresources/information_property_list/nsfaceidusagedescription).
