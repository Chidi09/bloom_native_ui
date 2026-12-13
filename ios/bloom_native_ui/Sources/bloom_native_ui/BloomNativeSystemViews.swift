import AVFoundation
import AVKit
import MapKit
import PhotosUI
import QuickLook
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

/// Called by BloomTreeNodeView for built-in system views. Returns nil when the
/// node is not one of this file's system view types.
@MainActor
func bloomSystemView(node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?)
    -> AnyView?
{
    switch node.type {
    case "system.webView": return AnyView(BloomSystemWebViewHost(node: node, model: model))
    case "system.map": return AnyView(BloomSystemMap(node: node, model: model))
    case "system.video": return AnyView(BloomSystemVideo(node: node, model: model))
    case "system.shareSheet":
        return AnyView(BloomSystemShare(node: node, model: model, namespace: namespace))
    case "system.documentPicker":
        return AnyView(BloomSystemDocumentPicker(node: node, model: model, namespace: namespace))
    case "system.documentExporter":
        return AnyView(BloomSystemDocumentExporter(node: node, model: model, namespace: namespace))
    case "system.photoPicker":
        return AnyView(BloomSystemPhotoPicker(node: node, model: model, namespace: namespace))
    case "system.camera":
        return AnyView(BloomSystemCamera(node: node, model: model, namespace: namespace))
    case "system.quickLook":
        return AnyView(BloomSystemQuickLook(node: node, model: model, namespace: namespace))
    default: return nil
    }
}

private func emitSystemError(
    _ node: BloomTreeNode, _ model: BloomPropsModel, _ message: String,
    code: String = "system_view_error"
) {
    node.emit(model, "error", ["code": code, "message": message])
}

private func validatedURL(_ raw: String, schemes: Set<String>) -> URL? {
    guard let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
        schemes.contains(scheme)
    else { return nil }
    if scheme == "http" || scheme == "https" { return url.host == nil ? nil : url }
    return url.isFileURL && (url.host == nil || url.host?.isEmpty == true)
        && url.path.hasPrefix("/") ? url : nil
}

private struct BloomSystemWebViewHost: View {
    let node: BloomTreeNode
    let model: BloomPropsModel

    @ViewBuilder var body: some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                BloomSwiftUIWebView(node: node, model: model)
            } else {
                BloomSystemWebView(node: node, model: model)
            }
        #else
            BloomSystemWebView(node: node, model: model)
        #endif
    }
}

#if compiler(>=6.2)
    @available(iOS 26.0, *)
    private struct BloomSwiftUIWebView: View {
        let node: BloomTreeNode
        let model: BloomPropsModel
        @State private var page = WebPage()
        @State private var loadedURL = ""
        @State private var findPresented = false
        @State private var loadTask: Task<Void, Never>?

        private var findBinding: Binding<Bool> {
            Binding(
                get: { findPresented },
                set: {
                    findPresented = $0
                    node.emit(model, "findNavigator", $0)
                }
            )
        }

        var body: some View {
            let web = WebView(page)
                .findNavigator(isPresented: findBinding)
                .webViewContentBackground(
                    node.bool("contentBackgroundHidden") ? .hidden : .automatic
                )
                .webViewMagnificationGestures(
                    node.bool("magnificationGesturesEnabled", true) ? .enabled : .disabled
                )
                .webViewLinkPreviews(
                    node.bool("linkPreviewsEnabled", true) ? .enabled : .disabled
                )

            web
                .onAppear {
                    findPresented = node.bool("findNavigatorPresented")
                    startLoadIfNeeded(force: true)
                }
                .onDisappear { loadTask?.cancel() }
                .onChange(of: node.string("url")) { _, _ in startLoadIfNeeded(force: false) }
                .onChange(of: node.bool("findNavigatorPresented")) { _, value in
                    findPresented = value
                }
                .onChange(of: page.title) { _, newTitle in
                    if !newTitle.isEmpty {
                        node.emit(model, "title", newTitle)
                    }
                }
                .onChange(of: page.url) { _, newURL in
                    if let newURL {
                        node.emit(model, "navigation", newURL.absoluteString)
                    }
                }
        }

        private func startLoadIfNeeded(force: Bool) {
            let raw = node.string("url")
            guard force || loadedURL != raw else { return }
            loadedURL = raw
            loadTask?.cancel()
            guard let url = validatedURL(raw, schemes: ["http", "https"]) else {
                emitSystemError(node, model, "Web view URL must use HTTP or HTTPS.", code: "unsafe_url")
                return
            }
            loadTask = Task { @MainActor in
                node.emit(model, "loading", true)
                do {
                    for try await _ in page.load(URLRequest(url: url)) {}
                    node.emit(model, "loading", false)
                } catch is CancellationError {
                    node.emit(model, "loading", false)
                } catch {
                    node.emit(model, "loading", false)
                    emitSystemError(node, model, error.localizedDescription, code: "web_load_failed")
                }
            }
        }
    }
#endif

private struct BloomSystemWebView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero)
        view.navigationDelegate = context.coordinator
        load(node.string("url"), into: view)
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        if context.coordinator.lastURL != node.string("url") {
            context.coordinator.lastURL = node.string("url")
            load(node.string("url"), into: view)
        }
    }
    private func load(_ raw: String, into view: WKWebView) {
        guard let url = validatedURL(raw, schemes: ["http", "https"]) else {
            emitSystemError(node, model, "Web view URL must use HTTP or HTTPS.", code: "unsafe_url")
            return
        }
        view.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var lastURL = ""
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
            self.lastURL = node.string("url")
        }
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!)
        { node.emit(model, "loading", true) }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            node.emit(model, "loading", false)
            if let url = webView.url { node.emit(model, "navigation", url.absoluteString) }
        }
        func webView(
            _ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error
        ) { failed(error) }
        func webView(
            _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) { failed(error) }
        func webView(
            _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = action.request.url, let scheme = url.scheme?.lowercased(),
                ["http", "https"].contains(scheme)
            else {
                node.emit(
                    model, "error",
                    [
                        "code": "unsafe_url",
                        "message":
                            "Navigation was blocked because only HTTP and HTTPS are supported.",
                    ])
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
        private func failed(_ error: Error) {
            node.emit(model, "loading", false)
            let value = error as NSError
            if value.code != NSURLErrorCancelled {
                node.emit(
                    model, "error",
                    ["code": "navigation_failed", "message": error.localizedDescription])
            }
        }
    }
}

private final class BloomMapAnnotation: NSObject, MKAnnotation {
    let id: String
    dynamic var coordinate: CLLocationCoordinate2D
    dynamic var title: String?
    dynamic var subtitle: String?
    init(id: String, coordinate: CLLocationCoordinate2D, title: String?, subtitle: String?) {
        self.id = id
        self.coordinate = coordinate
        self.title = title
        self.subtitle = subtitle
    }
}

private struct BloomSystemMap: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        update(map, coordinator: context.coordinator)
        return map
    }
    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        update(map, coordinator: context.coordinator)
    }
    private func update(_ map: MKMapView, coordinator: Coordinator) {
        let lat = node.number("latitude", 0)
        let lon = node.number("longitude", 0)
        guard (-90...90).contains(lat), (-180...180).contains(lon) else {
            emitSystemError(
                node, model, "Map center coordinates are outside WGS-84 bounds.",
                code: "invalid_coordinate")
            return
        }
        let span = MKCoordinateSpan(
            latitudeDelta: min(max(node.number("latitudeDelta", 0.08), 0.001), 180),
            longitudeDelta: min(max(node.number("longitudeDelta", 0.08), 0.001), 360))
        let requestedRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: lat, longitude: lon), span: span)
        if !coordinator.hasSetInitialRegion
            || !coordinator.sameRegion(coordinator.lastRequestedRegion, requestedRegion)
        {
            map.setRegion(requestedRegion, animated: coordinator.hasSetInitialRegion)
            coordinator.lastRequestedRegion = requestedRegion
            coordinator.hasSetInitialRegion = true
        }
        let entries = node.props["annotations"] as? [[String: Any]] ?? []
        let old = map.annotations.compactMap { $0 as? BloomMapAnnotation }
        let newIDs = Set(entries.compactMap { $0["id"] as? String })
        for annotation in old where !newIDs.contains(annotation.id) {
            map.removeAnnotation(annotation)
        }
        let oldByID = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
        for entry in entries {
            guard let id = entry["id"] as? String,
                let latitude = (entry["latitude"] as? NSNumber)?.doubleValue,
                let longitude = (entry["longitude"] as? NSNumber)?.doubleValue,
                (-90...90).contains(latitude), (-180...180).contains(longitude)
            else { continue }
            let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            let title = entry["title"] as? String
            let subtitle = entry["subtitle"] as? String
            if let annotation = oldByID[id] {
                annotation.coordinate = coordinate
                annotation.title = title
                annotation.subtitle = subtitle
            } else {
                map.addAnnotation(
                    BloomMapAnnotation(
                        id: id, coordinate: coordinate, title: title, subtitle: subtitle))
            }
        }
    }
    final class Coordinator: NSObject, MKMapViewDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var hasSetInitialRegion = false
        var lastRequestedRegion: MKCoordinateRegion?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func sameRegion(_ lhs: MKCoordinateRegion?, _ rhs: MKCoordinateRegion) -> Bool {
            guard let lhs else { return false }
            return lhs.center.latitude == rhs.center.latitude
                && lhs.center.longitude == rhs.center.longitude
                && lhs.span.latitudeDelta == rhs.span.latitudeDelta
                && lhs.span.longitudeDelta == rhs.span.longitudeDelta
        }
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            let region = mapView.region
            node.emit(
                model, "region",
                [
                    "latitude": region.center.latitude,
                    "longitude": region.center.longitude,
                    "latitudeDelta": region.span.latitudeDelta,
                    "longitudeDelta": region.span.longitudeDelta,
                ])
        }
        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation as? BloomMapAnnotation else { return }
            node.emit(model, "select", annotation.id)
        }
    }
}

/// Recently preloaded video assets, used on the main thread only. A preloaded
/// asset has started its connection and loaded whether it is playable, so a
/// player made from it skips that round trip. No media bytes are cached on
/// disk: AVFoundation has no shared cache for progressive HTTP video.
@MainActor
enum BloomVideoAssetPool {
    private static let limit = 8
    private static var assets: [(url: URL, asset: AVURLAsset)] = []

    /// Warms at most the first 8 URLs; an evicted asset stops loading.
    static func preload(_ rawURLs: [String]) {
        let urls = rawURLs.compactMap { validatedURL($0, schemes: ["http", "https", "file"]) }
        for url in urls.prefix(limit) where !assets.contains(where: { $0.url == url }) {
            let asset = AVURLAsset(url: url)
            assets.append((url, asset))
            if assets.count > limit { assets.removeFirst().asset.cancelLoading() }
            Task { _ = try? await asset.load(.isPlayable) }
        }
    }

    /// Hands out the preloaded asset for `url`, or a new one.
    static func take(_ url: URL) -> AVURLAsset {
        if let index = assets.firstIndex(where: { $0.url == url }) {
            return assets.remove(at: index).asset
        }
        return AVURLAsset(url: url)
    }
}

private final class BloomLoopPlayer: AVPlayer {
    var endToken: NSObjectProtocol?
    var timeObserverToken: Any?
    var failureToken: NSObjectProtocol?
    func tearDown() {
        if let endToken { NotificationCenter.default.removeObserver(endToken) }
        if let failureToken { NotificationCenter.default.removeObserver(failureToken) }
        if let timeObserverToken { removeTimeObserver(timeObserverToken) }
        endToken = nil
        failureToken = nil
        timeObserverToken = nil
        pause()
    }
    deinit { tearDown() }
}

private struct BloomSystemVideo: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.delegate = context.coordinator
        controller.showsPlaybackControls = node.bool("showControls", true)
        context.coordinator.update(controller, node: node, model: model)
        return controller
    }
    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        context.coordinator.update(controller, node: node, model: model)
    }
    static func dismantleUIViewController(
        _ controller: AVPlayerViewController, coordinator: Coordinator
    ) {
        coordinator.tearDown(controller)
    }
    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        var player: BloomLoopPlayer?
        var lastURL: String?
        var lastAutoplay: Bool?
        private var lastPlaybackState: String?
        private var reachedEnd = false
        var itemStatusObservation: NSKeyValueObservation?
        var node: BloomTreeNode?
        var model: BloomPropsModel?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func update(
            _ controller: AVPlayerViewController, node: BloomTreeNode, model: BloomPropsModel
        ) {
            self.node = node
            self.model = model
            controller.showsPlaybackControls = node.bool("showControls", true)
            controller.allowsPictureInPicturePlayback = node.bool("allowsPictureInPicture", true)
            controller.canStartPictureInPictureAutomaticallyFromInline = node.bool("automaticallyStartsPictureInPicture")
            controller.entersFullScreenWhenPlaybackBegins = node.bool("entersFullScreenWhenPlaybackBegins")
            controller.exitsFullScreenWhenPlaybackEnds = node.bool("exitsFullScreenWhenPlaybackEnds")
            controller.requiresLinearPlayback = node.bool("requiresLinearPlayback")
            let raw = node.string("url")
            if raw != lastURL {
                tearDown(controller)
                lastURL = raw
                guard let url = validatedURL(raw, schemes: ["http", "https", "file"]) else {
                    emitSystemError(
                        node, model, "Video URL must use HTTP, HTTPS, or a local file URL.",
                        code: "unsafe_url")
                    return
                }
                // SwiftUI calls make/updateUIViewController on the main thread.
                let asset = MainActor.assumeIsolated { BloomVideoAssetPool.take(url) }
                let player = BloomLoopPlayer(playerItem: AVPlayerItem(asset: asset))
                self.player = player
                controller.player = player
                player.endToken = NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main
                ) { [weak self, weak player] _ in
                    guard let self, let player, let node = self.node else { return }
                    if node.bool("loop") {
                        self.reachedEnd = true
                        player.seek(to: .zero) { [weak self, weak player] _ in
                            guard let self, let player else { return }
                            self.reachedEnd = false
                            self.lastPlaybackState = "ended"
                            player.play()
                            self.emitPlaybackState("playing")
                        }
                    } else {
                        self.emitPlaybackState("ended")
                    }
                }
                player.failureToken = NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemFailedToPlayToEndTime, object: player.currentItem,
                    queue: .main
                ) { [weak self] notification in
                    guard let self, let node = self.node, let model = self.model else { return }
                    let error =
                        notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
                    emitSystemError(
                        node, model, error?.localizedDescription ?? "Video playback failed.",
                        code: "playback_failed")
                }
                itemStatusObservation = player.currentItem?.observe(
                    \.status, options: [.initial, .new]
                ) { [weak self] item, _ in
                    guard item.status == .failed else { return }
                    DispatchQueue.main.async {
                        guard let self, let node = self.node, let model = self.model else { return }
                        emitSystemError(
                            node, model,
                            item.error?.localizedDescription ?? "Video playback failed.",
                            code: "playback_failed")
                    }
                }
            }
            guard let player else {
                lastAutoplay = node.bool("autoplay")
                return
            }
            updatePlaybackObserver(for: player)
            let autoplay = node.bool("autoplay")
            if lastAutoplay != autoplay {
                if autoplay {
                    player.play()
                    emitPlaybackState("playing")
                } else if lastAutoplay == true {
                    player.pause()
                    emitPlaybackState("paused")
                }
            }
            lastAutoplay = autoplay
        }

        func playerViewControllerWillStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            emitPictureInPicture("willStart")
        }
        func playerViewControllerDidStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            emitPictureInPicture("didStart")
        }
        func playerViewControllerWillStopPictureInPicture(_ playerViewController: AVPlayerViewController) {
            emitPictureInPicture("willStop")
        }
        func playerViewControllerDidStopPictureInPicture(_ playerViewController: AVPlayerViewController) {
            emitPictureInPicture("didStop")
        }
        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            failedToStartPictureInPictureWithError error: Error
        ) {
            emitPictureInPicture("failed")
            if let node, let model {
                emitSystemError(node, model, error.localizedDescription, code: "picture_in_picture_failed")
            }
        }
        private func emitPictureInPicture(_ state: String) {
            guard let node, let model else { return }
            node.emit(model, "pictureInPicture", state)
        }

        private func updatePlaybackObserver(for player: BloomLoopPlayer) {
            if node?.bool("observesPlayback") == true {
                guard player.timeObserverToken == nil else { return }
                player.timeObserverToken = player.addPeriodicTimeObserver(
                    forInterval: CMTime(seconds: 1, preferredTimescale: 2), queue: .main
                ) { [weak self, weak player] _ in
                    guard let self, let player else { return }
                    let state = self.reachedEnd ? "ended" : (player.rate == 0 ? "paused" : "playing")
                    self.emitPlaybackState(state)
                }
            } else if let token = player.timeObserverToken {
                player.removeTimeObserver(token)
                player.timeObserverToken = nil
                lastPlaybackState = nil
            } else if node?.bool("observesPlayback") != true {
                lastPlaybackState = nil
            }
        }

        private func emitPlaybackState(_ state: String) {
            if state == "ended" {
                reachedEnd = true
            } else if state == "playing" {
                reachedEnd = false
            } else if reachedEnd {
                return
            }
            guard node?.bool("observesPlayback") == true,
                  state != lastPlaybackState,
                  let node, let model else { return }
            lastPlaybackState = state
            node.emit(model, "playback", state)
        }

        func tearDown(_ controller: AVPlayerViewController) {
            itemStatusObservation?.invalidate()
            itemStatusObservation = nil
            player?.tearDown()
            player = nil
            controller.player = nil
            lastURL = nil
            lastAutoplay = nil
            lastPlaybackState = nil
            reachedEnd = false
        }
    }
}

private struct BloomSystemShare: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            node.emit(model, "dismiss")
        }) {
            BloomActivityController(items: shareItems(), node: node, model: model)
                .ignoresSafeArea()
        }.onAppear { setPresented(node.bool("presented")) }
            .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        guard value else {
            presented = false
            return
        }
        guard !shareItems().isEmpty else {
            emitSystemError(
                node, model,
                "Share sheet needs at least one supported text, HTTP(S), or accessible local file URL item.",
                code: "invalid_share_items")
            presented = false
            return
        }
        pencilLease.acquire(model: model)
        presented = true
    }
    private func shareItems() -> [Any] {
        let values = node.props["items"] as? [Any] ?? []
        return values.compactMap { value in
            if let text = value as? String { return text }
            if let map = value as? [String: Any], let raw = map["url"] as? String,
                let url = validatedURL(raw, schemes: ["http", "https", "file"]),
                !url.isFileURL || FileManager.default.fileExists(atPath: url.path)
            {
                return url
            }
            if let map = value as? [String: Any], let text = map["text"] as? String { return text }
            return nil
        }
    }
}

private struct BloomActivityController: UIViewControllerRepresentable {
    let items: [Any]
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIViewController(context: Context) -> UIActivityViewController {
        context.coordinator.acquireFileAccess(for: items)
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            node.emit(model, "complete", completed)
            context.coordinator.releaseFileAccess()
        }
        return controller
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
    final class Coordinator {
        private var scopedURLs: [URL] = []
        func acquireFileAccess(for items: [Any]) {
            scopedURLs = items.compactMap { $0 as? URL }.filter(\.isFileURL).filter {
                $0.startAccessingSecurityScopedResource()
            }
        }
        func releaseFileAccess() {
            scopedURLs.forEach { $0.stopAccessingSecurityScopedResource() }
            scopedURLs.removeAll()
        }
        deinit { releaseFileAccess() }
    }
}

private struct BloomSystemDocumentPicker: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomSystemDismissTracker()
    var body: some View {
        child.sheet(
            isPresented: $presented, onDismiss: {
                pencilLease.release()
                dismissTracker.emit(node: node, model: model)
            }
        ) {
            BloomDocumentController(
                node: node, model: model, isPresented: $presented, dismissTracker: dismissTracker
            ).ignoresSafeArea()
        }.onAppear { setPresented(node.bool("presented")) }
            .bloomOnChange(of: node.bool("presented")) { value in
                dismissTracker.reset()
                setPresented(value)
            }
    }
    private var child: AnyView {
        AnyView(
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        if value { pencilLease.acquire(model: model) }
        presented = value
    }
}

@MainActor
private final class BloomSystemDismissTracker: ObservableObject {
    private var emitted = false
    func reset() { emitted = false }
    func emit(node: BloomTreeNode, model: BloomPropsModel) {
        guard !emitted else { return }
        emitted = true
        node.emit(model, "dismiss")
    }
}

private struct BloomDocumentController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    let dismissTracker: BloomSystemDismissTracker
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let identifiers = (node.props["contentTypes"] as? [String] ?? ["public.data"]).compactMap {
            UTType($0)
        }
        let controller = UIDocumentPickerViewController(
            forOpeningContentTypes: identifiers.isEmpty ? [.data] : identifiers, asCopy: false)
        controller.allowsMultipleSelection = node.bool("allowsMultiple")
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.dismissTracker = dismissTracker
        context.coordinator.finishPresentation = { isPresented = false }
    }
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var dismissTracker: BloomSystemDismissTracker?
        var finishPresentation: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func documentPicker(
            _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
        ) {
            do {
                let files = try urls.map(copyPickedFile)
                node.emit(model, "pick", files)
                finishPresentation?()
            } catch {
                emitSystemError(node, model, error.localizedDescription, code: "file_copy_failed")
                finishPresentation?()
            }
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            dismissTracker?.emit(node: node, model: model)
            finishPresentation?()
        }
        private func copyPickedFile(_ source: URL) throws -> [String: Any] {
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
                "bloom-native-ui", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(
                source.pathExtension)
            try FileManager.default.copyItem(at: source, to: target)
            let type = UTType(filenameExtension: source.pathExtension)
            return [
                "path": target.path, "name": source.lastPathComponent,
                "mimeType": (type?.preferredMIMEType as Any?) ?? NSNull(),
            ]
        }
    }
}

private struct BloomSystemDocumentExporter: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var isPresented = false
    @StateObject private var dismissTracker = BloomSystemDismissTracker()
    var body: some View {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).child("content")
            .onAppear { isPresented = node.bool("presented") }
            .bloomOnChange(of: node.bool("presented")) {
                if $0 { dismissTracker.reset() }
                isPresented = $0
            }
            .sheet(
                isPresented: $isPresented,
                onDismiss: {
                    dismissTracker.emit(node: node, model: model)
                }
            ) {
                BloomDocumentExporterController(
                    node: node, model: model, isPresented: $isPresented,
                    dismissTracker: dismissTracker
                ).ignoresSafeArea()
            }
    }
}

private struct BloomDocumentExporterController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    let dismissTracker: BloomSystemDismissTracker
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let urls = (node.props["urls"] as? [String] ?? []).compactMap {
            validatedURL($0, schemes: ["file"])
        }
        let controller = UIDocumentPickerViewController(
            forExporting: urls, asCopy: node.bool("asCopy", true))
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.dismissTracker = dismissTracker
        context.coordinator.finishPresentation = { isPresented = false }
    }
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var dismissTracker: BloomSystemDismissTracker?
        var finishPresentation: (() -> Void)?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func documentPicker(
            _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
        ) {
            let exported = urls.map { url in
                ["path": url.path, "name": url.lastPathComponent] as [String: Any]
            }
            node.emit(model, "export", exported)
            finishPresentation?()
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            dismissTracker?.emit(node: node, model: model)
            finishPresentation?()
        }
    }
}

private struct BloomSystemPhotoPicker: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    @StateObject private var dismissTracker = BloomSystemDismissTracker()
    @StateObject private var lifetime = BloomPhotoPickerLifetime()
    var body: some View {
        child.sheet(
            isPresented: $presented,
            onDismiss: {
                pencilLease.release()
                dismissTracker.emit(node: node, model: model)
            }
        ) {
            BloomPHPickerController(
                node: node,
                model: model,
                isPresented: $presented,
                lifetime: lifetime
            ).ignoresSafeArea()
        }.onAppear {
            dismissTracker.reset()
            setPresented(node.bool("presented"))
        }.bloomOnChange(of: node.bool("presented")) { value in
            if value { dismissTracker.reset() }
            setPresented(value)
        }
    }
    private var child: AnyView {
        AnyView(
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        if value { pencilLease.acquire(model: model) }
        presented = value
    }
}

@MainActor
private final class BloomPhotoPickerLifetime: ObservableObject {}

private struct BloomPHPickerController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    @Binding var isPresented: Bool
    let lifetime: BloomPhotoPickerLifetime
    func makeCoordinator() -> Coordinator {
        Coordinator(node: node, model: model, lifetime: lifetime)
    }
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .any(of: [.images, .videos])
        config.selectionLimit =
            node.bool("allowsMultiple") ? max(0, node.props["selectionLimit"] as? Int ?? 0) : 1
        let controller = PHPickerViewController(configuration: config)
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        context.coordinator.finishPresentation = { isPresented = false }
    }
    static func dismantleUIViewController(
        _ controller: PHPickerViewController, coordinator: Coordinator
    ) {
        coordinator.finishPresentation = nil
    }
    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var finishPresentation: (() -> Void)?
        weak var lifetime: BloomPhotoPickerLifetime?
        private var didFinish = false
        init(node: BloomTreeNode, model: BloomPropsModel, lifetime: BloomPhotoPickerLifetime) {
            self.node = node
            self.model = model
            self.lifetime = lifetime
        }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard !didFinish else { return }
            didFinish = true
            finishPresentation?()
            finishPresentation = nil
            guard !results.isEmpty else { return }
            let group = DispatchGroup()
            let lock = NSLock()
            var files = [[String: Any]?](repeating: nil, count: results.count)
            var failure: Error?
            for (index, result) in results.enumerated() {
                guard
                    let type = result.itemProvider.registeredTypeIdentifiers.first(where: {
                        UTType($0)?.conforms(to: .image) == true
                            || UTType($0)?.conforms(to: .movie) == true
                    })
                else {
                    lock.lock()
                    failure = NSError(
                        domain: "BloomNativePhotoPicker", code: 2,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "A selected item has no supported image or video representation."
                        ])
                    lock.unlock()
                    continue
                }
                group.enter()
                result.itemProvider.loadFileRepresentation(forTypeIdentifier: type) { url, error in
                    defer { group.leave() }
                    do {
                        if let error { throw error }
                        guard let url else {
                            throw NSError(
                                domain: "BloomNativePhotoPicker", code: 1,
                                userInfo: [
                                    NSLocalizedDescriptionKey:
                                        "The selected item could not be read."
                                ])
                        }
                        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
                            "bloom-native-ui", isDirectory: true)
                        try FileManager.default.createDirectory(
                            at: folder, withIntermediateDirectories: true)
                        let target = folder.appendingPathComponent(UUID().uuidString)
                            .appendingPathExtension(url.pathExtension)
                        try FileManager.default.copyItem(at: url, to: target)
                        let mime = UTType(type)?.preferredMIMEType as Any? ?? NSNull()
                        let item =
                            ["path": target.path, "name": url.lastPathComponent, "mimeType": mime]
                            as [String: Any]
                        lock.lock()
                        files[index] = item
                        lock.unlock()
                    } catch {
                        lock.lock()
                        failure = error
                        lock.unlock()
                    }
                }
            }
            group.notify(queue: .main) {
                let orderedFiles = files.compactMap { $0 }
                guard self.lifetime != nil else {
                    for path in orderedFiles.compactMap({ $0["path"] as? String }) {
                        try? FileManager.default.removeItem(atPath: path)
                    }
                    return
                }
                if let failure {
                    for path in orderedFiles.compactMap({ $0["path"] as? String }) {
                        try? FileManager.default.removeItem(atPath: path)
                    }
                    emitSystemError(
                        self.node, self.model, failure.localizedDescription,
                        code: "photo_copy_failed")
                } else {
                    if !orderedFiles.isEmpty {
                        self.node.emit(self.model, "pick", orderedFiles)
                    } else {
                        emitSystemError(
                            self.node, self.model, "No readable photo or video was returned.",
                            code: "empty_selection")
                    }
                }
            }
        }
    }
}

private struct BloomSystemCamera: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            node.emit(model, "dismiss")
        }) {
            BloomCameraHost(node: node, model: model)
                .ignoresSafeArea()
        }.onAppear { setPresented(node.bool("presented")) }
            .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        if value { pencilLease.acquire(model: model) }
        presented = value
    }
}

private struct BloomCameraHost: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> HostController {
        let host = HostController()
        host.node = node
        host.model = model
        host.coordinator = context.coordinator
        context.coordinator.host = host
        return host
    }
    func updateUIViewController(_ controller: HostController, context: Context) {
        controller.node = node
        controller.model = model
    }
    final class HostController: UIViewController {
        var node: BloomTreeNode?
        var model: BloomPropsModel?
        weak var coordinator: Coordinator?
        var started = false
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !started else { return }
            started = true
            guard Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") is String
            else {
                fail(
                    "Host app must provide NSCameraUsageDescription.",
                    code: "missing_usage_description")
                return
            }
            let media = node?.string("media", "image") ?? "image"
            if media == "video"
                && !(Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription")
                    is String)
            {
                fail(
                    "Host app must provide NSMicrophoneUsageDescription to record video.",
                    code: "missing_usage_description")
                return
            }
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                fail("Camera is unavailable on this device.", code: "camera_unavailable")
                return
            }
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            if status == .authorized {
                requestMicrophoneIfNeeded(media: media)
            } else if status == .notDetermined {
                AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                    DispatchQueue.main.async {
                        if granted {
                            self?.requestMicrophoneIfNeeded(media: media)
                        } else {
                            self?.fail("Camera permission was denied.", code: "permission_denied")
                        }
                    }
                }
            } else {
                fail("Camera permission is denied or restricted.", code: "permission_denied")
            }
        }
        private func requestMicrophoneIfNeeded(media: String) {
            guard media == "video" else {
                presentPicker(media: media)
                return
            }
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: presentPicker(media: media)
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                    DispatchQueue.main.async {
                        if granted {
                            self?.presentPicker(media: media)
                        } else {
                            self?.fail(
                                "Microphone permission was denied.", code: "permission_denied")
                        }
                    }
                }
            default:
                fail("Microphone permission is denied or restricted.", code: "permission_denied")
            }
        }
        private func presentPicker(media: String) {
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.delegate = coordinator
            picker.mediaTypes =
                media == "video" ? [UTType.movie.identifier] : [UTType.image.identifier]
            present(picker, animated: true)
        }
        private func fail(_ message: String, code: String) {
            if let node, let model { emitSystemError(node, model, message, code: code) }
            dismiss(animated: true)
        }
    }
    final class Coordinator: NSObject, UINavigationControllerDelegate,
        UIImagePickerControllerDelegate
    {
        var node: BloomTreeNode
        var model: BloomPropsModel
        weak var host: UIViewController?
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            host?.dismiss(animated: true)
        }
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            do {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
                    "bloom-native-ui", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder, withIntermediateDirectories: true)
                let target: URL
                let mime: String
                if let source = info[.mediaURL] as? URL {
                    let name =
                        UUID().uuidString + "."
                        + (source.pathExtension.isEmpty ? "mov" : source.pathExtension)
                    target = folder.appendingPathComponent(name)
                    try FileManager.default.copyItem(at: source, to: target)
                    mime =
                        UTType(filenameExtension: source.pathExtension)?.preferredMIMEType
                        ?? "video/quicktime"
                } else if let image = info[.originalImage] as? UIImage,
                    let data = image.jpegData(compressionQuality: 0.92)
                {
                    target = folder.appendingPathComponent(UUID().uuidString + ".jpg")
                    try data.write(to: target, options: .atomic)
                    mime = "image/jpeg"
                } else {
                    throw NSError(
                        domain: "BloomNativeCamera", code: 1,
                        userInfo: [
                            NSLocalizedDescriptionKey: "Camera did not return a readable capture."
                        ])
                }
                node.emit(
                    model, "capture",
                    ["path": target.path, "name": target.lastPathComponent, "mimeType": mime])
                host?.dismiss(animated: true)
            } catch {
                emitSystemError(node, model, error.localizedDescription, code: "capture_failed")
                host?.dismiss(animated: true)
            }
        }
    }
}

private struct BloomSystemQuickLook: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    let namespace: Namespace.ID?
    @State private var presented = false
    @State private var pencilLease = BloomNativePencilPresentationLease()
    var body: some View {
        child.sheet(isPresented: $presented, onDismiss: {
            pencilLease.release()
            node.emit(model, "dismiss")
        }) {
            BloomQuickLookController(node: node, model: model)
                .ignoresSafeArea()
        }.onAppear { setPresented(node.bool("presented")) }
            .bloomOnChange(of: node.bool("presented")) { setPresented($0) }
    }
    private var child: AnyView {
        AnyView(
            BloomTreeSlotView(parent: node, slot: "content", model: model, namespace: namespace))
    }
    private func setPresented(_ value: Bool) {
        if value { pencilLease.acquire(model: model) }
        presented = value
    }
}

private struct BloomQuickLookController: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel
    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }
    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        if context.coordinator.url == nil {
            emitSystemError(
                node, model, "Quick Look requires an accessible local file URL.",
                code: "invalid_url")
        }
        return controller
    }
    func updateUIViewController(_ controller: QLPreviewController, context: Context) {
        context.coordinator.node = node
        context.coordinator.model = model
        controller.reloadData()
    }
    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var url: URL? { validatedURL(node.string("url"), schemes: ["file"]) }
        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { url == nil ? 0 : 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int)
            -> QLPreviewItem
        { url! as NSURL }
    }
}
