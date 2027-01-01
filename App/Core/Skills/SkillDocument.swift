import Foundation

struct SkillDocument: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    let name: String
    let summary: String
    let body: String
    var source: String?
    var revision: String?
    var sourceBlob: String?

    func matchesSource(commit: String, blob: String) -> Bool {
        if let sourceBlob { return sourceBlob == blob }
        return revision == commit
    }
    var installed = Date()

    var valid: Bool {
        (1...64).contains(name.utf8.count) && name.wholeMatch(of: #/[a-z0-9]+(?:-[a-z0-9]+)*/#) != nil &&
        (1...1024).contains(summary.utf8.count) && !summary.contains(where: \.isNewline) &&
        (1...32768).contains(body.utf8.count) && !body.contains("\0") &&
        !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // Only read top-level scalar metadata. No YAML tags, includes or executable resources.
    static func parse(_ text: String) -> Self? {
        guard text.utf8.count <= 65536, !text.contains("\0") else { return nil }
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard lines.first == "---", let end = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) else { return nil }
        var fields: [String: String] = [:]
        var folded = false
        for line in lines[1..<end] {
            if line.first?.isWhitespace == true {
                if folded { fields["description", default: ""] += " " + line.trimmingCharacters(in: .whitespaces) }
                continue
            }
            folded = false
            let pair = line.split(separator: ":", maxSplits: 1)
            guard pair.count == 2, ["name", "description"].contains(String(pair[0])) else { continue }
            let key = String(pair[0])
            guard fields[key] == nil else { return nil }
            var value = pair[1].trimmingCharacters(in: .whitespaces)
            folded = key == "description" && [">", "|", ">-", "|-"].contains(value)
            if folded { value = "" }
            if value.count >= 2, let first = value.first, (first == "\"" || first == "'"), value.last == first {
                value = String(value.dropFirst().dropLast())
            }
            fields[key] = value
        }
        let doc = Self(name: fields["name"] ?? "", summary: (fields["description"] ?? "").trimmingCharacters(in: .whitespaces),
                       body: lines.dropFirst(end + 1).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
        return doc.valid ? doc : nil
    }

    static func command(_ prompt: String) -> String? {
        let parts = prompt.split(maxSplits: 2, whereSeparator: \.isWhitespace)
        guard parts.first == "/skill" else { return nil }
        return parts.count > 1 ? String(parts[1]) : ""
    }
}

struct InstalledSkill: Identifiable, Codable {
    var id = UUID()
    let owner: UUID
    var enabled = true
    var current: SkillDocument
    var history: [SkillDocument] = []

    mutating func replace(with document: SkillDocument) {
        guard document.valid, document.name == current.name, document.id != current.id else { return }
        history.removeAll { $0.id == document.id }
        history.insert(current, at: 0)
        history = Array(history.prefix(5))
        current = document
    }
}
