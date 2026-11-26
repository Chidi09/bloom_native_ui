import AppIntents
import SwiftUI

// Include in the main application target. The system invokes this Swift code
// without starting Dart; use an App Group for state shared with Bloom.
#if compiler(>=6.2)
    @available(iOS 26.0, *)
    struct BloomSummarySnippet: SnippetIntent {
        static var title: LocalizedStringResource = "Bloom Summary"
        static var isDiscoverable = false

        @MainActor
        func perform() async throws -> some IntentResult & ShowsSnippetView {
            let data = UserDefaults(suiteName: "group.com.example.bloom")?
                .data(forKey: "dev.bloom.native_ui.widget.com.example.bloom.snapshot")
            let snapshot =
                data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
                ?? [:]
            return .result(
                view: VStack(alignment: .leading, spacing: 8) {
                    Label(snapshot["title"] as? String ?? "Bloom", systemImage: "sparkles")
                        .font(.headline)
                    Text(snapshot["detail"] as? String ?? "No update yet")
                }.padding())
        }
    }

    @available(iOS 26.0, *)
    struct BloomShowSummaryIntent: AppIntent {
        static var title: LocalizedStringResource = "Show Bloom Summary"

        func perform() async throws -> some IntentResult & ShowsSnippetIntent {
            .result(snippetIntent: BloomSummarySnippet())
        }
    }
#endif
