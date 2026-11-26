import Photos
import PhotosUI
import SwiftUI
import UIKit

/// The shared-tree renderer calls this helper for the `system.livePhoto` node.
@MainActor
func bloomNativeLivePhotoView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
    guard node.type == "system.livePhoto" else { return nil }
    return AnyView(BloomNativeLivePhotoView(node: node, model: model))
}

@MainActor
private struct BloomNativeLivePhotoView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView(frame: .zero)
        view.backgroundColor = .clear
        view.clipsToBounds = true
        view.delegate = context.coordinator
        context.coordinator.update(view, node: node, model: model)
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        context.coordinator.update(view, node: node, model: model)
    }

    static func dismantleUIView(_ view: PHLivePhotoView, coordinator: Coordinator) {
        coordinator.tearDown(view)
    }

    @MainActor
    final class Coordinator: NSObject, PHLivePhotoViewDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        private var lastPhotoURL: String?
        private var lastVideoURL: String?
        private var lastPlaybackRevision: Int?
        private var pendingPlaybackCommand: String?
        private var lastContentMode: String?
        private var requestID: PHLivePhotoRequestID = PHLivePhotoRequestIDInvalid
        private var requestGeneration = 0
        private var scopedURLs: [(URL, Bool)] = []
        private var suppressPlaybackEvents = false
        private var isActive = true
        private var isLoading = false

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func update(_ view: PHLivePhotoView, node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
            view.isMuted = node.bool("muted")
            updateContentMode(view)

            let photoRaw = node.string("photoURL")
            let videoRaw = node.string("videoURL")
            if photoRaw != lastPhotoURL || videoRaw != lastVideoURL {
                lastPhotoURL = photoRaw
                lastVideoURL = videoRaw
                lastPlaybackRevision = nil
                load(photoRaw: photoRaw, videoRaw: videoRaw, into: view)
            }

            let revision = (node.props["playbackRevision"] as? NSNumber)?.intValue ?? 0
            if revision != lastPlaybackRevision {
                lastPlaybackRevision = revision
                let command = node.string("playbackCommand", "stop")
                if view.livePhoto == nil {
                    pendingPlaybackCommand = command
                } else {
                    applyPlaybackCommand(command, to: view)
                }
            }
        }

        private func updateContentMode(_ view: PHLivePhotoView) {
            let value = node.string("contentMode", "aspectFit")
            guard value != lastContentMode else { return }
            lastContentMode = value
            view.contentMode = value == "aspectFill" ? .scaleAspectFill : .scaleAspectFit
        }

        private func load(photoRaw: String, videoRaw: String, into view: PHLivePhotoView) {
            requestGeneration += 1
            setLoading(false)
            cancelCurrentRequest()
            pendingPlaybackCommand = nil
            suppressPlaybackEvents = true
            view.stopPlayback()
            view.livePhoto = nil
            suppressPlaybackEvents = false

            guard let photoURL = validatedLocalFileURL(photoRaw),
                let videoURL = validatedLocalFileURL(videoRaw), photoURL != videoURL
            else {
                emitError(
                    "Live Photo resources must be two distinct local file URLs.",
                    code: "invalid_resource_url")
                return
            }

            let urls = [photoURL, videoURL]
            scopedURLs = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }
            guard urls.allSatisfy(isReadableFile) else {
                finishRequest()
                emitError(
                    "Live Photo resources must be two distinct, readable local files.",
                    code: "unreadable_resource")
                return
            }
            let generation = requestGeneration
            setLoading(true)

            requestID = PHLivePhoto.request(
                withResourceFileURLs: urls,
                placeholderImage: nil,
                targetSize: .zero,
                contentMode: node.string("contentMode", "aspectFit") == "aspectFill"
                    ? .aspectFill : .aspectFit
            ) { [weak self, weak view] livePhoto, info in
                DispatchQueue.main.async {
                    guard let self, self.isActive, let view,
                        generation == self.requestGeneration
                    else { return }
                    let wasCancelled = (info[PHLivePhotoInfoCancelledKey] as? NSNumber)?.boolValue
                        ?? false
                    guard !wasCancelled else { return }

                    if let livePhoto {
                        view.livePhoto = livePhoto
                        let isDegraded =
                            (info[PHLivePhotoInfoIsDegradedKey] as? NSNumber)?.boolValue ?? false
                        if !isDegraded {
                            self.setLoading(false)
                            self.finishRequest()
                            self.requestID = PHLivePhotoRequestIDInvalid
                            if let command = self.pendingPlaybackCommand {
                                self.pendingPlaybackCommand = nil
                                self.applyPlaybackCommand(command, to: view)
                            }
                        }
                    } else {
                        let error = info[PHLivePhotoInfoErrorKey] as? Error
                        self.emitError(
                            error?.localizedDescription ?? "Photos could not load this Live Photo.",
                            code: "live_photo_load_failed")
                        self.setLoading(false)
                        self.finishRequest()
                        self.requestID = PHLivePhotoRequestIDInvalid
                        self.pendingPlaybackCommand = nil
                    }
                }
            }
        }

        private func applyPlaybackCommand(_ command: String, to view: PHLivePhotoView) {
            switch command {
            case "hint": view.startPlayback(with: .hint)
            case "full": view.startPlayback(with: .full)
            case "stop": view.stopPlayback()
            default:
                emitError("Unknown Live Photo playback command.", code: "invalid_playback_command")
            }
        }

        func livePhotoView(
            _ livePhotoView: PHLivePhotoView,
            willBeginPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle
        ) {
            guard isActive, !suppressPlaybackEvents else { return }
            node.emit(model, "playback", "began")
        }

        func livePhotoView(
            _ livePhotoView: PHLivePhotoView,
            didEndPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle
        ) {
            guard isActive, !suppressPlaybackEvents else { return }
            node.emit(model, "playback", "ended")
        }

        func tearDown(_ view: PHLivePhotoView) {
            isActive = false
            requestGeneration += 1
            isLoading = false
            cancelCurrentRequest()
            suppressPlaybackEvents = true
            view.stopPlayback()
            view.livePhoto = nil
            view.delegate = nil
            suppressPlaybackEvents = false
        }

        private func cancelCurrentRequest() {
            if requestID != PHLivePhotoRequestIDInvalid {
                PHLivePhoto.cancelRequest(withRequestID: requestID)
                requestID = PHLivePhotoRequestIDInvalid
            }
            finishRequest()
        }

        private func finishRequest() {
            scopedURLs.forEach { url, didStart in
                if didStart { url.stopAccessingSecurityScopedResource() }
            }
            scopedURLs.removeAll()
        }

        private func emitError(_ message: String, code: String) {
            guard isActive else { return }
            node.emit(model, "error", ["code": code, "message": message])
        }

        private func setLoading(_ loading: Bool) {
            guard isActive, isLoading != loading else { return }
            isLoading = loading
            node.emit(model, "loading", loading)
        }

        private func isReadableFile(_ url: URL) -> Bool {
            var isDirectory = ObjCBool(false)
            return FileManager.default.fileExists(
                atPath: url.path, isDirectory: &isDirectory)
                && !isDirectory.boolValue
                && FileManager.default.isReadableFile(atPath: url.path)
        }

    }
}

private func validatedLocalFileURL(_ raw: String) -> URL? {
    guard let url = URL(string: raw), url.isFileURL,
        url.host == nil || url.host?.isEmpty == true,
        url.path.hasPrefix("/"),
        url.query == nil, url.fragment == nil
    else { return nil }
    return url
}
