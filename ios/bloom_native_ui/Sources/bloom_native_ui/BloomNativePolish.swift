import SwiftUI
import UIKit

/// Cached UIKit haptic generators for zero-allocation tactile feedback on iOS.
enum BloomHaptics {
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func selection() {
        performOnMain {
            selectionGenerator.prepare()
            selectionGenerator.selectionChanged()
        }
    }

    static func impactLight() {
        performOnMain {
            lightGenerator.prepare()
            lightGenerator.impactOccurred()
        }
    }

    static func impactMedium() {
        performOnMain {
            mediumGenerator.prepare()
            mediumGenerator.impactOccurred()
        }
    }

    static func warning() {
        performOnMain {
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(.warning)
        }
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        performOnMain {
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(type)
        }
    }

    /// Plays a haptic named by `BloomNativeHaptics` in Dart. Returns false for
    /// an unknown name.
    static func play(named kind: String) -> Bool {
        switch kind {
        case "tap": impactLight()
        case "selection", "toggleOn", "toggleOff": selection()
        case "confirm": notify(.success)
        case "reject": notify(.error)
        case "longPress": impactMedium()
        default: return false
        }
        return true
    }

    private static func performOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }
}

/// Memory-budgeted decoded UIImage cache with in-flight request deduplication
/// so scrolling grids and repeated tree updates never flicker or re-fetch.
final class BloomImageCache {
    static let shared = BloomImageCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 120
        c.totalCostLimit = 50 * 1024 * 1024
        return c
    }()
    private let lock = NSLock()
    private var inFlight: [NSString: Task<UIImage?, Never>] = [:]

    private init() {}

    /// Cache key for one URL decoded at one maximum pixel size.
    private static func key(_ url: URL, _ maxPixelSize: Int?) -> NSString {
        guard let maxPixelSize else { return url.absoluteString as NSString }
        return "\(url.absoluteString)#\(maxPixelSize)" as NSString
    }

    func image(for url: URL, maxPixelSize: Int? = nil) -> UIImage? {
        cache.object(forKey: Self.key(url, maxPixelSize))
    }

    /// Loads and decodes [url]. With [maxPixelSize], ImageIO decodes a
    /// thumbnail whose longest side is at most that many pixels, so a large
    /// photo shown small never decodes at full resolution.
    func load(url: URL, maxPixelSize: Int? = nil) async -> UIImage? {
        if let cached = image(for: url, maxPixelSize: maxPixelSize) {
            return cached
        }
        let key = Self.key(url, maxPixelSize)
        let task: Task<UIImage?, Never> = lock.withLock {
            if let existing = inFlight[key] {
                return existing
            }
            let created = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
                defer {
                    self?.lock.withLock {
                        self?.inFlight.removeValue(forKey: key)
                    }
                }
                guard let (data, _) = try? await URLSession.shared.data(from: url) else {
                    return nil
                }
                let decoded: UIImage
                if let maxPixelSize, let thumbnail = Self.downsample(data, maxPixelSize: maxPixelSize) {
                    decoded = thumbnail
                } else if let raw = UIImage(data: data) {
                    if #available(iOS 15.0, *), let prepared = await raw.byPreparingForDisplay() {
                        decoded = prepared
                    } else {
                        decoded = raw
                    }
                } else {
                    return nil
                }
                let cost = Self.byteCost(of: decoded)
                self?.cache.setObject(decoded, forKey: key, cost: cost)
                return decoded
            }
            inFlight[key] = created
            return created
        }
        return await task.value
    }

    /// Decodes a thumbnail with ImageIO. `kCGImageSourceShouldCacheImmediately`
    /// decodes it here, off the main thread, and the transform option applies
    /// the image's orientation.
    private static func downsample(_ data: Data, maxPixelSize: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return nil
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            return nil
        }
        return UIImage(cgImage: thumbnail)
    }

    /// Longest decoded side for an image laid out at [width] x [height]
    /// points (either may be unknown) on a display of [scale].
    static func targetPixelSize(width: Double?, height: Double?, scale: CGFloat) -> Int {
        let points = [width, height].compactMap { $0 }.filter { $0 > 0 }.max()
            ?? Double(screenPointExtent)
        return max(1, Int((points * Double(scale)).rounded(.up)))
    }

    /// Longest side of the current screen in points; images without an
    /// explicit size are never decoded larger than this.
    private static var screenPointExtent: CGFloat {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first
        guard let bounds = scene?.screen.bounds else { return 1024 }
        return max(bounds.width, bounds.height)
    }

    private static func byteCost(of image: UIImage) -> Int {
        if let cg = image.cgImage {
            return max(1, cg.bytesPerRow * cg.height)
        }
        let scale = image.scale
        return max(1, Int(image.size.width * scale * image.size.height * scale * 4))
    }
}

private extension NSLock {
    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try body()
    }
}

/// Drop-in replacement for SwiftUI AsyncImage that renders memory-cache hits
/// synchronously in 0ms and decodes network images off the main thread.
struct BloomCachedAsyncImage<Content: View, Placeholder: View, Failure: View>: View {
    let url: URL?
    /// Longest decoded side in pixels, or nil to decode at full size.
    let maxPixelSize: Int?
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder
    @ViewBuilder let failure: () -> Failure

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loadedImage: UIImage?
    /// The source `loadedImage` and `didFail` belong to. A view whose URL or
    /// decode size changes must not keep showing the previous image.
    @State private var loadedKey: String?
    @State private var didFail = false
    @State private var appearedFromNetwork = false

    init(
        url: URL?,
        maxPixelSize: Int? = nil,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder,
        @ViewBuilder failure: @escaping () -> Failure
    ) {
        self.url = url
        self.maxPixelSize = maxPixelSize
        self.content = content
        self.placeholder = placeholder
        self.failure = failure
        if let url, let cached = BloomImageCache.shared.image(for: url, maxPixelSize: maxPixelSize) {
            _loadedImage = State(initialValue: cached)
            _loadedKey = State(initialValue: Self.key(url, maxPixelSize))
        }
    }

    private static func key(_ url: URL?, _ maxPixelSize: Int?) -> String {
        "\(url?.absoluteString ?? "")#\(maxPixelSize ?? 0)"
    }

    private var currentKey: String { Self.key(url, maxPixelSize) }

    var body: some View {
        Group {
            if let url,
               let uiImage = (loadedKey == currentKey ? loadedImage : nil)
                   ?? BloomImageCache.shared.image(for: url, maxPixelSize: maxPixelSize) {
                content(Image(uiImage: uiImage))
                    .opacity(appearedFromNetwork && !reduceMotion ? 1 : 1)
                    .transition(reduceMotion ? .identity : .opacity)
            } else if (didFail && loadedKey == currentKey) || url == nil {
                failure()
            } else {
                placeholder()
            }
        }
        .task(id: currentKey) {
            let key = currentKey
            guard let url else {
                loadedImage = nil
                loadedKey = key
                didFail = true
                return
            }
            if let cached = BloomImageCache.shared.image(for: url, maxPixelSize: maxPixelSize) {
                loadedImage = cached
                loadedKey = key
                didFail = false
                appearedFromNetwork = false
                return
            }
            loadedImage = nil
            loadedKey = key
            didFail = false
            let fetched = await BloomImageCache.shared.load(url: url, maxPixelSize: maxPixelSize)
            if Task.isCancelled { return }
            if let fetched {
                if reduceMotion {
                    loadedImage = fetched
                } else {
                    withAnimation(.easeOut(duration: 0.18)) {
                        appearedFromNetwork = true
                        loadedImage = fetched
                    }
                }
            } else {
                didFail = true
            }
        }
    }
}

/// Warms the image cache for the next few items of a lazy stack or list,
/// matching Android's prefetch of the 5 items after the last visible one.
enum BloomImagePrefetcher {
    static func prefetch(
        after index: Int, in childIds: [String], resolver: BloomNodeResolver, scale: CGFloat
    ) {
        guard index + 1 < childIds.count else { return }
        let end = min(index + 5, childIds.count - 1)
        var requests: [(URL, Int?)] = []
        func collect(_ id: String, depth: Int) {
            guard depth <= 3, requests.count < 4, let node = resolver.node(id) else { return }
            if node.type == "asyncImage", let url = URL(string: node.string("url")),
               url.scheme == "https" || url.scheme == "http" {
                requests.append((url, BloomNativeAsyncImageSizing.maxPixelSize(for: node, scale: scale)))
            }
            for childId in node.childIds { collect(childId, depth: depth + 1) }
            for slotId in node.slotIds.values { collect(slotId, depth: depth + 1) }
        }
        for i in (index + 1)...end { collect(childIds[i], depth: 0) }
        guard !requests.isEmpty else { return }
        Task.detached(priority: .utility) {
            await withTaskGroup(of: Void.self) { group in
                for (url, size) in requests {
                    group.addTask { _ = await BloomImageCache.shared.load(url: url, maxPixelSize: size) }
                }
            }
        }
    }
}

/// The decode size an `asyncImage` node uses, shared by the view and the
/// prefetcher so prefetched entries are cache hits.
enum BloomNativeAsyncImageSizing {
    static func maxPixelSize(for node: BloomTreeNode, scale: CGFloat) -> Int? {
        // A non-resizable image is laid out at its pixel size, so decoding it
        // smaller would change its layout.
        guard node.bool("resizable", true) else { return nil }
        let width = node.props["width"] == nil ? nil : node.number("width")
        let height = node.props["height"] == nil ? nil : node.number("height")
        return BloomImageCache.targetPixelSize(width: width, height: height, scale: scale)
    }
}

