import SwiftUI
import UIKit
import Vision
import VisionKit

/// VisionKit system interfaces. Register this provider from the native tree
/// dispatcher after BloomNativeVision.swift is added to the host build.
@MainActor
func bloomNativeVisionView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
  switch node.type {
  case "vision.dataScanner":
    if #available(iOS 16.0, *) {
      return AnyView(BloomDataScannerView(node: node, model: model))
    }
    return AnyView(BloomVisionUnavailableView(node: node, model: model, code: "unsupportedOS"))
  case "vision.imageAnalysis":
    if #available(iOS 16.0, *) {
      return AnyView(BloomImageAnalysisView(node: node, model: model))
    }
    return AnyView(BloomVisionUnavailableView(node: node, model: model, code: "unsupportedOS"))
  default:
    return nil
  }
}

@MainActor
private struct BloomVisionUnavailableView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  let code: String

  var body: some View {
    Color.clear.onAppear {
      if node.type == "vision.dataScanner" {
        node.emit(model, "availability", ["isSupported": false, "isAvailable": false])
      }
      node.emit(model, "error", [
        "code": code,
        "message": "This VisionKit interface requires iOS 16 or later.",
      ])
    }
  }
}

@available(iOS 16.0, *)
@MainActor
private struct BloomDataScannerView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .background {
        BloomDataScannerAnchor(node: node, model: model)
          .frame(width: 0, height: 0)
          .accessibilityHidden(true)
      }
  }
}

@available(iOS 16.0, *)
@MainActor
private struct BloomDataScannerAnchor: UIViewRepresentable {
  let node: BloomTreeNode
  let model: BloomPropsModel

  func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

  func makeUIView(context: Context) -> BloomVisionAnchorView {
    let view = BloomVisionAnchorView(frame: .zero)
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    view.isAccessibilityElement = false
    view.windowChanged = { [weak coordinator = context.coordinator] window in
      coordinator?.anchorChanged(to: window)
    }
    context.coordinator.update(node: node, model: model)
    return view
  }

  func updateUIView(_ view: BloomVisionAnchorView, context: Context) {
    context.coordinator.update(node: node, model: model)
    context.coordinator.anchorChanged(to: view.window)
  }

  static func dismantleUIView(_ view: BloomVisionAnchorView, coordinator: Coordinator) {
    coordinator.deactivate()
  }

  @MainActor
  final class Coordinator: NSObject, DataScannerViewControllerDelegate,
    UIAdaptivePresentationControllerDelegate
  {
    var node: BloomTreeNode
    var model: BloomPropsModel
    private weak var anchorWindow: UIWindow?
    private var scanner: DataScannerViewController?
    private var requestId: String?
    private var isActive = true
    private var isRequestedPresented = false
    private var didAttemptPresentation = false
    private var didEmitPresented = false
    private var isScanning = false
    private var isFinishing = false
    private var lastAvailability: (Bool, Bool)?
    private lazy var pencilLease = BloomNativePencilPresentationLease()

    init(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
    }

    func update(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
      guard isActive else { return }
      let requested = node.bool("isPresented")
      if requested {
        if !isRequestedPresented {
          isRequestedPresented = true
          didAttemptPresentation = false
          didEmitPresented = false
          isFinishing = false
          requestId = UUID().uuidString
        }
        presentIfReady()
      } else if isRequestedPresented || scanner != nil {
        isRequestedPresented = false
        dismissScanner(animated: true, notify: true)
      }
    }

    func anchorChanged(to window: UIWindow?) {
      anchorWindow = window
      guard let window else {
        if scanner != nil {
          isRequestedPresented = false
          dismissScanner(animated: false, notify: false)
        }
        return
      }
      if let scanner, let scannerWindow = scanner.viewIfLoaded?.window,
        scannerWindow !== window
      {
        isRequestedPresented = false
        dismissScanner(animated: false, notify: false)
        return
      }
      emitAvailability()
      presentIfReady()
    }

    private func availability() -> (supported: Bool, available: Bool) {
      return (DataScannerViewController.isSupported, DataScannerViewController.isAvailable)
    }

    private func emitAvailability() {
      let value = availability()
      guard lastAvailability?.0 != value.supported || lastAvailability?.1 != value.available
      else { return }
      lastAvailability = (value.supported, value.available)
      node.emit(model, "availability", [
        "isSupported": value.supported,
        "isAvailable": value.available,
      ])
    }

    private func presentIfReady() {
      guard isActive, isRequestedPresented, !didAttemptPresentation,
        scanner == nil, let window = anchorWindow
      else { return }
      emitAvailability()

      guard let usage = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String,
        !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else {
        failPresentation(
          "cameraUsageDescriptionMissing",
          "Add a non-empty NSCameraUsageDescription to the host app's Info.plist before opening the camera scanner.")
        return
      }
      let capabilities = availability()
      guard capabilities.supported else {
        failPresentation("scannerUnsupported", "This device does not support live VisionKit scanning.")
        return
      }
      guard capabilities.available else {
        failPresentation("scannerUnavailable", "The camera scanner is unavailable or restricted.")
        return
      }
      guard let presenter = topPresenter(in: window), presenter.viewIfLoaded?.window === window,
        !presenter.isBeingDismissed
      else { return }

      didAttemptPresentation = true
      let scanner = makeScanner()
      scanner.delegate = self
      scanner.modalPresentationStyle = .fullScreen
      scanner.presentationController?.delegate = self
      self.scanner = scanner
      pencilLease.acquire(model: model, window: window)
      presenter.present(scanner, animated: true) { [weak self, weak scanner] in
        guard let self, let scanner, self.scanner === scanner else { return }
        scanner.presentationController?.delegate = self
        guard self.isActive, self.isRequestedPresented, scanner.viewIfLoaded?.window === window
        else {
          self.dismissScanner(animated: false, notify: true)
          return
        }
        do {
          try scanner.startScanning()
          self.isScanning = true
          self.didEmitPresented = true
          if let requestId = self.requestId {
            self.node.emit(self.model, "presented", requestId)
          }
        } catch {
          self.node.emit(self.model, "error", [
            "code": "scannerStartFailed",
            "message": error.localizedDescription,
          ])
          self.dismissScanner(animated: true, notify: true)
        }
      }
    }

    private func makeScanner() -> DataScannerViewController {
      var types = Set<DataScannerViewController.RecognizedDataType>()
      if node.bool("recognizesText", true) { types.insert(.text()) }
      if node.bool("recognizesBarcodes", true) { types.insert(.barcode()) }
      let quality: DataScannerViewController.QualityLevel
      switch node.string("quality", "balanced") {
      case "fast": quality = .fast
      case "accurate": quality = .accurate
      default: quality = .balanced
      }
      return DataScannerViewController(
        recognizedDataTypes: types,
        qualityLevel: quality,
        recognizesMultipleItems: node.bool("recognizesMultipleItems", true),
        isHighFrameRateTrackingEnabled: node.bool("highFrameRateTrackingEnabled", true),
        isPinchToZoomEnabled: node.bool("pinchToZoomEnabled", true),
        isGuidanceEnabled: node.bool("guidanceEnabled", true),
        isHighlightingEnabled: node.bool("highlightingEnabled", true))
    }

    private func topPresenter(in window: UIWindow) -> UIViewController? {
      var presenter = window.rootViewController
      while let presented = presenter?.presentedViewController {
        presenter = presented
      }
      if let navigation = presenter as? UINavigationController {
        presenter = navigation.visibleViewController ?? navigation
      } else if let tabs = presenter as? UITabBarController {
        presenter = tabs.selectedViewController ?? tabs
      }
      return presenter
    }

    private func failPresentation(_ code: String, _ message: String) {
      didAttemptPresentation = true
      node.emit(model, "error", ["code": code, "message": message])
    }

    private func dismissScanner(animated: Bool, notify: Bool) {
      guard let scanner else {
        pencilLease.release()
        return
      }
      guard !isFinishing else { return }
      isFinishing = true
      if isScanning {
        scanner.stopScanning()
        isScanning = false
      }
      if scanner.presentingViewController != nil {
        scanner.dismiss(animated: animated) { [weak self, weak scanner] in
          guard let self, let scanner else { return }
          self.finish(scanner, notify: notify)
        }
      } else {
        finish(scanner, notify: notify)
      }
    }

    private func finish(_ controller: DataScannerViewController, notify: Bool) {
      guard scanner === controller else { return }
      if isScanning {
        controller.stopScanning()
        isScanning = false
      }
      controller.delegate = nil
      controller.presentationController?.delegate = nil
      scanner = nil
      isFinishing = false
      pencilLease.release()
      let finishedRequestId = requestId
      requestId = nil
      if notify, didEmitPresented, let finishedRequestId {
        node.emit(model, "dismissed", finishedRequestId)
      }
      didEmitPresented = false
      // Keep a dismissed sheet from reopening while Dart still echoes true.
      didAttemptPresentation = isRequestedPresented
    }

    func deactivate() {
      guard isActive else { return }
      isActive = false
      isRequestedPresented = false
      dismissScanner(animated: false, notify: false)
    }

    func dataScanner(
      _ dataScanner: DataScannerViewController,
      didAdd addedItems: [RecognizedItem],
      allItems: [RecognizedItem]
    ) {
      guard dataScanner === scanner else { return }
      node.emit(model, "added", addedItems.map(recognizedItemPayload))
    }

    func dataScanner(
      _ dataScanner: DataScannerViewController,
      didUpdate updatedItems: [RecognizedItem],
      allItems: [RecognizedItem]
    ) {
      guard dataScanner === scanner else { return }
      node.emit(model, "updated", updatedItems.map(recognizedItemPayload))
    }

    func dataScanner(
      _ dataScanner: DataScannerViewController,
      didRemove removedItems: [RecognizedItem],
      allItems: [RecognizedItem]
    ) {
      guard dataScanner === scanner else { return }
      node.emit(model, "removed", removedItems.map(recognizedItemPayload))
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
      guard dataScanner === scanner else { return }
      node.emit(model, "tapped", recognizedItemPayload(item))
    }

    func dataScanner(
      _ dataScanner: DataScannerViewController,
      becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
    ) {
      guard dataScanner === scanner else { return }
      node.emit(model, "error", [
        "code": "scannerBecameUnavailable",
        "message": String(describing: error),
      ])
      dismissScanner(animated: true, notify: true)
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
      guard let scanner, presentationController.presentedViewController === scanner else { return }
      if isScanning {
        scanner.stopScanning()
        isScanning = false
      }
      finish(scanner, notify: true)
    }

    private func recognizedItemPayload(_ item: RecognizedItem) -> [String: Any] {
      var result: [String: Any] = [
        "id": item.id.uuidString,
        "bounds": boundsPayload(item.bounds),
      ]
      switch item {
      case .text(let text):
        result["type"] = "text"
        result["text"] = text.transcript
      case .barcode(let barcode):
        result["type"] = "barcode"
        if let payload = barcode.payloadStringValue { result["barcodePayload"] = payload }
      @unknown default:
        result["type"] = "unknown"
      }
      return result
    }

    private func boundsPayload(_ bounds: RecognizedItem.Bounds) -> [String: Any] {
      func point(_ value: CGPoint) -> [String: Double] {
        ["x": Double(value.x), "y": Double(value.y)]
      }
      return [
        "topLeft": point(bounds.topLeft),
        "topRight": point(bounds.topRight),
        "bottomRight": point(bounds.bottomRight),
        "bottomLeft": point(bounds.bottomLeft),
      ]
    }
  }
}

private final class BloomVisionAnchorView: UIView {
  var windowChanged: ((UIWindow?) -> Void)?

  override func didMoveToWindow() {
    super.didMoveToWindow()
    windowChanged?(window)
  }
}

@available(iOS 16.0, *)
@MainActor
private struct BloomImageAnalysisView: UIViewRepresentable {
  let node: BloomTreeNode
  let model: BloomPropsModel

  func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

  func makeUIView(context: Context) -> UIImageView {
    let view = UIImageView(frame: .zero)
    view.backgroundColor = .secondarySystemBackground
    view.contentMode = .scaleAspectFit
    view.isUserInteractionEnabled = true
    context.coordinator.attach(to: view)
    context.coordinator.update(node: node, model: model, view: view)
    return view
  }

  func updateUIView(_ view: UIImageView, context: Context) {
    context.coordinator.update(node: node, model: model, view: view)
  }

  static func dismantleUIView(_ view: UIImageView, coordinator: Coordinator) {
    coordinator.deactivate(from: view)
  }

  @MainActor
  final class Coordinator: NSObject, ImageAnalysisInteractionDelegate {
    var node: BloomTreeNode
    var model: BloomPropsModel
    private weak var imageView: UIImageView?
    private var interaction: ImageAnalysisInteraction?
    private var analysisTask: Task<Void, Never>?
    private var activeRequestKey: String?
    private var generation = 0
    private let analyzer = ImageAnalyzer()

    init(node: BloomTreeNode, model: BloomPropsModel) {
      self.node = node
      self.model = model
    }

    func attach(to view: UIImageView) {
      imageView = view
      let interaction = ImageAnalysisInteraction(self)
      view.addInteraction(interaction)
      self.interaction = interaction
    }

    func update(node: BloomTreeNode, model: BloomPropsModel, view: UIImageView) {
      self.node = node
      self.model = model
      configureInteraction()
      let rawURL = node.string("url")
      let analysisTypeNames = (node.props["analysisTypes"] as? [String] ?? []).sorted()
      let requestKey = rawURL + "|" + analysisTypeNames.joined(separator: ",")
      guard requestKey != activeRequestKey else { return }
      activeRequestKey = requestKey
      generation += 1
      let currentGeneration = generation
      analysisTask?.cancel()
      analysisTask = nil
      interaction?.analysis = nil
      view.image = nil

      guard ImageAnalyzer.isSupported else {
        emitError("imageAnalysisUnsupported", "This device does not support VisionKit image analysis.")
        return
      }
      guard let url = localImageURL(rawURL) else {
        emitError("invalidImageURL", "Image analysis requires an absolute local file URL.")
        return
      }
      guard let image = UIImage(contentsOfFile: url.path) else {
        emitError("imageDecodeFailed", "The local image could not be decoded.")
        return
      }

      view.image = image
      let analysisTypes = requestedAnalysisTypes()
      let configuration = ImageAnalyzer.Configuration(analysisTypes)
      analysisTask = Task { @MainActor [weak self, weak view] in
        do {
          let analysis = try await self?.analyzer.analyze(image, configuration: configuration)
          guard let self, let view, self.imageView === view, !Task.isCancelled,
            self.generation == currentGeneration, let analysis
          else { return }
          self.interaction?.analysis = analysis
          self.node.emit(self.model, "ready", [
            "transcript": analysis.transcript,
            "hasText": analysis.hasResults(for: .text),
            "hasMachineReadableCode": analysis.hasResults(for: .machineReadableCode),
            "hasVisualLookUp": analysis.hasResults(for: .visualLookUp),
          ])
        } catch {
          guard !Task.isCancelled, let self, self.generation == currentGeneration else { return }
          self.emitError("imageAnalysisFailed", error.localizedDescription)
        }
      }
    }

    private func configureInteraction() {
      guard let interaction else { return }
      var preferred: ImageAnalysisInteraction.InteractionTypes = []
      for name in node.props["interactionTypes"] as? [String] ?? [] {
        switch name {
        case "automatic": preferred.insert(.automatic)
        case "automaticTextOnly": preferred.insert(.automaticTextOnly)
        case "textSelection": preferred.insert(.textSelection)
        case "dataDetectors": preferred.insert(.dataDetectors)
        case "imageSubject": preferred.insert(.imageSubject)
        case "visualLookUp": preferred.insert(.visualLookUp)
        default: break
        }
      }
      interaction.preferredInteractionTypes = preferred
    }

    private func requestedAnalysisTypes() -> ImageAnalyzer.AnalysisTypes {
      var types: ImageAnalyzer.AnalysisTypes = []
      for name in node.props["analysisTypes"] as? [String] ?? [] {
        switch name {
        case "text": types.insert(.text)
        case "machineReadableCode": types.insert(.machineReadableCode)
        case "visualLookUp": types.insert(.visualLookUp)
        default: break
        }
      }
      return types
    }

    private func localImageURL(_ raw: String) -> URL? {
      guard let url = URL(string: raw), url.isFileURL,
        url.host == nil || url.host?.isEmpty == true,
        url.path.hasPrefix("/"), FileManager.default.fileExists(atPath: url.path)
      else { return nil }
      return url
    }

    private func emitError(_ code: String, _ message: String) {
      node.emit(model, "error", ["code": code, "message": message])
    }

    func interaction(_ interaction: ImageAnalysisInteraction, shouldBeginAt point: CGPoint,
      for interactionType: ImageAnalysisInteraction.InteractionTypes) -> Bool
    { true }

    @available(iOS 17.0, *)
    func textSelectionDidChange(_ interaction: ImageAnalysisInteraction) {
      node.emit(model, "textSelection", interaction.selectedText)
    }

    func deactivate(from view: UIImageView) {
      generation += 1
      analysisTask?.cancel()
      analysisTask = nil
      if let interaction { view.removeInteraction(interaction) }
      interaction?.analysis = nil
      interaction?.delegate = nil
      interaction = nil
      imageView = nil
    }
  }
}
