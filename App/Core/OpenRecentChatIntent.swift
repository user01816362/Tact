import AppIntents

struct OpenRecentChatIntent: AppIntent {
    static var title: LocalizedStringResource { "Open latest chat" }
    static var supportedModes: IntentModes { .foreground }
    @MainActor static var open: (() -> Void)?

    func perform() async throws -> some IntentResult {
        await MainActor.run { if let open = Self.open { open() } }
        return .result()
    }
}
