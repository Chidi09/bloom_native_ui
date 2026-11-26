import AuthenticationServices
import PassKit
import StoreKit
import SwiftUI
import UIKit

@MainActor
func bloomCommerceAuthView(
  node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?
) -> AnyView? {
  switch node.type {
  case "signInWithApple": return AnyView(BloomSignInWithApple(node: node, model: model))
  case "storeProduct", "store", "subscriptionStore":
    return AnyView(BloomStoreKitView(node: node, model: model))
  case "applePayButton": return AnyView(BloomApplePayButton(node: node, model: model))
  case "requestReview": return AnyView(BloomRequestReview(node: node, model: model))
  default: return nil
  }
}

private struct BloomSignInWithApple: UIViewRepresentable {
  let node: BloomTreeNode
  let model: BloomPropsModel

  func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

  func makeUIView(context: Context) -> UIView {
    let container = UIView(frame: .zero)
    container.backgroundColor = .clear
    container.isAccessibilityElement = false
    installButton(in: container, coordinator: context.coordinator)
    return container
  }

  func updateUIView(_ container: UIView, context: Context) {
    let coordinator = context.coordinator
    coordinator.isActive = true
    coordinator.node = node
    coordinator.model = model
    let type = node.string("buttonType", "signIn")
    let style = node.string("buttonStyle", "black")
    if coordinator.buttonType != type || coordinator.buttonStyle != style {
      installButton(in: container, coordinator: coordinator)
    }
    coordinator.button?.cornerRadius = CGFloat(node.number("cornerRadius", 6))
  }

  static func dismantleUIView(_ container: UIView, coordinator: Coordinator) {
    coordinator.deactivate()
  }

  private func installButton(in container: UIView, coordinator: Coordinator) {
    coordinator.button?.removeFromSuperview()
    let type: ASAuthorizationAppleIDButton.ButtonType
    switch node.string("buttonType", "signIn") {
    case "continueSignIn": type = .continue
    case "signUp": type = .signUp
    default: type = .signIn
    }
    let style: ASAuthorizationAppleIDButton.Style
    switch node.string("buttonStyle", "black") {
    case "white": style = .white
    case "whiteOutline": style = .whiteOutline
    default: style = .black
    }
    let button = ASAuthorizationAppleIDButton(type: type, style: style)
    button.cornerRadius = CGFloat(node.number("cornerRadius", 6))
    button.addTarget(coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(button)
    NSLayoutConstraint.activate([
      button.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      button.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      button.topAnchor.constraint(equalTo: container.topAnchor),
      button.bottomAnchor.constraint(equalTo: container.bottomAnchor),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])
    coordinator.button = button
    coordinator.buttonType = node.string("buttonType", "signIn")
    coordinator.buttonStyle = node.string("buttonStyle", "black")
  }

  @MainActor
  final class Coordinator: NSObject, ASAuthorizationControllerDelegate,
    ASAuthorizationControllerPresentationContextProviding
  {
    var node: BloomTreeNode
    var model: BloomPropsModel
    weak var button: ASAuthorizationAppleIDButton?
    var buttonType = ""
    var buttonStyle = ""
    var authorizationController: ASAuthorizationController?
    var isActive = true
    private let pencilLease = BloomNativePencilPresentationLease()

    init(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
    }

    @objc func didTap() {
      guard isActive else { return }
      guard authorizationController == nil else {
        node.emit(
          model, "error",
          ["code": -1, "message": "Authorization is already in progress.", "cancelled": false])
        return
      }
      guard let window = button?.window else {
        node.emit(
          model, "error",
          [
            "code": -2, "message": "The sign-in button is not attached to a window.",
            "cancelled": false,
          ])
        return
      }

      let request = ASAuthorizationAppleIDProvider().createRequest()
      let requestedScopes = Set(node.props["scopes"] as? [String] ?? [])
      var scopes: [ASAuthorization.Scope] = []
      if requestedScopes.contains("email") { scopes.append(.email) }
      if requestedScopes.contains("fullName") { scopes.append(.fullName) }
      request.requestedScopes = scopes
      request.state = node.props["state"] as? String
      request.nonce = node.props["nonce"] as? String

      let controller = ASAuthorizationController(authorizationRequests: [request])
      controller.delegate = self
      controller.presentationContextProvider = self
      authorizationController = controller
      pencilLease.acquire(model: model, window: window)
      controller.performRequests()
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
      button?.window ?? ASPresentationAnchor()
    }

    func authorizationController(
      controller: ASAuthorizationController,
      didCompleteWithAuthorization authorization: ASAuthorization
    ) {
      guard isActive else {
        authorizationController = nil
        pencilLease.release()
        return
      }
      defer {
        authorizationController = nil
        pencilLease.release()
      }
      guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
        node.emit(
          model, "error",
          [
            "code": -3, "message": "Apple returned an unexpected credential type.",
            "cancelled": false,
          ])
        return
      }
      let token = credential.identityToken.flatMap { String(data: $0, encoding: .utf8) }
      let authorizationCode = credential.authorizationCode.flatMap {
        String(data: $0, encoding: .utf8)
      }
      var payload: [String: Any] = ["userIdentifier": credential.user]
      payload["state"] = credential.state
      payload["email"] = credential.email
      payload["givenName"] = credential.fullName?.givenName
      payload["familyName"] = credential.fullName?.familyName
      payload["identityToken"] = token
      payload["authorizationCode"] = authorizationCode
      switch credential.realUserStatus {
      case .likelyReal: payload["realUserStatus"] = "likelyReal"
      case .unknown: payload["realUserStatus"] = "unknown"
      case .unsupported: payload["realUserStatus"] = "unsupported"
      @unknown default: payload["realUserStatus"] = "unknown"
      }
      node.emit(model, "credential", payload)
    }

    func authorizationController(
      controller: ASAuthorizationController, didCompleteWithError error: Error
    ) {
      guard isActive else {
        authorizationController = nil
        pencilLease.release()
        return
      }
      defer {
        authorizationController = nil
        pencilLease.release()
      }
      let nsError = error as NSError
      let cancelled = (error as? ASAuthorizationError)?.code == .canceled
      node.emit(
        model, "error",
        [
          "code": nsError.code,
          "message": nsError.localizedDescription,
          "cancelled": cancelled,
        ])
    }

    func deactivate() {
      isActive = false
      guard let controller = authorizationController else {
        pencilLease.release()
        return
      }
      controller.delegate = nil
      controller.presentationContextProvider = nil
      if #available(iOS 16.0, *) { controller.cancel() }
      authorizationController = nil
      pencilLease.release()
    }
  }
}

private struct BloomStoreKitView: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  @State private var didReportUnavailable = false

  @ViewBuilder var body: some View {
    if #available(iOS 17.0, *) {
      switch node.type {
      case "storeProduct":
        reporting(
          ProductView(
            id: node.string("productId"),
            prefersPromotionalIcon: node.bool("prefersPromotionalIcon")))
      case "store":
        reporting(
          StoreView(
            ids: node.props["productIds"] as? [String] ?? [],
            prefersPromotionalIcon: node.bool("prefersPromotionalIcon")))
      default:
        subscriptionStore
      }
    } else {
      Text("StoreKit purchase views require iOS 17 or later.")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .onAppear {
          guard !didReportUnavailable else { return }
          didReportUnavailable = true
          node.emit(model, "unavailable", "StoreKit purchase views require iOS 17 or later.")
        }
    }
  }

  @available(iOS 17.0, *)
  private var subscriptionStore: some View {
    let ids = node.props["productIds"] as? [String] ?? []
    let marketing = node.string("marketingContent")
    return reporting(
      SubscriptionStoreView(productIDs: ids) {
        if !marketing.isEmpty { Text(marketing) }
      })
  }

  @available(iOS 17.0, *)
  private func reporting<Content: View>(_ content: Content) -> some View {
    content.onInAppPurchaseCompletion { product, result in
      report(product: product, result: result)
    }
  }

  @MainActor
  private func report(product: Product, result: Result<Product.PurchaseResult, Error>) {
    let productId = product.id
    var payload: [String: Any] = ["productId": productId]
    switch result {
    case .failure(let error):
      payload["status"] = "error"
      payload["message"] = error.localizedDescription
    case .success(let purchaseResult):
      switch purchaseResult {
      case .success(let verification):
        switch verification {
        case .verified(let transaction):
          payload["status"] = "verified"
          payload["transactionId"] = String(transaction.id)
        case .unverified(let transaction, let error):
          payload["status"] = "unverified"
          payload["transactionId"] = String(transaction.id)
          payload["message"] = error.localizedDescription
        }
      case .userCancelled:
        payload["status"] = "cancelled"
      case .pending:
        payload["status"] = "pending"
      @unknown default:
        payload["status"] = "unknown"
      }
    }
    node.emit(model, "purchaseCompletion", payload)
  }
}

private struct BloomApplePayButton: UIViewRepresentable {
  let node: BloomTreeNode
  let model: BloomPropsModel

  func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

  func makeUIView(context: Context) -> UIView {
    let container = UIView(frame: .zero)
    container.backgroundColor = .clear
    installButton(in: container, coordinator: context.coordinator)
    return container
  }

  func updateUIView(_ container: UIView, context: Context) {
    let coordinator = context.coordinator
    coordinator.node = node
    coordinator.model = model
    let type = node.string("buttonType", "buy")
    let style = node.string("buttonStyle", "black")
    if coordinator.buttonType != type || coordinator.buttonStyle != style {
      installButton(in: container, coordinator: coordinator)
    }
    coordinator.button?.cornerRadius = CGFloat(node.number("cornerRadius", 6))
  }

  private func installButton(in container: UIView, coordinator: Coordinator) {
    coordinator.button?.removeFromSuperview()
    let button = PKPaymentButton(
      paymentButtonType: paymentType(node.string("buttonType", "buy")),
      paymentButtonStyle: paymentStyle(node.string("buttonStyle", "black")))
    button.cornerRadius = CGFloat(node.number("cornerRadius", 6))
    button.addTarget(coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(button)
    NSLayoutConstraint.activate([
      button.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      button.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      button.topAnchor.constraint(equalTo: container.topAnchor),
      button.bottomAnchor.constraint(equalTo: container.bottomAnchor),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])
    coordinator.button = button
    coordinator.buttonType = node.string("buttonType", "buy")
    coordinator.buttonStyle = node.string("buttonStyle", "black")
  }

  private func paymentStyle(_ name: String) -> PKPaymentButtonStyle {
    switch name {
    case "automatic": return .automatic
    case "white": return .white
    case "whiteOutline": return .whiteOutline
    default: return .black
    }
  }

  private func paymentType(_ name: String) -> PKPaymentButtonType {
    switch name {
    case "plain": return .plain
    case "setUp": return .setUp
    case "inStore": return .inStore
    case "donate": return .donate
    case "checkout": return .checkout
    case "book": return .book
    case "subscribe": return .subscribe
    case "reload": return .reload
    case "addMoney": return .addMoney
    case "topUp": return .topUp
    case "order": return .order
    case "rent": return .rent
    case "support": return .support
    case "contribute": return .contribute
    case "tip": return .tip
    case "continuePayment": return .continue
    default: return .buy
    }
  }

  final class Coordinator: NSObject {
    var node: BloomTreeNode
    var model: BloomPropsModel
    weak var button: PKPaymentButton?
    var buttonType = ""
    var buttonStyle = ""

    init(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
    }

    @objc func didTap() { node.emit(model, "press", true) }
  }
}

private struct BloomRequestReview: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel

  @ViewBuilder var body: some View {
    if #available(iOS 16.0, *) {
      BloomAvailableRequestReview(node: node, model: model)
    } else {
      Color.clear
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
        .onAppear {
          node.emit(
            model, "unsupported", "Review requests through SwiftUI require iOS 16 or later.")
        }
    }
  }
}

@available(iOS 16.0, *)
private struct BloomAvailableRequestReview: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  @Environment(\.requestReview) private var requestReview
  @State private var didRequest = false

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .accessibilityHidden(true)
      .onAppear {
        guard !didRequest else { return }
        didRequest = true
        requestReview()
        node.emit(model, "requested", true)
      }
  }
}
