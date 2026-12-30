import AppIntents

struct OpenActivityIntent: AppIntent {
    static var title: LocalizedStringResource { "Open activity" }
    static var supportedModes: IntentModes { .foreground }
    @MainActor static var open: (() -> Void)?

    func perform() async throws -> some IntentResult {
        try await MainActor.run {
            guard let open = Self.open else { throw ActivityUnavailable() }
            open()
        }
        return .result()
    }

    private struct ActivityUnavailable: Error {}
}
