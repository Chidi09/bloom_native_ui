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
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    private init() {}

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url.absoluteString as NSString)
    }

    func load(url: URL) async -> UIImage? {
        if let cached = image(for: url) {
            return cached
        }
        let task: Task<UIImage?, Never> = lock.withLock {
            if let existing = inFlight[url] {
                return existing
            }
            let created = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
                defer {
                    self?.lock.withLock {
                        self?.inFlight.removeValue(forKey: url)
                    }
                }
                guard let (data, _) = try? await URLSession.shared.data(from: url),
                    let raw = UIImage(data: data)
                else {
                    return nil
                }
                let decoded: UIImage
                if #available(iOS 15.0, *), let prepared = await raw.byPreparingForDisplay() {
                    decoded = prepared
                } else {
                    decoded = raw
                }
                let cost = Self.byteCost(of: decoded)
                self?.cache.setObject(decoded, forKey: url.absoluteString as NSString, cost: cost)
                return decoded
            }
            inFlight[url] = created
            return created
        }
        return await task.value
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
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder
    @ViewBuilder let failure: () -> Failure

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loadedImage: UIImage?
    @State private var didFail = false
    @State private var appearedFromNetwork = false

    init(
        url: URL?,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder,
        @ViewBuilder failure: @escaping () -> Failure
    ) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
        self.failure = failure
        if let url, let cached = BloomImageCache.shared.image(for: url) {
            _loadedImage = State(initialValue: cached)
        }
    }

    var body: some View {
        Group {
            if let url, let uiImage = loadedImage ?? BloomImageCache.shared.image(for: url) {
                content(Image(uiImage: uiImage))
                    .opacity(appearedFromNetwork && !reduceMotion ? 1 : 1)
                    .transition(reduceMotion ? .identity : .opacity)
            } else if didFail || url == nil {
                failure()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                didFail = true
                return
            }
            if let cached = BloomImageCache.shared.image(for: url) {
                loadedImage = cached
                didFail = false
                appearedFromNetwork = false
                return
            }
            didFail = false
            let fetched = await BloomImageCache.shared.load(url: url)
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
