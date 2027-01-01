import Foundation

enum SkillChecks {
    static func verify() async throws {
        let text = """
        ---
        name: release-notes
        description: >
          Draft release
          notes
        ---
        Summarize the supplied changes.
        """
        guard let doc = SkillDocument.parse(text) else { fatalError("Missing skill") }
        precondition(doc.summary == "Draft release notes")
        precondition(SkillDocument.parse(text.replacingOccurrences(of: "release-notes", with: "../outside")) == nil)
        precondition(SkillDocument.parse(text.replacingOccurrences(of: "description:", with: "name: duplicate\ndescription:")) == nil)
        precondition(SkillDocument.parse(text + String(repeating: "x", count: 32769)) == nil)
        precondition(SkillDocument.command("/skill release-notes use this") == doc.name)
        precondition(SkillDocument.command("Explain /skill release-notes") == nil)
        var item = InstalledSkill(owner: UUID(), current: doc)
        let edit = SkillDocument(name: doc.name, summary: doc.summary, body: "Updated")
        item.replace(with: edit)
        precondition(item.history == [doc])
        item.replace(with: doc)
        precondition(item.current == doc && item.history == [edit])
        for index in 1...8 {
            item.replace(with: SkillDocument(name: doc.name, summary: doc.summary, body: String(index)))
        }
        precondition(item.history.count == 5)
        let restored = try JSONDecoder().decode(InstalledSkill.self, from: JSONEncoder().encode(item))
        precondition(restored.owner == item.owner && restored.history == item.history)
        try verifyStorage(item)
        var sourced = doc
        sourced.revision = "commit"
        precondition(sourced.matchesSource(commit: "commit", blob: "file"))
        sourced.sourceBlob = "file"
        precondition(sourced.matchesSource(commit: "unrelated", blob: "file"))
        precondition(!sourced.matchesSource(commit: "changed", blob: "other"))
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(text.utf8).write(to: file)
        let imported = try await SkillDocument.readFile(file)
        precondition(imported.body == doc.body)
        try Data(repeating: 32, count: 65537).write(to: file)
        let oversized = try? await SkillDocument.readFile(file)
        precondition(oversized == nil)
        var buffer = CompletionBuffer()
        let first = try buffer.consume(Data(#"{"choices":[{"delta":{"reasoning_content":"private"}}]}"#.utf8))
        precondition(first.isEmpty && buffer.reasoningActive)
        let last = try buffer.consume(Data(#"{"choices":[{"delta":{"content":"visible"},"finish_reason":"stop"}]}"#.utf8))
        let result = try buffer.finish(done: true)
        precondition(!buffer.reasoningActive && last == "visible" && result.content == last)
    }

    private static func verifyStorage(_ item: InstalledSkill) throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        var store = SkillStorage()
        var ids = [UUID]()
        try store.commit([item], changed: nil, root: root) { ids = $0 }
        precondition(ids.count == 1)
        try store.commit([item], changed: nil, root: root) { precondition($0 == ids) }
        var changed = item
        changed.enabled.toggle()
        enum Test: Error { case blocked }
        do {
            try store.commit([changed], changed: item.id, root: root) { _ in throw Test.blocked }
            fatalError("Expected interrupted commit")
        } catch Test.blocked {}
        let original = try store.load(ids, root: root)
        precondition(original.first?.enabled == item.enabled)
        try store.commit([changed], changed: item.id, root: root) { ids = $0 }
        let saved = try store.load(ids, root: root)
        precondition(saved.first?.enabled == changed.enabled && saved.first?.history == item.history)
        try store.commit([], changed: item.id, root: root) { precondition($0.isEmpty) }
        precondition((try? store.load(ids, root: root)) == nil)
    }
}
