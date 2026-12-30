import AppIntents

struct OpenReviewIntent: AppIntent {
    static var title: LocalizedStringResource { "Review approvals" }
    static var supportedModes: IntentModes { .foreground }
    @MainActor static var open: (() -> Void)?

    func perform() async throws -> some IntentResult {
        await MainActor.run { if let open = Self.open { open() } }
        return .result()
    }
}
