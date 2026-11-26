@preconcurrency import PassKit
import Contacts
import SwiftUI
import UIKit

@MainActor
func bloomApplePayView(
  node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?
) -> AnyView? {
  guard node.type == "applePayAuthorization" else { return nil }
  return AnyView(BloomTreeApplePay(node: node, model: model, namespace: namespace))
}

private struct BloomTreeApplePay: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  let namespace: Namespace.ID?

  var body: some View {
    BloomTreeNodeView(
      node: node.slots["content"] ?? BloomTreeNode([:]),
      model: model,
      namespace: namespace
    )
    .background {
      BloomApplePayAnchor(node: node, model: model)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
  }
}

private struct BloomApplePayAnchor: UIViewRepresentable {
  let node: BloomTreeNode
  let model: BloomPropsModel

  func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

  func makeUIView(context: Context) -> BloomApplePayAnchorView {
    let view = BloomApplePayAnchorView(frame: .zero)
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    view.isAccessibilityElement = false
    view.windowChanged = { [weak coordinator = context.coordinator] window in
      coordinator?.anchorChanged(to: window)
    }
    context.coordinator.update(node: node, model: model)
    return view
  }

  func updateUIView(_ view: BloomApplePayAnchorView, context: Context) {
    let coordinator = context.coordinator
    coordinator.update(node: node, model: model)
    coordinator.anchorChanged(to: view.window)
  }

  static func dismantleUIView(_ uiView: BloomApplePayAnchorView, coordinator: Coordinator) {
    coordinator.deactivate()
  }

  @MainActor
  final class Coordinator: NSObject, @preconcurrency PKPaymentAuthorizationControllerDelegate {
    private enum PendingInteractiveUpdate {
      case contact(
        id: String, contact: PKContact,
        handler: (PKPaymentRequestShippingContactUpdate) -> Void)
      case method(
        id: String,
        handler: (PKPaymentRequestShippingMethodUpdate) -> Void)
      case paymentMethod(
        id: String, handler: (PKPaymentRequestPaymentMethodUpdate) -> Void)
      case coupon(
        id: String, code: String, handler: (PKPaymentRequestCouponCodeUpdate) -> Void)

      var id: String {
        switch self {
        case .contact(let id, _, _), .method(let id, _),
          .paymentMethod(let id, _), .coupon(let id, _, _): return id
        }
      }

      var contact: PKContact? {
        if case .contact(_, let contact, _) = self { return contact }
        return nil
      }

      var timeoutCode: String {
        switch self {
        case .contact, .method: return "shippingSelectionTimedOut"
        default: return "interactiveUpdateTimedOut"
        }
      }

      var isShipping: Bool {
        switch self {
        case .contact, .method: return true
        default: return false
        }
      }
    }

    var node: BloomTreeNode
    var model: BloomPropsModel
    @MainActor private lazy var pencilLease = BloomNativePencilPresentationLease()
    weak var anchorWindow: UIWindow?
    var authorizationController: PKPaymentAuthorizationController?
    var pendingCompletion: ((PKPaymentAuthorizationResult) -> Void)?
    var timeoutTask: Task<Void, Never>?
    var requestId: String?
    var attemptId = 0
    var pendingAttemptId: Int?
    var wasPresented = false
    var startedForCurrentPresentation = false
    var waitingForDismissalAcknowledgement = false
    var isActive = true
    var isFinishing = false
    var wasAuthorizedSuccessfully = false
    var didEmitFinished = false
    var currentSummaryItems: [PKPaymentSummaryItem] = []
    var currentShippingMethods: [PKShippingMethod] = []
    private var pendingInteractiveUpdate: PendingInteractiveUpdate?
    var interactiveUpdateTimeoutTask: Task<Void, Never>?
    private var pendingMerchantSession: ((PKPaymentRequestMerchantSessionUpdate) -> Void)?
    private var merchantSessionUpdateId: String?
    private var merchantSessionTimeoutTask: Task<Void, Never>?

    init(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
    }

    @MainActor func update(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
      isActive = true
      let nowPresented = node.bool("isPresented")
      if !nowPresented {
        if authorizationController != nil {
          wasPresented = false
          dismissFromDart()
          return
        }
        if wasPresented { finishWithoutController() }
        wasPresented = false
        startedForCurrentPresentation = false
        waitingForDismissalAcknowledgement = false
        requestId = nil
        attemptId = 0
        wasAuthorizedSuccessfully = false
      } else {
        wasPresented = true
        startIfReady()
        consumeControlledCompletion()
        consumeShippingSelectionCompletion()
        consumeSummaryUpdateCompletion("paymentMethodCompletion", type: "paymentMethod")
        consumeSummaryUpdateCompletion("couponCompletion", type: "coupon")
        consumeMerchantSessionCompletion()
      }
    }

    @MainActor func anchorChanged(to window: UIWindow?) {
      anchorWindow = window
      if window != nil { startIfReady() }
    }

    @MainActor private func startIfReady() {
      guard isActive, node.bool("isPresented"), !startedForCurrentPresentation,
        !waitingForDismissalAcknowledgement, authorizationController == nil,
        anchorWindow != nil
      else { return }
      startedForCurrentPresentation = true
      requestId = UUID().uuidString
      attemptId = 0
      wasAuthorizedSuccessfully = false
      isFinishing = false
      didEmitFinished = false
      guard let request = buildRequest() else { return }

      let networks = request.supportedNetworks
      guard PKPaymentAuthorizationController.canMakePayments() else {
        failBeforePresentation(
          "paymentsUnavailable", "This device can't authorize Apple Pay payments.")
        return
      }
      guard
        PKPaymentAuthorizationController.canMakePayments(
          usingNetworks: networks, capabilities: request.merchantCapabilities)
      else {
        failBeforePresentation(
          "noSupportedCard", "No available card supports this merchant's networks and capabilities."
        )
        return
      }

      let controller = PKPaymentAuthorizationController(paymentRequest: request)
      controller.delegate = self
      authorizationController = controller
      pencilLease.acquire(model: model, window: anchorWindow)
      let presentingRequestId = requestId
      controller.present { [weak self] presented in
        Task { @MainActor [weak self] in
          guard let self, self.isActive, self.requestId == presentingRequestId else { return }
          guard presented else {
            self.authorizationController = nil
            self.failBeforePresentation(
              "presentationFailed", "Apple Pay could not present its authorization sheet.")
            return
          }
          guard self.authorizationController != nil else { return }
          self.node.emit(self.model, "presented", presentingRequestId)
        }
      }
    }

    @MainActor private func buildRequest() -> PKPaymentRequest? {
      let merchant = node.string("merchantIdentifier")
      let country = node.string("countryCode")
      let currency = node.string("currencyCode")
      let items = node.props["summaryItems"] as? [[String: Any]] ?? []
      let networkNames = node.props["supportedNetworks"] as? [String] ?? []
      let capabilityNames = node.props["merchantCapabilities"] as? [String] ?? []
      guard !merchant.isEmpty, country.count == 2, currency.count == 3,
        !items.isEmpty, !networkNames.isEmpty, !capabilityNames.isEmpty
      else {
        failBeforePresentation(
          "invalidRequest",
          "Apple Pay requires a merchant, ISO country and currency codes, summary items, networks, and capabilities."
        )
        return nil
      }
      guard let networks = paymentNetworks(networkNames),
        let capabilities = merchantCapabilities(capabilityNames)
      else {
        failBeforePresentation(
          "unsupportedConfiguration",
          "The payment request contains an unsupported network or merchant capability.")
        return nil
      }
      var summaryItems: [PKPaymentSummaryItem] = []
      for (index, item) in items.enumerated() {
        guard let label = item["label"] as? String, !label.isEmpty,
          let amount = item["amount"] as? String,
          amount.range(
            of: #"^-?(?:0|[1-9][0-9]{0,11})(?:\.[0-9]{1,3})?$"#,
            options: .regularExpression) != nil
        else {
          failBeforePresentation(
            "invalidSummaryItem",
            "A payment summary item has an invalid label or decimal amount.")
          return nil
        }
        let type: PKPaymentSummaryItemType =
          (item["type"] as? String) == "pending" ? .pending : .final
        let decimal = NSDecimalNumber(
          string: amount, locale: Locale(identifier: "en_US_POSIX"))
        guard decimal != NSDecimalNumber.notANumber,
          index != items.count - 1
            || (type == .final && decimal.compare(NSDecimalNumber.zero) != .orderedAscending)
        else {
          failBeforePresentation(
            "invalidSummaryItem",
            "The final Apple Pay summary item must be a non-negative decimal total.")
          return nil
        }
        summaryItems.append(
          PKPaymentSummaryItem(label: label, amount: decimal, type: type))
      }
      let request = PKPaymentRequest()
      request.merchantIdentifier = merchant
      request.countryCode = country
      request.currencyCode = currency
      request.supportedNetworks = networks
      request.merchantCapabilities = capabilities
      request.paymentSummaryItems = summaryItems
      if node.bool("supportsCouponCode") {
        guard #available(iOS 15.0, *) else {
          failBeforePresentation(
            "couponCodeUnsupported", "Coupon entry requires iOS 15 or later.")
          return nil
        }
        request.supportsCouponCode = true
      }
      guard let shippingMethods = paymentShippingMethods(
        node.props["shippingMethods"] as? [[String: Any]] ?? [])
      else {
        failBeforePresentation(
          "invalidShippingMethod",
          "A shipping method has an invalid identifier, label, or decimal amount.")
        return nil
      }
      request.shippingMethods = shippingMethods
      currentSummaryItems = summaryItems
      currentShippingMethods = shippingMethods
      switch node.string("shippingType") {
      case "delivery": request.shippingType = .delivery
      case "storePickup": request.shippingType = .storePickup
      case "servicePickup": request.shippingType = .servicePickup
      case "shipping", "": request.shippingType = .shipping
      default:
        failBeforePresentation(
          "invalidShippingType", "The Apple Pay shipping type is unsupported.")
        return nil
      }
      request.requiredBillingContactFields = contactFields(
        node.props["requiredBillingContactFields"] as? [String] ?? [])
      request.requiredShippingContactFields = contactFields(
        node.props["requiredShippingContactFields"] as? [String] ?? [])
      return request
    }

    private func paymentShippingMethods(
      _ values: [[String: Any]]
    ) -> [PKShippingMethod]? {
      var result: [PKShippingMethod] = []
      var identifiers = Set<String>()
      for value in values {
        guard let identifier = value["identifier"] as? String,
          !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          identifiers.insert(identifier).inserted,
          let label = value["label"] as? String, !label.isEmpty,
          let amount = value["amount"] as? String,
          amount.range(
            of: #"^(?:0|[1-9][0-9]{0,11})(?:\.[0-9]{1,3})?$"#,
            options: .regularExpression) != nil
        else { return nil }
        let decimal = NSDecimalNumber(
          string: amount, locale: Locale(identifier: "en_US_POSIX"))
        guard decimal != NSDecimalNumber.notANumber else { return nil }
        let method = PKShippingMethod(label: label, amount: decimal)
        method.identifier = identifier
        method.detail = value["detail"] as? String
        result.append(method)
      }
      return result
    }

    private func paymentNetworks(_ names: [String]) -> [PKPaymentNetwork]? {
      var result: [PKPaymentNetwork] = []
      for name in names {
        let network: PKPaymentNetwork
        switch name {
        case "visa": network = .visa
        case "mastercard": network = .masterCard
        case "amex": network = .amex
        case "discover": network = .discover
        case "chinaUnionPay": network = .chinaUnionPay
        case "interac": network = .interac
        case "jcb": network = .JCB
        case "maestro": network = .maestro
        default: return nil
        }
        result.append(network)
      }
      return result
    }

    private func merchantCapabilities(_ names: [String]) -> PKMerchantCapability? {
      var result: PKMerchantCapability = []
      for name in names {
        switch name {
        case "threeDSecure": result.insert(.threeDSecure)
        case "emv": result.insert(.emv)
        case "credit": result.insert(.credit)
        case "debit": result.insert(.debit)
        default: return nil
        }
      }
      return result.isEmpty ? nil : result
    }

    private func contactFields(_ names: [String]) -> Set<PKContactField> {
      Set(
        names.compactMap { name in
          switch name {
          case "name": return .name
          case "emailAddress": return .emailAddress
          case "phoneNumber": return .phoneNumber
          case "postalAddress": return .postalAddress
          default: return nil
          }
        })
    }

    func presentationWindow(for controller: PKPaymentAuthorizationController) -> UIWindow? {
      anchorWindow
    }

    @available(iOS 14.0, *)
    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didRequestMerchantSessionUpdate handler: @escaping (PKPaymentRequestMerchantSessionUpdate) -> Void
    ) {
      guard isActive, controller === authorizationController, let requestId,
        node.bool("hasMerchantSessionHandler")
      else {
        handler(PKPaymentRequestMerchantSessionUpdate(status: .failure, merchantSession: nil))
        return
      }
      completePendingMerchantSessionAsFailure()
      let updateId = UUID().uuidString
      merchantSessionUpdateId = updateId
      pendingMerchantSession = handler
      scheduleMerchantSessionTimeout(requestId: requestId, updateId: updateId)
      node.emit(model, "merchantSessionRequested", [
        "requestId": requestId,
        "updateId": updateId,
      ])
    }

    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didSelectPaymentMethod paymentMethod: PKPaymentMethod,
      handler completion: @escaping (PKPaymentRequestPaymentMethodUpdate) -> Void
    ) {
      guard isActive, controller === authorizationController, let requestId else {
        let update = PKPaymentRequestPaymentMethodUpdate(
          errors: [shippingSelectionFailure("The Apple Pay host is no longer active.")],
          paymentSummaryItems: currentSummaryItems)
        update.status = .failure
        completion(update)
        return
      }
      guard node.bool("hasPaymentMethodHandler") else {
        completion(PKPaymentRequestPaymentMethodUpdate(paymentSummaryItems: currentSummaryItems))
        return
      }
      completePendingInteractiveAsFailure("A newer Apple Pay selection replaced the pending update.")
      let selectionId = UUID().uuidString
      pendingInteractiveUpdate = .paymentMethod(id: selectionId, handler: completion)
      scheduleInteractiveUpdateTimeout(requestId: requestId, selectionId: selectionId)
      node.emit(model, "paymentMethodSelected", [
        "requestId": requestId,
        "selectionId": selectionId,
        "paymentMethod": paymentMethodPayload(paymentMethod),
      ])
    }

    @available(iOS 15.0, *)
    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didChangeCouponCode couponCode: String,
      handler completion: @escaping (PKPaymentRequestCouponCodeUpdate) -> Void
    ) {
      guard isActive, controller === authorizationController, let requestId else {
        let update = PKPaymentRequestCouponCodeUpdate(
          errors: [shippingSelectionFailure("The Apple Pay host is no longer active.")],
          paymentSummaryItems: currentSummaryItems,
          shippingMethods: currentShippingMethods)
        update.status = .failure
        completion(update)
        return
      }
      guard node.bool("hasCouponCodeHandler") else {
        completion(PKPaymentRequestCouponCodeUpdate(
          errors: [], paymentSummaryItems: currentSummaryItems,
          shippingMethods: currentShippingMethods))
        return
      }
      completePendingInteractiveAsFailure("A newer Apple Pay selection replaced the pending update.")
      let selectionId = UUID().uuidString
      pendingInteractiveUpdate = .coupon(id: selectionId, code: couponCode, handler: completion)
      scheduleInteractiveUpdateTimeout(requestId: requestId, selectionId: selectionId)
      node.emit(model, "couponCodeChanged", [
        "requestId": requestId,
        "selectionId": selectionId,
        "code": couponCode,
      ])
    }

    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didSelectShippingContact contact: PKContact,
      handler completion: @escaping (PKPaymentRequestShippingContactUpdate) -> Void
    ) {
      guard isActive, controller === authorizationController, let requestId else {
        completion(
          PKPaymentRequestShippingContactUpdate(
            errors: [shippingSelectionFailure("The Apple Pay host is no longer active.")],
            paymentSummaryItems: currentSummaryItems,
            shippingMethods: currentShippingMethods))
        return
      }
      guard node.bool("hasShippingContactHandler") else {
        completion(
          PKPaymentRequestShippingContactUpdate(
            errors: [],
            paymentSummaryItems: currentSummaryItems,
            shippingMethods: currentShippingMethods))
        return
      }
      if pendingInteractiveUpdate != nil {
        completePendingInteractiveAsFailure(
          "A newer shipping selection replaced the pending selection.")
      }
      let selectionId = UUID().uuidString
      pendingInteractiveUpdate = .contact(
        id: selectionId, contact: contact, handler: completion)
      scheduleInteractiveUpdateTimeout(requestId: requestId, selectionId: selectionId)
      node.emit(
        model, "shippingContactSelected",
        [
          "requestId": requestId,
          "selectionId": selectionId,
          "type": "contact",
          "contact": contactPayload(contact),
        ])
    }

    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didSelectShippingMethod shippingMethod: PKShippingMethod,
      handler completion: @escaping (PKPaymentRequestShippingMethodUpdate) -> Void
    ) {
      guard isActive, controller === authorizationController, let requestId else {
        let update = PKPaymentRequestShippingMethodUpdate(
          paymentSummaryItems: currentSummaryItems)
        update.status = .failure
        completion(update)
        return
      }
      guard node.bool("hasShippingMethodHandler") else {
        completion(
          PKPaymentRequestShippingMethodUpdate(
            paymentSummaryItems: currentSummaryItems))
        return
      }
      if pendingInteractiveUpdate != nil {
        completePendingInteractiveAsFailure(
          "A newer shipping selection replaced the pending selection.")
      }
      let selectionId = UUID().uuidString
      pendingInteractiveUpdate = .method(id: selectionId, handler: completion)
      scheduleInteractiveUpdateTimeout(requestId: requestId, selectionId: selectionId)
      node.emit(
        model, "shippingMethodSelected",
        [
          "requestId": requestId,
          "selectionId": selectionId,
          "type": "method",
          "shippingMethodIdentifier": shippingMethod.identifier ?? "",
        ])
    }

    private func consumeShippingSelectionCompletion() {
      guard let completion = node.props["shippingCompletion"] as? [String: Any],
        completion["requestId"] as? String == requestId,
        let selectionId = completion["selectionId"] as? String,
        let pending = pendingInteractiveUpdate,
        pending.id == selectionId,
        pending.isShipping,
        let items = paymentSummaryItems(
          completion["summaryItems"] as? [[String: Any]] ?? []),
        let methods = completion["shippingMethods"] == nil
          ? currentShippingMethods
          : paymentShippingMethods(completion["shippingMethods"] as? [[String: Any]] ?? [])
      else { return }

      interactiveUpdateTimeoutTask?.cancel()
      interactiveUpdateTimeoutTask = nil
      pendingInteractiveUpdate = nil
      let errors = selectionErrors(
        completion["errors"] as? [[String: Any]] ?? [], contact: pending.contact)
      currentSummaryItems = items
      if case .contact = pending { currentShippingMethods = methods }
      switch pending {
      case .contact(_, _, let handler):
        handler(
          PKPaymentRequestShippingContactUpdate(
            errors: errors,
            paymentSummaryItems: items,
            shippingMethods: methods))
      case .method(_, let handler):
        let update = PKPaymentRequestShippingMethodUpdate(paymentSummaryItems: items)
        update.status = errors.isEmpty ? .success : .failure
        if completion["shippingMethods"] != nil, #available(iOS 15.0, *) {
          update.shippingMethods = methods
          currentShippingMethods = methods
        }
        handler(update)
      case .paymentMethod(_, let handler):
        let update = PKPaymentRequestPaymentMethodUpdate(
          errors: errors, paymentSummaryItems: items)
        update.status = errors.isEmpty ? .success : .failure
        handler(update)
      case .coupon(_, _, let handler):
        let update = PKPaymentRequestCouponCodeUpdate(
          errors: errors, paymentSummaryItems: items, shippingMethods: methods)
        update.status = errors.isEmpty ? .success : .failure
        handler(update)
      }
    }

    private func consumeSummaryUpdateCompletion(_ key: String, type: String) {
      guard let response = node.props[key] as? [String: Any],
        response["requestId"] as? String == requestId,
        let selectionId = response["selectionId"] as? String,
        let pending = pendingInteractiveUpdate, pending.id == selectionId,
        let items = paymentSummaryItems(response["summaryItems"] as? [[String: Any]] ?? []),
        let methods = response["shippingMethods"] == nil
          ? currentShippingMethods
          : paymentShippingMethods(response["shippingMethods"] as? [[String: Any]] ?? [])
      else { return }
      switch (type, pending) {
      case ("paymentMethod", .paymentMethod), ("coupon", .coupon): break
      default: return
      }
      interactiveUpdateTimeoutTask?.cancel()
      interactiveUpdateTimeoutTask = nil
      pendingInteractiveUpdate = nil
      currentSummaryItems = items
      if response["shippingMethods"] != nil { currentShippingMethods = methods }
      let errors = summaryUpdateErrors(response)
      let succeeded = errors.isEmpty
      switch pending {
      case .paymentMethod(_, let handler):
        let update = PKPaymentRequestPaymentMethodUpdate(
          errors: errors, paymentSummaryItems: items)
        update.status = succeeded ? .success : .failure
        if response["shippingMethods"] != nil, #available(iOS 15.0, *) {
          update.shippingMethods = methods
        }
        handler(update)
      case .coupon(_, _, let handler):
        let update = PKPaymentRequestCouponCodeUpdate(
          errors: errors, paymentSummaryItems: items, shippingMethods: methods)
        update.status = succeeded ? .success : .failure
        handler(update)
      default: return
      }
    }

    private func summaryUpdateErrors(_ response: [String: Any]) -> [NSError] {
      guard let message = response["error"] as? String, !message.isEmpty else { return [] }
      switch response["errorType"] as? String {
      case "invalidCoupon":
        if #available(iOS 15.0, *) {
          return [PKPaymentRequest.paymentCouponCodeInvalidError(
            localizedDescription: message) as NSError]
        }
      case "expiredCoupon":
        if #available(iOS 15.0, *) {
          return [PKPaymentRequest.paymentCouponCodeExpiredError(
            localizedDescription: message) as NSError]
        }
      default: break
      }
      return [shippingSelectionFailure(message)]
    }

    private func consumeMerchantSessionCompletion() {
      guard let response = node.props["merchantSessionCompletion"] as? [String: Any],
        response["requestId"] as? String == requestId,
        response["updateId"] as? String == merchantSessionUpdateId,
        let handler = pendingMerchantSession,
        let status = response["status"] as? String
      else { return }
      let session = response["merchantSession"] as? [String: Any]
      guard status == "failure" || (status == "success" && !(session?.isEmpty ?? true))
      else { return }
      merchantSessionTimeoutTask?.cancel()
      merchantSessionTimeoutTask = nil
      merchantSessionUpdateId = nil
      pendingMerchantSession = nil
      if status == "failure" {
        handler(PKPaymentRequestMerchantSessionUpdate(status: .failure, merchantSession: nil))
      } else if let session {
        handler(PKPaymentRequestMerchantSessionUpdate(
          status: .success, merchantSession: PKPaymentMerchantSession(dictionary: session)))
      }
    }

    private func scheduleMerchantSessionTimeout(requestId: String, updateId: String) {
      merchantSessionTimeoutTask?.cancel()
      merchantSessionTimeoutTask = Task { @MainActor [weak self] in
        try? await Task.sleep(nanoseconds: 25_000_000_000)
        guard !Task.isCancelled, let self,
          self.requestId == requestId, self.merchantSessionUpdateId == updateId
        else { return }
        self.completePendingMerchantSessionAsFailure()
        self.node.emit(self.model, "error", [
          "requestId": requestId,
          "updateId": updateId,
          "code": "merchantSessionTimedOut",
          "message": "Apple Pay merchant validation timed out after 25 seconds.",
        ])
      }
    }

    private func completePendingMerchantSessionAsFailure() {
      merchantSessionTimeoutTask?.cancel()
      merchantSessionTimeoutTask = nil
      let handler = pendingMerchantSession
      pendingMerchantSession = nil
      merchantSessionUpdateId = nil
      handler?(PKPaymentRequestMerchantSessionUpdate(status: .failure, merchantSession: nil))
    }

    private func paymentMethodPayload(_ method: PKPaymentMethod) -> [String: Any] {
      var value: [String: Any] = [:]
      if let network = method.network { value["network"] = String(describing: network) }
      if let displayName = method.displayName { value["displayName"] = displayName }
      switch method.type {
      case .debit: value["type"] = "debit"
      case .credit: value["type"] = "credit"
      case .prepaid: value["type"] = "prepaid"
      case .store: value["type"] = "store"
      default: break
      }
      return value
    }

    private func paymentSummaryItems(
      _ values: [[String: Any]]
    ) -> [PKPaymentSummaryItem]? {
      guard !values.isEmpty else { return nil }
      var result: [PKPaymentSummaryItem] = []
      for (index, value) in values.enumerated() {
        guard let label = value["label"] as? String, !label.isEmpty,
          let amount = value["amount"] as? String,
          amount.range(
            of: #"^-?(?:0|[1-9][0-9]{0,11})(?:\.[0-9]{1,3})?$"#,
            options: .regularExpression) != nil
        else { return nil }
        let decimal = NSDecimalNumber(
          string: amount, locale: Locale(identifier: "en_US_POSIX"))
        guard decimal != NSDecimalNumber.notANumber else { return nil }
        let type: PKPaymentSummaryItemType =
          (value["type"] as? String) == "pending" ? .pending : .final
        guard index != values.count - 1
          || (type == .final && decimal.compare(NSDecimalNumber.zero) != .orderedAscending)
        else { return nil }
        result.append(PKPaymentSummaryItem(label: label, amount: decimal, type: type))
      }
      return result
    }

    private func selectionErrors(
      _ values: [[String: Any]], contact: PKContact?
    ) -> [NSError] {
      values.compactMap { value in
        guard let type = value["type"] as? String,
          let message = value["message"] as? String, !message.isEmpty
        else { return nil }
        switch type {
        case "contactField":
          guard let name = value["contactField"] as? String,
            let field = contactField(name)
          else { return nil }
          return PKPaymentRequest.paymentContactInvalidError(
            withContactField: field, localizedDescription: message) as NSError
        case "shippingAddressField":
          guard let name = value["addressField"] as? String,
            let key = addressKey(name)
          else { return nil }
          return PKPaymentRequest.paymentShippingAddressInvalidError(
            withKey: key, localizedDescription: message) as NSError
        case "shippingAddressUnserviceable":
          return PKPaymentRequest.paymentShippingAddressUnserviceableError(
            withLocalizedDescription: message) as NSError
        case "message":
          return shippingSelectionFailure(message)
        default: return nil
        }
      }
    }

    private func contactField(_ name: String) -> PKContactField? {
      switch name {
      case "name": return .name
      case "emailAddress": return .emailAddress
      case "phoneNumber": return .phoneNumber
      case "postalAddress": return .postalAddress
      default: return nil
      }
    }

    private func addressKey(_ name: String) -> String? {
      switch name {
      case "street": return CNPostalAddressStreetKey
      case "city": return CNPostalAddressCityKey
      case "subAdministrativeArea": return CNPostalAddressSubAdministrativeAreaKey
      case "state": return CNPostalAddressStateKey
      case "postalCode": return CNPostalAddressPostalCodeKey
      case "country": return CNPostalAddressCountryKey
      case "isoCountryCode": return CNPostalAddressISOCountryCodeKey
      case "subLocality": return CNPostalAddressSubLocalityKey
      default: return nil
      }
    }

    private func shippingSelectionFailure(_ message: String) -> NSError {
      NSError(
        domain: PKPaymentErrorDomain,
        code: PKPaymentError.unknownError.rawValue,
        userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func scheduleInteractiveUpdateTimeout(
      requestId: String, selectionId: String
    ) {
      interactiveUpdateTimeoutTask?.cancel()
      interactiveUpdateTimeoutTask = Task { @MainActor [weak self] in
        try? await Task.sleep(nanoseconds: 25_000_000_000)
        guard !Task.isCancelled, let self,
          self.requestId == requestId,
          self.pendingInteractiveUpdate?.id == selectionId
        else { return }
        let errorCode = self.pendingInteractiveUpdate?.timeoutCode
          ?? "interactiveUpdateTimedOut"
        self.completePendingInteractiveAsFailure(
          "The app did not return an Apple Pay update in time.")
        self.node.emit(
          self.model, "error",
          [
            "requestId": requestId,
            "selectionId": selectionId,
            "code": errorCode,
            "message": errorCode == "shippingSelectionTimedOut"
              ? "Apple Pay shipping selection timed out after 25 seconds."
              : "Apple Pay selection timed out after 25 seconds.",
          ])
      }
    }

    private func completePendingInteractiveAsFailure(_ message: String) {
      interactiveUpdateTimeoutTask?.cancel()
      interactiveUpdateTimeoutTask = nil
      guard let pending = pendingInteractiveUpdate else { return }
      pendingInteractiveUpdate = nil
      let error = shippingSelectionFailure(message)
      switch pending {
      case .contact(_, _, let handler):
        handler(
          PKPaymentRequestShippingContactUpdate(
            errors: [error],
            paymentSummaryItems: currentSummaryItems,
            shippingMethods: currentShippingMethods))
      case .method(_, let handler):
        let update = PKPaymentRequestShippingMethodUpdate(
          paymentSummaryItems: currentSummaryItems)
        update.status = .failure
        handler(update)
      case .paymentMethod(_, let handler):
        let update = PKPaymentRequestPaymentMethodUpdate(
          errors: [error], paymentSummaryItems: currentSummaryItems)
        update.status = .failure
        handler(update)
      case .coupon(_, _, let handler):
        let update = PKPaymentRequestCouponCodeUpdate(
          errors: [error], paymentSummaryItems: currentSummaryItems,
          shippingMethods: currentShippingMethods)
        update.status = .failure
        handler(update)
      }
    }

    private func consumeControlledCompletion() {
      guard let completion = node.props["completion"] as? [String: Any],
        completion["requestId"] as? String == requestId,
        let id = completion["attemptId"] as? Int,
        id == pendingAttemptId,
        let handler = pendingCompletion
      else { return }
      timeoutTask?.cancel()
      timeoutTask = nil
      pendingCompletion = nil
      pendingAttemptId = nil
      let statusName = completion["status"] as? String ?? "failure"
      let success = statusName == "success"
      wasAuthorizedSuccessfully = success
      let errorMessages = completion["errors"] as? [String] ?? []
      let errors: [Error] = errorMessages.map { message in
        PKPaymentError(.unknownError, userInfo: [NSLocalizedDescriptionKey: message])
      }
      handler(PKPaymentAuthorizationResult(status: success ? .success : .failure, errors: errors))
    }

    func paymentAuthorizationController(
      _ controller: PKPaymentAuthorizationController,
      didAuthorizePayment payment: PKPayment,
      handler completion: @escaping (PKPaymentAuthorizationResult) -> Void
    ) {
      guard isActive, controller === authorizationController,
        let requestId
      else {
        completion(PKPaymentAuthorizationResult(status: .failure, errors: []))
        return
      }
      if pendingCompletion != nil {
        let replacedAttemptId = pendingAttemptId
        completePendingAsFailure(
          message: "A new Apple Pay authorization arrived before the previous result was returned.")
        if let replacedAttemptId {
          node.emit(
            model, "error",
            [
              "requestId": requestId,
              "attemptId": replacedAttemptId,
              "code": "authorizationReplaced",
              "message": "A newer Apple Pay authorization replaced the pending attempt.",
            ])
        }
      }
      attemptId += 1
      pendingAttemptId = attemptId
      pendingCompletion = completion
      scheduleTimeout(requestId: requestId, attemptId: attemptId)
      node.emit(
        model, "authorized",
        authorizationPayload(payment, requestId: requestId, attemptId: attemptId))
    }

    private func authorizationPayload(
      _ payment: PKPayment, requestId: String, attemptId: Int
    ) -> [String: Any] {
      let token = payment.token
      var payload: [String: Any] = [
        "requestId": requestId,
        "attemptId": attemptId,
        "paymentDataBase64": token.paymentData.base64EncodedString(),
        "transactionIdentifier": token.transactionIdentifier,
      ]
      if let network = token.paymentMethod.network {
        payload["network"] = String(describing: network)
      }
      payload["displayName"] = token.paymentMethod.displayName
      if let contact = payment.billingContact {
        payload["billingContact"] = contactPayload(contact)
      }
      if let contact = payment.shippingContact {
        payload["shippingContact"] = contactPayload(contact)
      }
      return payload
    }

    private func contactPayload(_ contact: PKContact) -> [String: Any] {
      var payload: [String: Any] = [:]
      if let name = contact.name {
        payload["givenName"] = name.givenName
        payload["middleName"] = name.middleName
        payload["familyName"] = name.familyName
      }
      if let email = contact.emailAddress { payload["emailAddress"] = email }
      if let phone = contact.phoneNumber { payload["phoneNumber"] = phone.stringValue }
      if let address = contact.postalAddress {
        payload["postalAddress"] = [
          "street": address.street,
          "city": address.city,
          "subAdministrativeArea": address.subAdministrativeArea,
          "state": address.state,
          "postalCode": address.postalCode,
          "country": address.country,
          "isoCountryCode": address.isoCountryCode,
          "subLocality": address.subLocality,
        ]
      }
      return payload
    }

    private func scheduleTimeout(requestId: String, attemptId: Int) {
      timeoutTask?.cancel()
      timeoutTask = Task { @MainActor [weak self] in
        try? await Task.sleep(nanoseconds: 25_000_000_000)
        guard !Task.isCancelled, let self,
          self.requestId == requestId, self.pendingAttemptId == attemptId
        else { return }
        self.completePendingAsFailure(
          message: "The app did not return an Apple Pay authorization result in time.")
        self.node.emit(
          self.model, "error",
          [
            "requestId": requestId,
            "code": "authorizationTimedOut",
            "message": "Apple Pay authorization timed out after 25 seconds.",
          ])
      }
    }

    private func completePendingAsFailure(message: String) {
      timeoutTask?.cancel()
      timeoutTask = nil
      let handler = pendingCompletion
      pendingCompletion = nil
      pendingAttemptId = nil
      handler?(
        PKPaymentAuthorizationResult(
          status: .failure,
          errors: [PKPaymentError(.unknownError, userInfo: [NSLocalizedDescriptionKey: message])]))
    }

    @MainActor private func failBeforePresentation(_ code: String, _ message: String) {
      guard let requestId else { return }
      pencilLease.release()
      waitingForDismissalAcknowledgement = true
      startedForCurrentPresentation = true
      didEmitFinished = true
      node.emit(model, "error", ["requestId": requestId, "code": code, "message": message])
      node.emit(model, "finished", requestId)
    }

    private func dismissFromDart() {
      guard let controller = authorizationController else { return }
      guard !isFinishing else { return }
      isFinishing = true
      completePendingInteractiveAsFailure(
        "The app dismissed Apple Pay before returning the payment update.")
      completePendingMerchantSessionAsFailure()
      if pendingCompletion != nil {
        completePendingAsFailure(
          message: "The app dismissed Apple Pay before completing authorization.")
      }
      controller.dismiss {
        Task { @MainActor [weak self] in
          self?.finishSheet(controller: controller, cancelled: true)
        }
      }
    }

    func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
      guard controller === authorizationController else { return }
      completePendingInteractiveAsFailure(
        "Apple Pay closed before the payment update was returned.")
      completePendingMerchantSessionAsFailure()
      if pendingCompletion != nil {
        completePendingAsFailure(
          message: "Apple Pay closed before the app completed authorization.")
      }
      controller.dismiss { [weak self, weak controller] in
        guard let self, let controller else { return }
        Task { @MainActor in
          self.finishSheet(controller: controller, cancelled: !self.wasAuthorizedSuccessfully)
        }
      }
    }

    @MainActor private func finishSheet(controller: PKPaymentAuthorizationController, cancelled: Bool) {
      guard controller === authorizationController, !didEmitFinished else { return }
      isFinishing = true
      didEmitFinished = true
      timeoutTask?.cancel()
      timeoutTask = nil
      completePendingInteractiveAsFailure(
        "Apple Pay closed before the payment update was returned.")
      completePendingMerchantSessionAsFailure()
      let finishedRequestId = requestId
      authorizationController = nil
      pendingCompletion = nil
      pendingAttemptId = nil
      pencilLease.release()
      waitingForDismissalAcknowledgement = true
      if let finishedRequestId {
        if cancelled { node.emit(model, "cancelled", finishedRequestId) }
        node.emit(model, "finished", finishedRequestId)
      }
      if !node.bool("isPresented") { finishWithoutController() }
    }

    private func finishWithoutController() {
      interactiveUpdateTimeoutTask?.cancel()
      interactiveUpdateTimeoutTask = nil
      pendingInteractiveUpdate = nil
      merchantSessionTimeoutTask?.cancel()
      merchantSessionTimeoutTask = nil
      pendingMerchantSession = nil
      merchantSessionUpdateId = nil
      requestId = nil
      attemptId = 0
      pendingAttemptId = nil
      pendingCompletion = nil
      startedForCurrentPresentation = false
      waitingForDismissalAcknowledgement = false
      wasAuthorizedSuccessfully = false
      isFinishing = false
      didEmitFinished = false
    }

    @MainActor func deactivate() {
      isActive = false
      timeoutTask?.cancel()
      interactiveUpdateTimeoutTask?.cancel()
      completePendingInteractiveAsFailure(
        "The Apple Pay host was removed before the payment update was returned.")
      merchantSessionTimeoutTask?.cancel()
      completePendingMerchantSessionAsFailure()
      if let controller = authorizationController {
        if pendingCompletion != nil {
          completePendingAsFailure(
            message: "The Apple Pay host was removed before authorization completed.")
        }
        controller.delegate = nil
        controller.dismiss { [pencilLease] in
          Task { @MainActor in pencilLease.release() }
        }
        authorizationController = nil
      } else {
        pencilLease.release()
      }
    }
  }
}

private final class BloomApplePayAnchorView: UIView {
  var windowChanged: ((UIWindow?) -> Void)?

  override func didMoveToWindow() {
    super.didMoveToWindow()
    windowChanged?(window)
  }
}
