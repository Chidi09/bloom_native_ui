import ActivityKit
import SwiftUI
import WidgetKit

enum BloomWidgetTemplateConfiguration {
    // Replace with an App Group enabled on both Runner and the widget target.
    static let appGroupIdentifier = "group.com.example.bloom"
    static let snapshotKind = "com.example.bloom.snapshot"
}

private struct BloomSnapshotEntry: TimelineEntry {
    let date: Date
    let title: String
    let detail: String
    let content: [String: Any]?
    let deepLink: URL?
}

private struct BloomSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> BloomSnapshotEntry {
        BloomSnapshotEntry(
            date: .now, title: "Bloom", detail: "Your latest update", content: nil, deepLink: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (BloomSnapshotEntry) -> Void) {
        completion(readEntry())
    }

    func getTimeline(
        in context: Context, completion: @escaping (Timeline<BloomSnapshotEntry>) -> Void
    ) {
        completion(Timeline(entries: [readEntry()], policy: .never))
    }

    private func readEntry() -> BloomSnapshotEntry {
        let defaults = UserDefaults(suiteName: BloomWidgetTemplateConfiguration.appGroupIdentifier)
        let data = defaults?.data(
            forKey: BloomNativeWidgetSnapshotStore.key(
                for: BloomWidgetTemplateConfiguration.snapshotKind))
        let snapshot =
            data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        let deepLink = (snapshot["deepLink"] as? String).flatMap(URL.init(string:))
            .flatMap { $0.scheme?.lowercased() == "file" ? nil : $0 }
        return BloomSnapshotEntry(
            date: .now,
            title: snapshot["title"] as? String ?? "Bloom",
            detail: snapshot["detail"] as? String ?? "No update yet",
            content: snapshot["content"] as? [String: Any],
            deepLink: deepLink
        )
    }
}

private struct BloomSnapshotView: View {
    let entry: BloomSnapshotEntry
    @Environment(\.widgetFamily) private var family

    @ViewBuilder
    var body: some View {
        if #available(iOS 17.0, *), !isAccessoryFamily {
            layout.widgetURL(entry.deepLink).containerBackground(.fill.tertiary, for: .widget)
        } else {
            layout.widgetURL(entry.deepLink)
        }
    }

    private var isAccessoryFamily: Bool {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: true
        default: false
        }
    }

    @ViewBuilder
    private var layout: some View {
        if let content = entry.content {
            BloomNativeWidgetContentRenderer.render(content).padding()
        } else {
            switch family {
            case .accessoryInline:
                Text(entry.title).lineLimit(1)
            case .accessoryCircular:
                Image(systemName: "sparkles").font(.title2)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).font(.headline).lineLimit(1)
                    Text(entry.detail).font(.caption).lineLimit(2)
                }
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.title).font(.headline).lineLimit(1)
                    Text(entry.detail).font(.caption).lineLimit(2)
                }
                .padding()
            }
        }
    }
}

private struct BloomSnapshotWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: BloomWidgetTemplateConfiguration.snapshotKind,
            provider: BloomSnapshotProvider()
        ) { entry in
            BloomSnapshotView(entry: entry)
        }
        .configurationDisplayName("Bloom Snapshot")
        .description("Shows the latest snapshot shared by the Bloom app.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .systemExtraLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
        ])
    }
}

@available(iOS 16.1, *)
private struct BloomLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BloomNativeActivityAttributes.self) { context in
            if let content = payloadContent(context.state.payload) {
                BloomNativeWidgetContentRenderer.render(content).padding()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(context.attributes.identifier).font(.headline)
                    Text(payloadText(context.state.payload)).font(.caption).lineLimit(2)
                }
                .padding()
            }
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.identifier).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let content = payloadContent(context.state.payload) {
                        BloomNativeWidgetContentRenderer.render(content)
                    } else {
                        Text(payloadText(context.state.payload)).lineLimit(2)
                    }
                }
            } compactLeading: {
                Image(systemName: "sparkles")
            } compactTrailing: {
                Text(context.attributes.identifier.prefix(1))
            } minimal: {
                Image(systemName: "sparkles")
            }
            .keylineTint(.blue)
        }
    }

    private func payloadText(_ data: Data) -> String {
        guard let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else { return "Activity update" }
        return dictionary["detail"] as? String ?? dictionary["title"] as? String
            ?? "Activity update"
    }

    private func payloadContent(_ data: Data) -> [String: Any]? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else { return nil }
        return dictionary["content"] as? [String: Any]
    }
}

@available(iOS 18.0, *)
private struct BloomControlProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        UserDefaults(suiteName: BloomWidgetTemplateConfiguration.appGroupIdentifier)?
            .bool(forKey: "com.example.bloom.control.enabled") ?? false
    }
}

@available(iOS 18.0, *)
private struct BloomFeatureControl: ControlWidget {
    static let kind = "com.example.bloom.feature-control"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: BloomControlProvider()) { value in
            ControlWidgetToggle(
                "Bloom Feature",
                isOn: value,
                action: BloomSetValueIntent(),
                valueLabel: { isOn in
                    Label(
                        isOn ? "On" : "Off", systemImage: isOn ? "checkmark.circle.fill" : "circle")
                }
            )
        }
        .displayName("Bloom Feature")
        .description("Turns the sample Bloom feature on or off.")
    }
}

@main
struct BloomWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        BloomSnapshotWidget()
        if #available(iOS 16.1, *) {
            BloomLiveActivityWidget()
        }
        if #available(iOS 18.0, *) {
            BloomFeatureControl()
        }
    }
}
