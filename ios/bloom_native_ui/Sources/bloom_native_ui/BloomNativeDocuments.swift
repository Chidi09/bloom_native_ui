import Flutter
import PDFKit
import PencilKit
import SwiftUI
import UIKit
import VisionKit

/// Document-focused system views backed by PDFKit, PencilKit, and VisionKit.
@MainActor
func bloomDocumentView(
    node: BloomTreeNode,
    model: BloomPropsModel,
    namespace: Namespace.ID?
) -> AnyView? {
    switch node.type {
    case "system.pdf":
        return AnyView(BloomNativePDFKitView(node: node, model: model))
    case "system.pencilCanvas":
        return AnyView(BloomNativePencilCanvasView(node: node, model: model))
    case "system.documentScanner":
        return AnyView(
            BloomNativeDocumentScannerView(node: node, model: model, namespace: namespace))
    default:
        return nil
    }
}

@MainActor
private func emitDocumentError(
    _ node: BloomTreeNode,
    _ model: BloomPropsModel,
    code: String,
    message: String
) {
    node.emit(model, "error", ["code": code, "message": message])
}

@MainActor
private struct BloomNativePDFKitView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView(frame: .zero)
        view.backgroundColor = .systemBackground
        context.coordinator.attach(to: view)
        context.coordinator.update(node: node, model: model, view: view)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        context.coordinator.update(node: node, model: model, view: view)
    }

    static func dismantleUIView(_ view: PDFView, coordinator: Coordinator) {
        coordinator.detach(from: view)
    }

    @MainActor
    final class Coordinator: NSObject {
        var node: BloomTreeNode
        var model: BloomPropsModel
        private weak var view: PDFView?
        private var pageObserver: NSObjectProtocol?
        private var scaleObserver: NSObjectProtocol?
        private var lastURL = ""
        private var lastControlledPage: Int?
        private var lastPageEventRevision = 0
        private var lastAppliedScale: Double?
        private var lastReportedPage: Int?
        private var lastConfiguration: PDFConfiguration?

        private struct PDFConfiguration: Equatable {
            let displayMode: String
            let displayDirection: String
            let displaysPageBreaks: Bool
            let minScaleFactor: Double
            let maxScaleFactor: Double
            let autoScales: Bool
        }

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func attach(to view: PDFView) {
            self.view = view
            pageObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewPageChanged, object: view, queue: .main
            ) { [weak self, weak view] _ in
                guard let self, let view else { return }
                Task { @MainActor in self.reportPage(in: view) }
            }
            scaleObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewScaleChanged, object: view, queue: .main
            ) { [weak self, weak view] _ in
                guard let self, let view else { return }
                Task { @MainActor in self.reportScale(in: view) }
            }
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, view: PDFView) {
            self.node = node
            self.model = model

            let rawURL = node.string("url")
            let documentChanged = rawURL != lastURL
            if documentChanged {
                lastURL = rawURL
                lastReportedPage = nil
                lastControlledPage = nil
                lastAppliedScale = nil
                loadDocument(rawURL, into: view)
            }
            configure(view, force: documentChanged)
            guard view.document != nil else { return }

            let requestedPage = node.props["page"] as? Int
            if documentChanged {
                let initialPage = (node.props["initialPage"] as? NSNumber)?.intValue ?? 0
                applyPage(requestedPage ?? initialPage, in: view)
                lastControlledPage = requestedPage
            } else if let requestedPage, requestedPage != lastControlledPage,
                node.acknowledged(by: model) >= lastPageEventRevision
            {
                applyPage(requestedPage, in: view)
                lastControlledPage = requestedPage
            }

            let requestedScale = (node.props["scaleFactor"] as? NSNumber)?.doubleValue
            if requestedScale != lastAppliedScale, let requestedScale {
                view.autoScales = false
                view.scaleFactor = CGFloat(requestedScale)
                lastAppliedScale = requestedScale
            } else if requestedScale == nil, lastAppliedScale != nil {
                view.autoScales = node.bool("autoScales", true)
                lastAppliedScale = nil
            }
        }

        func detach(from view: PDFView) {
            if let pageObserver { NotificationCenter.default.removeObserver(pageObserver) }
            if let scaleObserver { NotificationCenter.default.removeObserver(scaleObserver) }
            pageObserver = nil
            scaleObserver = nil
            view.document = nil
            view.delegate = nil
            self.view = nil
        }

        private func configure(_ view: PDFView, force: Bool) {
            let configuration = PDFConfiguration(
                displayMode: node.string("displayMode", "singlePageContinuous"),
                displayDirection: node.string("displayDirection", "vertical"),
                displaysPageBreaks: node.bool("displaysPageBreaks", true),
                minScaleFactor: node.number("minScaleFactor", 0.5),
                maxScaleFactor: node.number("maxScaleFactor", 4),
                autoScales: node.bool("autoScales", true))
            guard force || configuration != lastConfiguration else { return }
            switch configuration.displayMode {
            case "singlePage": view.displayMode = .singlePage
            case "twoUp": view.displayMode = .twoUp
            case "twoUpContinuous": view.displayMode = .twoUpContinuous
            default: view.displayMode = .singlePageContinuous
            }
            view.displayDirection = configuration.displayDirection == "horizontal"
                ? .horizontal : .vertical
            view.displaysPageBreaks = configuration.displaysPageBreaks
            view.minScaleFactor = CGFloat(configuration.minScaleFactor)
            view.maxScaleFactor = CGFloat(configuration.maxScaleFactor)
            if node.props["scaleFactor"] == nil {
                view.autoScales = configuration.autoScales
            }
            lastConfiguration = configuration
        }

        private func loadDocument(_ rawURL: String, into view: PDFView) {
            guard let url = URL(string: rawURL),
                url.isFileURL,
                url.host == nil || url.host?.isEmpty == true,
                url.path.hasPrefix("/"),
                FileManager.default.isReadableFile(atPath: url.path)
            else {
                view.document = nil
                emitDocumentError(
                    node, model, code: "invalid_pdf_url",
                    message: "PDFKit requires a readable absolute local file URL.")
                return
            }
            guard let document = PDFDocument(url: url), document.pageCount > 0 else {
                view.document = nil
                emitDocumentError(
                    node, model, code: "invalid_pdf",
                    message: "The local file could not be opened as a non-empty PDF.")
                return
            }
            view.document = document
            node.emit(model, "loaded", document.pageCount)
        }

        private func applyPage(_ index: Int, in view: PDFView) {
            guard let document = view.document else { return }
            guard index >= 0, index < document.pageCount,
                let page = document.page(at: index)
            else {
                emitDocumentError(
                    node, model, code: "page_out_of_range",
                    message: "Requested PDF page \(index) is outside the document.")
                return
            }
            view.go(to: page)
            reportPage(in: view)
        }

        private func reportPage(in view: PDFView) {
            guard let document = view.document, let page = view.currentPage else { return }
            let index = document.index(for: page)
            guard index != NSNotFound, index != lastReportedPage else { return }
            lastReportedPage = index
            lastPageEventRevision = node.emit(model, "page", index)
        }

        private func reportScale(in view: PDFView) {
            let value = Double(view.scaleFactor)
            guard value.isFinite, value > 0 else { return }
            node.emit(model, "scale", value)
        }
    }
}

@MainActor
private final class BloomPencilCanvas: PKCanvasView {
    var windowDidChange: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        windowDidChange?()
    }
}

@MainActor
private final class BloomDocumentWindowView: UIView {
    var windowDidChange: ((UIWindow?) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        windowDidChange?(window)
    }
}

@MainActor
private struct BloomDocumentWindowProbe: UIViewRepresentable {
    let windowDidChange: (UIWindow?) -> Void

    func makeUIView(context: Context) -> BloomDocumentWindowView {
        let view = BloomDocumentWindowView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.windowDidChange = windowDidChange
        return view
    }

    func updateUIView(_ view: BloomDocumentWindowView, context: Context) {
        view.windowDidChange = windowDidChange
    }
}

@MainActor
private struct BloomNativePencilCanvasView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> BloomPencilCanvas {
        let canvas = BloomPencilCanvas(frame: .zero)
        canvas.backgroundColor = .systemBackground
        canvas.delegate = context.coordinator
        canvas.windowDidChange = { [weak coordinator = context.coordinator] in
            guard let coordinator else { return }
            coordinator.windowDidChange()
        }
        context.coordinator.update(node: node, model: model, canvas: canvas)
        return canvas
    }

    func updateUIView(_ canvas: BloomPencilCanvas, context: Context) {
        context.coordinator.update(node: node, model: model, canvas: canvas)
    }

    static func dismantleUIView(_ canvas: BloomPencilCanvas, coordinator: Coordinator) {
        coordinator.detach(from: canvas)
    }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate, BloomNativePencilResponder {
        var node: BloomTreeNode
        var model: BloomPropsModel
        private var toolPicker: PKToolPicker?
        private var lastDrawingRevision = 0
        private var lastCommandRevision = 0
        private var lastProgrammaticDrawing: Data?
        private var lastInvalidDrawing = Data()
        private var registeredModel: BloomPropsModel?
        private weak var canvas: BloomPencilCanvas?
        private var presentationSuspensionCount = 0

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(node: BloomTreeNode, model: BloomPropsModel, canvas: BloomPencilCanvas) {
            self.node = node
            self.model = model
            register(with: model)
            self.canvas = canvas
            BloomNativePencilResponders.refresh(model: model, responder: self)
            canvas.isUserInteractionEnabled = node.bool("enabled")
            canvas.isRulerActive = node.bool("showsRuler")
            canvas.drawingPolicy = node.bool("allowsFingerDrawing", true) ? .anyInput : .pencilOnly

            if let incoming = drawingData(node.props["drawingData"]),
                node.acknowledged(by: model) >= lastDrawingRevision,
                incoming != canvas.drawing.dataRepresentation()
            {
                do {
                    let drawing = incoming.isEmpty ? PKDrawing() : try PKDrawing(data: incoming)
                    lastProgrammaticDrawing = incoming
                    lastInvalidDrawing = Data()
                    canvas.drawing = drawing
                } catch {
                    if incoming != lastInvalidDrawing {
                        lastInvalidDrawing = incoming
                        emitDocumentError(
                            node, model, code: "invalid_drawing",
                            message: "The PencilKit drawing bytes could not be decoded.")
                    }
                }
            } else if node.props["drawingData"] != nil,
                drawingData(node.props["drawingData"]) == nil
            {
                emitDocumentError(
                    node, model, code: "invalid_drawing_bytes",
                    message: "PencilKit drawing data must be a byte array.")
            }

            updateToolPicker(for: canvas)
            applyCommandIfNeeded(to: canvas)
        }

        func updateToolPicker(for canvas: BloomPencilCanvas) {
            guard node.bool("showsToolPicker", true),
                node.bool("enabled"),
                presentationSuspensionCount == 0,
                canvas.window != nil,
                !canvas.isHidden,
                UIApplication.shared.applicationState == .active
            else {
                hideToolPicker(from: canvas)
                return
            }
            let picker = toolPicker ?? PKToolPicker()
            toolPicker = picker
            picker.addObserver(canvas)
            picker.setVisible(true, forFirstResponder: canvas)
            if canvas.window != nil, !canvas.isFirstResponder {
                canvas.becomeFirstResponder()
            }
        }

        func detach(from canvas: BloomPencilCanvas) {
            if let registeredModel {
                BloomNativePencilResponders.unregister(model: registeredModel, responder: self)
                self.registeredModel = nil
            }
            hideToolPicker(from: canvas)
            canvas.windowDidChange = nil
            canvas.delegate = nil
            canvas.undoManager?.removeAllActions()
            presentationSuspensionCount = 0
            self.canvas = nil
        }

        private func register(with model: BloomPropsModel) {
            guard registeredModel !== model else { return }
            if let registeredModel {
                BloomNativePencilResponders.unregister(model: registeredModel, responder: self)
            }
            registeredModel = model
            BloomNativePencilResponders.register(model: model, responder: self)
        }

        var pencilWindow: UIWindow? { canvas?.window }

        func windowDidChange() {
            BloomNativePencilResponders.refresh(model: model, responder: self)
            if let canvas { updateToolPicker(for: canvas) }
        }

        func suspendForModalPresentation() {
            presentationSuspensionCount += 1
            guard let canvas else { return }
            hideToolPicker(from: canvas)
            if canvas.isFirstResponder {
                canvas.resignFirstResponder()
            }
        }

        func resumeAfterModalPresentation() {
            presentationSuspensionCount = max(0, presentationSuspensionCount - 1)
            guard presentationSuspensionCount == 0, let canvas else { return }
            updateToolPicker(for: canvas)
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            let data = canvasView.drawing.dataRepresentation()
            guard data != lastProgrammaticDrawing else { return }
            lastProgrammaticDrawing = nil
            lastDrawingRevision = node.emit(
                model, "drawing", FlutterStandardTypedData(bytes: data))
        }

        private func hideToolPicker(from canvas: PKCanvasView) {
            guard let toolPicker else { return }
            toolPicker.setVisible(false, forFirstResponder: canvas)
            toolPicker.removeObserver(canvas)
            self.toolPicker = nil
        }

        private func applyCommandIfNeeded(to canvas: PKCanvasView) {
            let revision = node.props["commandRevision"] as? Int ?? 0
            guard revision > lastCommandRevision else { return }
            lastCommandRevision = revision
            guard let command = node.props["command"] as? String else { return }
            switch command {
            case "undo":
                guard canvas.undoManager?.canUndo == true else {
                    emitDocumentError(
                        node, model, code: "undo_unavailable",
                        message: "There is no PencilKit drawing operation to undo.")
                    return
                }
                canvas.undoManager?.undo()
            case "redo":
                guard canvas.undoManager?.canRedo == true else {
                    emitDocumentError(
                        node, model, code: "redo_unavailable",
                        message: "There is no PencilKit drawing operation to redo.")
                    return
                }
                canvas.undoManager?.redo()
            case "clear":
                let previous = canvas.drawing
                if let undoManager = canvas.undoManager {
                    undoManager.registerUndo(withTarget: canvas) { target in
                        target.drawing = previous
                    }
                    undoManager.setActionName("Clear Drawing")
                }
                canvas.drawing = PKDrawing()
            default:
                emitDocumentError(
                    node, model, code: "unknown_drawing_command",
                    message: "Unsupported PencilKit command: \(command).")
            }
        }
    }
}

@MainActor
private struct BloomNativeDocumentScannerView: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var presentingWindow: UIWindow?
    @State private var pencilLease = BloomNativePencilPresentationLease()
    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }

    var body: some View {
        renderer.child("content")
            .background {
                BloomDocumentWindowProbe { presentingWindow = $0 }
                    .frame(width: 1, height: 1)
                    .hidden()
            }
            .sheet(isPresented: $presented, onDismiss: resumePencilPicker) {
                BloomDocumentCameraController(node: node, model: model, isPresented: $presented)
                    .ignoresSafeArea()
            }
            .onAppear {
                if node.bool("presented") { requestPresentation() }
            }
            .bloomOnChange(of: presentingWindow != nil) { available in
                if available, node.bool("presented") { requestPresentation() }
            }
            .bloomOnChange(of: node.bool("presented")) { requested in
                if requested {
                    requestPresentation()
                } else {
                    presented = false
                }
            }
    }

    private func requestPresentation() {
        guard !presented else { return }
        guard let presentingWindow else { return }
        guard #available(iOS 13.0, *) else {
            emitDocumentError(
                node, model, code: "scanner_unavailable",
                message: "VisionKit document scanning requires iOS 13 or later.")
            node.emit(model, "presented", false)
            return
        }
        guard VNDocumentCameraViewController.isSupported else {
            emitDocumentError(
                node, model, code: "scanner_unsupported",
                message: "This device does not support VisionKit document scanning.")
            node.emit(model, "presented", false)
            return
        }
        guard let usage = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription")
                as? String,
            !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            emitDocumentError(
                node, model, code: "missing_camera_usage_description",
                message: "The host app must provide NSCameraUsageDescription for document scanning.")
            node.emit(model, "presented", false)
            return
        }
        pencilLease.acquire(model: model, window: presentingWindow)
        presented = true
    }

    private func resumePencilPicker() {
        pencilLease.release()
    }
}

@MainActor
private struct BloomDocumentCameraController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIViewController(context: Context) -> UIViewController {
        guard #available(iOS 13.0, *), VNDocumentCameraViewController.isSupported else {
            return UIViewController()
        }
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finishPresentation = { isPresented = false }
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finishPresentation: (() -> Void)?

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            do {
                let folder = FileManager.default.temporaryDirectory
                    .appendingPathComponent("bloom-native-scans", isDirectory: true)
                    .appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder, withIntermediateDirectories: true)
                var files = [[String: Any]]()
                do {
                    for index in 0..<scan.pageCount {
                        guard let jpeg = scan.imageOfPage(at: index).jpegData(compressionQuality: 0.92)
                        else {
                            throw NSError(
                                domain: "BloomNativeDocumentScanner", code: 1,
                                userInfo: [NSLocalizedDescriptionKey: "A scanned page could not be encoded."])
                        }
                        let name = String(format: "page-%03d.jpg", index + 1)
                        let url = folder.appendingPathComponent(name)
                        try jpeg.write(to: url, options: .atomic)
                        files.append([
                            "path": url.path,
                            "name": name,
                            "pageIndex": index,
                            "mimeType": "image/jpeg",
                        ])
                    }
                } catch {
                    try? FileManager.default.removeItem(at: folder)
                    throw error
                }
                guard !files.isEmpty else {
                    try? FileManager.default.removeItem(at: folder)
                    throw NSError(
                        domain: "BloomNativeDocumentScanner", code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "The scan contains no pages."])
                }
                node.emit(model, "scan", files)
                closeScanner()
            } catch {
                emitDocumentError(
                    node, model, code: "scan_export_failed", message: error.localizedDescription)
                closeScanner()
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            node.emit(model, "cancel")
            closeScanner()
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            emitDocumentError(
                node, model, code: "scan_failed", message: error.localizedDescription)
            closeScanner()
        }

        private func closeScanner() {
            finishPresentation?()
            node.emit(model, "presented", false)
        }
    }
}

private func drawingData(_ value: Any?) -> Data? {
    if let typedData = value as? FlutterStandardTypedData {
        return typedData.data as Data
    }
    if let integers = value as? [Int], integers.allSatisfy({ (0...255).contains($0) }) {
        return Data(integers.map(UInt8.init))
    }
    if let numbers = value as? [NSNumber] {
        let integers = numbers.map(\.intValue)
        guard integers.allSatisfy({ (0...255).contains($0) }) else { return nil }
        return Data(integers.map(UInt8.init))
    }
    return nil
}
