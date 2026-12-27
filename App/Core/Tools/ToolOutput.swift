struct ToolOutput: Sendable {
    let text: String
    let failed: Bool
    static func success(_ text: String) -> Self { Self(text: text, failed: false) }
    static func failure(_ text: String) -> Self { Self(text: text, failed: true) }
}
