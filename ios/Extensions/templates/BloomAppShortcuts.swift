import AppIntents

/// Sample App Shortcut intent. Replace this action with a real app action.
@available(iOS 16.0, *)
struct BloomOpenIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Bloom"
    static var description = IntentDescription("Opens the Bloom app.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        .result()
    }
}

@available(iOS 16.0, *)
struct BloomAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: BloomOpenIntent(),
            phrases: ["Open Bloom in \(.applicationName)"],
            shortTitle: "Open Bloom",
            systemImageName: "sparkles"
        )
    }
}
