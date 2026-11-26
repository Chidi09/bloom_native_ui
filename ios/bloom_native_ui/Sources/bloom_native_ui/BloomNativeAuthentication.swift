import AuthenticationServices
import LocalAuthentication
import SwiftUI
import UIKit

@MainActor
func bloomNativeAuthenticationView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
    switch node.type {
    case "authentication.webSession":
        return AnyView(BloomWebAuthenticationButton(node: node, model: model))
    case "authentication.passkey":
        return AnyView(BloomPasskeyAuthenticationButton(node: node, model: model))
    case "authentication.local":
        return AnyView(BloomLocalAuthenticationButton(node: node, model: model))
    default:
        return nil
    }
}

@MainActor
private func bloomAuthenticationButton(title: String) -> UIButton {
    let button = UIButton(type: .system)
    button.setTitle(title, for: .normal)
    button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    button.backgroundColor = .secondarySystemBackground
    button.tintColor = .label
    button.layer.cornerRadius = 10
    button.layer.cornerCurve = .continuous
    button.accessibilityTraits.insert(.button)
    button.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
    ])
    return button
}

@MainActor
private struct BloomWebAuthenticationButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> UIButton {
        let button = bloomAuthenticationButton(title: node.string("title"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }

    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject, ASWebAuthenticationPresentationContextProviding {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        private var session: ASWebAuthenticationSession?
        private var presentationWindow: UIWindow?
        private var generation = 0
        private var activeRequestID: String?
        private var isActive = true

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title", "Continue with web sign in"), for: .normal)
            button.isEnabled = node.bool("enabled", true)
            button.accessibilityLabel = node.string("title")
            if let activeRequestID,
                !button.isEnabled || activeRequestID != node.string("requestId")
            {
                cancel(requestId: activeRequestID, report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            guard session == nil else {
                emitError(
                    requestId: node.string("requestId"), code: "already_in_progress",
                    message: "A web authentication session is already in progress.")
                return
            }
            guard let window = button?.window else {
                emitError(
                    requestId: node.string("requestId"), code: "missing_presentation_window",
                    message: "The authentication button is not attached to a window.")
                return
            }
            guard let url = URL(string: node.string("url")),
                let scheme = URLComponents(string: node.string("url"))?.scheme?.lowercased(),
                scheme == "https", url.host != nil
            else {
                emitError(
                    requestId: node.string("requestId"), code: "invalid_url",
                    message: "Authentication URL must use HTTPS.")
                return
            }
            let callbackScheme = node.string("callbackUrlScheme")
            guard Self.isValidScheme(callbackScheme) else {
                emitError(
                    requestId: node.string("requestId"), code: "invalid_callback_scheme",
                    message: "A valid custom callback URL scheme is required.")
                return
            }

            generation += 1
            let expectedGeneration = generation
            let requestId = node.string("requestId")
            activeRequestID = requestId
            presentationWindow = window
            let completion: ASWebAuthenticationSession.CompletionHandler = { [weak self] callbackURL, error in
                DispatchQueue.main.async {
                    guard let self, self.isActive, self.generation == expectedGeneration,
                        self.activeRequestID == requestId
                    else { return }
                    self.session = nil
                    self.activeRequestID = nil
                    self.presentationWindow = nil
                    if let callbackURL, callbackURL.scheme?.caseInsensitiveCompare(callbackScheme) == .orderedSame {
                        _ = self.node.emit(self.model, "callback", [
                            "requestId": requestId,
                            "callbackUrl": callbackURL.absoluteString,
                        ])
                        return
                    }
                    if let error {
                        let nsError = error as NSError
                        let cancelled = nsError.domain == ASWebAuthenticationSessionErrorDomain && nsError.code == 1
                        self.emitError(
                            requestId: requestId,
                            code: cancelled ? "cancelled" : "web_authentication_failed",
                            message: nsError.localizedDescription,
                            cancelled: cancelled)
                    } else {
                        self.emitError(
                            requestId: requestId, code: "callback_mismatch",
                            message: "Authentication returned a URL with a different callback scheme.")
                    }
                }
            }
            let newSession: ASWebAuthenticationSession
            if #available(iOS 17.4, *) {
                newSession = ASWebAuthenticationSession(
                    url: url,
                    callback: .customScheme(callbackScheme),
                    completionHandler: completion)
            } else {
                newSession = ASWebAuthenticationSession(
                    url: url,
                    callbackURLScheme: callbackScheme,
                    completionHandler: completion)
            }
            newSession.presentationContextProvider = self
            newSession.prefersEphemeralWebBrowserSession =
                node.bool("prefersEphemeralWebBrowserSession")
            session = newSession
            guard newSession.start() else {
                session = nil
                activeRequestID = nil
                presentationWindow = nil
                emitError(
                    requestId: requestId, code: "session_start_failed",
                    message: "Authentication Services could not start the web session.")
                return
            }
        }

        func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
            // Captured from this tapped control's owning scene. Never select a
            // key window from UIApplication's global scene list.
            presentationWindow!
        }

        private func cancel(requestId: String, report: Bool) {
            generation += 1
            let current = session
            session = nil
            activeRequestID = nil
            presentationWindow = nil
            current?.cancel()
            if report {
                emitError(requestId: requestId, code: "cancelled", message: "Authentication was cancelled.", cancelled: true)
            }
        }

        func deactivate() {
            isActive = false
            if let activeRequestID { cancel(requestId: activeRequestID, report: false) }
            else { session?.cancel(); session = nil }
        }

        private func emitError(
            requestId: String, code: String, message: String, cancelled: Bool = false
        ) {
            _ = node.emit(model, "error", [
                "requestId": requestId, "code": code, "message": message,
                "cancelled": cancelled,
            ])
        }

        private static func isValidScheme(_ value: String) -> Bool {
            value.range(of: "^[A-Za-z][A-Za-z0-9+.-]*$", options: .regularExpression) != nil
        }
    }
}

@MainActor
private struct BloomPasskeyAuthenticationButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> UIButton {
        let button = bloomAuthenticationButton(title: node.string("title"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }

    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject, ASAuthorizationControllerDelegate,
        ASAuthorizationControllerPresentationContextProviding
    {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        private var controller: ASAuthorizationController?
        private var provider: ASAuthorizationPlatformPublicKeyCredentialProvider?
        private var presentationWindow: UIWindow?
        private var generation = 0
        private var activeRequestID: String?
        private var isActive = true

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title"), for: .normal)
            button.isEnabled = node.bool("enabled", true)
            button.accessibilityLabel = node.string("title")
            if let activeRequestID,
                !button.isEnabled || activeRequestID != node.string("requestId")
            {
                cancel(requestId: activeRequestID, report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            guard controller == nil else {
                emitError(requestId: node.string("requestId"), code: "already_in_progress",
                          message: "A passkey request is already in progress.")
                return
            }
            guard let window = button?.window else {
                emitError(requestId: node.string("requestId"), code: "missing_presentation_window",
                          message: "The passkey button is not attached to a window.")
                return
            }
            let requestId = node.string("requestId")
            let relyingParty = node.string("relyingPartyIdentifier")
            guard !requestId.isEmpty, !relyingParty.isEmpty,
                let challenge = Self.decode(node.string("challenge"))
            else {
                emitError(requestId: requestId, code: "invalid_request",
                          message: "Passkey request parameters are invalid.")
                return
            }
            let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(
                relyingPartyIdentifier: relyingParty)
            let operation = node.string("operation")
            let request: ASAuthorizationRequest
            if operation == "registration" {
                guard let userID = Self.decode(node.string("userId")),
                    !node.string("userName").isEmpty
                else {
                    emitError(requestId: requestId, code: "invalid_request",
                              message: "Passkey registration requires a user ID and name.")
                    return
                }
                request = provider.createCredentialRegistrationRequest(
                    challenge: challenge, name: node.string("userName"), userID: userID)
            } else if operation == "assertion" {
                let assertion = provider.createCredentialAssertionRequest(challenge: challenge)
                assertion.allowedCredentials = (node.props["allowedCredentialIds"] as? [String] ?? [])
                    .compactMap(Self.decode)
                    .map(ASAuthorizationPlatformPublicKeyCredentialDescriptor.init(credentialID:))
                request = assertion
            } else {
                emitError(requestId: requestId, code: "invalid_operation",
                          message: "Passkey operation must be registration or assertion.")
                return
            }
            if let assertion = request as? ASAuthorizationPlatformPublicKeyCredentialAssertionRequest {
                assertion.userVerificationPreference = Self.userVerification(
                    node.string("userVerification", "preferred"))
            } else if let registration = request as? ASAuthorizationPlatformPublicKeyCredentialRegistrationRequest {
                registration.userVerificationPreference = Self.userVerification(
                    node.string("userVerification", "preferred"))
            }

            generation += 1
            activeRequestID = requestId
            presentationWindow = window
            self.provider = provider
            let authorizationController = ASAuthorizationController(authorizationRequests: [request])
            authorizationController.delegate = self
            authorizationController.presentationContextProvider = self
            controller = authorizationController
            authorizationController.performRequests()
        }

        func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
            // Use the scene which owns the tapped native control.
            presentationWindow!
        }

        func authorizationController(
            controller: ASAuthorizationController,
            didCompleteWithAuthorization authorization: ASAuthorization
        ) {
            guard isActive, controller === self.controller,
                let requestId = activeRequestID
            else { return }
            defer { finish() }
            if let registration = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialRegistration,
                let attestation = registration.rawAttestationObject
            {
                emit("credential", [
                    "requestId": requestId,
                    "operation": "registration",
                    "credentialId": Self.base64Url(registration.credentialID),
                    "clientDataJson": Self.base64Url(registration.rawClientDataJSON),
                    "attestationObject": Self.base64Url(attestation),
                ])
                return
            }
            if let assertion = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion {
                emit("credential", [
                    "requestId": requestId,
                    "operation": "assertion",
                    "credentialId": Self.base64Url(assertion.credentialID),
                    "clientDataJson": Self.base64Url(assertion.rawClientDataJSON),
                    "authenticatorData": Self.base64Url(assertion.rawAuthenticatorData),
                    "signature": Self.base64Url(assertion.signature),
                    "userId": Self.base64Url(assertion.userID),
                ])
                return
            }
            emitError(requestId: requestId, code: "unexpected_credential",
                      message: "Authentication Services returned an unexpected credential type.")
        }

        func authorizationController(
            controller: ASAuthorizationController, didCompleteWithError error: Error
        ) {
            guard isActive, controller === self.controller,
                let requestId = activeRequestID
            else { return }
            defer { finish() }
            let nsError = error as NSError
            let cancelled = (error as? ASAuthorizationError)?.code == .canceled
            emitError(requestId: requestId,
                      code: cancelled ? "cancelled" : "passkey_authorization_failed",
                      message: nsError.localizedDescription, cancelled: cancelled)
        }

        private func cancel(requestId: String, report: Bool) {
            generation += 1
            let activeController = controller
            finish()
            if #available(iOS 16.0, *) {
                activeController?.cancel()
            } else {
                // ASAuthorizationController has no public cancel API on iOS 15.
                // Detach this coordinator so a late completion cannot emit.
                activeController?.delegate = nil
                activeController?.presentationContextProvider = nil
            }
            if report {
                emitError(requestId: requestId, code: "cancelled",
                          message: "Passkey authorization was cancelled.", cancelled: true)
            }
        }

        private func finish() {
            controller?.delegate = nil
            controller?.presentationContextProvider = nil
            controller = nil
            provider = nil
            presentationWindow = nil
            activeRequestID = nil
        }

        func deactivate() {
            isActive = false
            if let activeRequestID { cancel(requestId: activeRequestID, report: false) }
            else { finish() }
        }

        private func emit(_ event: String, _ value: Any) {
            _ = node.emit(model, event, value)
        }

        private func emitError(
            requestId: String, code: String, message: String, cancelled: Bool = false
        ) {
            emit("error", ["requestId": requestId, "code": code,
                           "message": message, "cancelled": cancelled])
        }

        private static func decode(_ encoded: String) -> Data? {
            guard !encoded.isEmpty else { return nil }
            var base64 = encoded.replacingOccurrences(of: "-", with: "+")
                .replacingOccurrences(of: "_", with: "/")
            let remainder = base64.count % 4
            if remainder == 1 { return nil }
            if remainder > 0 { base64 += String(repeating: "=", count: 4 - remainder) }
            return Data(base64Encoded: base64)
        }

        private static func base64Url(_ data: Data) -> String {
            data.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }

        private static func userVerification(_ value: String) -> ASAuthorizationPublicKeyCredentialUserVerificationPreference {
            switch value {
            case "required": return .required
            case "discouraged": return .discouraged
            default: return .preferred
            }
        }
    }
}

@MainActor
private struct BloomLocalAuthenticationButton: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> UIButton {
        let button = bloomAuthenticationButton(title: node.string("title", "Unlock"))
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        context.coordinator.update(node: node, model: model, button: button)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.update(node: node, model: model, button: button)
    }

    static func dismantleUIView(_ button: UIButton, coordinator: Coordinator) {
        coordinator.deactivate()
    }

    @MainActor
    final class Coordinator: NSObject {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var button: UIButton?
        private var context: LAContext?
        private var activeRequestID: String?
        private var generation = 0
        private var isActive = true

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, button: UIButton) {
            self.node = node
            self.model = model
            self.button = button
            button.setTitle(node.string("title", "Unlock"), for: .normal)
            button.accessibilityLabel = node.string("title", "Unlock")
            button.isEnabled = node.bool("enabled", true)
            if let activeRequestID,
                !button.isEnabled || activeRequestID != node.string("requestId")
            {
                cancel(requestId: activeRequestID, report: true)
            }
        }

        @objc func didTap() {
            guard isActive, node.bool("enabled", true) else { return }
            guard context == nil else {
                emitError(requestId: node.string("requestId"), code: "already_in_progress",
                          message: "Local authentication is already in progress.")
                return
            }
            guard button?.window != nil else {
                emitError(requestId: node.string("requestId"), code: "missing_presentation_window",
                          message: "The authentication button is not attached to a window.")
                return
            }
            let requestId = node.string("requestId")
            let policy = node.string("policy") == "biometrics"
                ? LAPolicy.deviceOwnerAuthenticationWithBiometrics
                : LAPolicy.deviceOwnerAuthentication
            let context = LAContext()
            var capabilityError: NSError?
            let canEvaluate = context.canEvaluatePolicy(policy, error: &capabilityError)
            let biometry: String
            if context.biometryType == .faceID {
                biometry = "faceID"
            } else if context.biometryType == .touchID {
                biometry = "touchID"
            } else if context.biometryType == .none {
                biometry = "none"
            } else if #available(iOS 17.0, *), context.biometryType == .opticID {
                biometry = "opticID"
            } else {
                biometry = "unknown"
            }
            emit("capability", ["requestId": requestId,
                                "canEvaluate": canEvaluate,
                                "biometryType": biometry])
            guard canEvaluate else {
                emitError(requestId: requestId, code: "policy_unavailable",
                          message: capabilityError?.localizedDescription ?? "The requested authentication policy is unavailable.")
                return
            }
            generation += 1
            let expectedGeneration = generation
            activeRequestID = requestId
            self.context = context
            context.evaluatePolicy(policy, localizedReason: node.string("reason")) { [weak self] success, error in
                DispatchQueue.main.async {
                    guard let self, self.isActive, self.generation == expectedGeneration,
                        self.activeRequestID == requestId
                    else { return }
                    self.context = nil
                    self.activeRequestID = nil
                    if success {
                        self.emit("authenticated", ["requestId": requestId,
                                                     "policy": self.node.string("policy")])
                    } else if let error {
                        let nsError = error as NSError
                        let cancelled = nsError.domain == LAErrorDomain
                            && [LAError.userCancel.rawValue, LAError.appCancel.rawValue,
                                LAError.systemCancel.rawValue].contains(nsError.code)
                        self.emitError(requestId: requestId,
                                       code: cancelled ? "cancelled" : "authentication_failed",
                                       message: nsError.localizedDescription,
                                       cancelled: cancelled)
                    } else {
                        self.emitError(requestId: requestId, code: "authentication_failed",
                                       message: "Local Authentication did not confirm the user.")
                    }
                }
            }
        }

        private func cancel(requestId: String, report: Bool) {
            generation += 1
            let context = context
            self.context = nil
            activeRequestID = nil
            context?.invalidate()
            if report {
                emitError(requestId: requestId, code: "cancelled",
                          message: "Local authentication was cancelled.", cancelled: true)
            }
        }

        func deactivate() {
            isActive = false
            if let activeRequestID { cancel(requestId: activeRequestID, report: false) }
            else { context?.invalidate(); context = nil }
        }

        private func emit(_ event: String, _ value: Any) {
            _ = node.emit(model, event, value)
        }

        private func emitError(
            requestId: String, code: String, message: String, cancelled: Bool = false
        ) {
            emit("error", ["requestId": requestId, "code": code,
                           "message": message, "cancelled": cancelled])
        }
    }
}
