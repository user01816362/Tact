import Foundation

struct SharedSpace: Codable {
    struct Revision: Identifiable, Codable {
        var id = UUID()
        var date = Date()
        let text: String
        let source: UUID?
    }

    private(set) var revisions: [Revision] = []
    var current: Revision? { revisions.last }

    mutating func publish(_ text: String, replacing base: UUID?, source: UUID? = nil) -> Bool {
        guard current?.id == base, text != (current?.text ?? ""), text.utf8.count <= 32768 else { return false }
        revisions.append(Revision(text: text, source: source))
        revisions = Array(revisions.suffix(12))
        return true
    }
}
