import Foundation

enum SkillChecks {
    static func verify() throws {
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
        var buffer = CompletionBuffer()
        let first = try buffer.consume(Data(#"{"choices":[{"delta":{"reasoning_content":"private"}}]}"#.utf8))
        precondition(first.isEmpty && buffer.reasoningActive)
        let last = try buffer.consume(Data(#"{"choices":[{"delta":{"content":"visible"},"finish_reason":"stop"}]}"#.utf8))
        let result = try buffer.finish(done: true)
        precondition(!buffer.reasoningActive && last == "visible" && result.content == last)
    }
}
