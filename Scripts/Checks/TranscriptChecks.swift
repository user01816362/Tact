import Foundation

@main
enum TranscriptChecks {
    static func main() async throws {
        try await NetworkChecks.verify()
        try await AgentChecks.verify()
        try await SkillChecks.verify()
        try BotChecks.verify()
        try ProviderChecks.verify()
        try PluginChecks.verify()
        try await DeliveryChecks.verify()
        try await StreamChecks.verify()
        let input = """
        ## Title
        - [x] Review
        2. Next
        > First
        > Second

        | City | Count |
        | --- | ---: |
        | A\\|B | 2 |

        ~~~swift
        # Outside the prose parser
        """
        verifyStreaming(input)
        let blocks = ReplyBlock.parse(input)
        guard blocks.count == 6, case .heading(2, "Title") = blocks[0].content,
              case .list("checked", "Review", 0) = blocks[1].content,
              case .list("2.", "Next", 0) = blocks[2].content,
              case .quote("First\nSecond") = blocks[3].content,
              case .table(let table) = blocks[4].content, table.rows == [["A|B", "2"]],
              case .code("swift", "# Outside the prose parser") = blocks[5].content else {
            fatalError("Reply blocks or streaming fence changed")
        }
        precondition(ReplyTable(["a|b", "---|---", "a|b|c"]) == nil)
        precondition(ReplyTable(["a|b", "---|---"] + Array(repeating: "1|2", count: 101)) == nil)
        let original = Turn(prompt: "Question", model: "Test", events: ["Legacy"])
        let stored = try JSONEncoder().encode(original)
        let restored = try JSONDecoder().decode(Turn.self, from: stored)
        precondition(restored.events == ["Legacy"] && restored.steps == nil)

        var change = ToolStep(operation: "write_file", filename: "memory.md")
        change.permission = .allowed
        change.finish(.failed)
        precondition(change.title != "Memory updated")
        change.finish(.completed)
        precondition(change.title == "Memory updated")
        var delegation = ToolStep(operation: "delegate", filename: nil)
        delegation.children = [.init(title: "First", state: .completed), .init(title: "Second")]
        delegation.finish(.interrupted)
        precondition(delegation.children?.map(\.state) == [.completed, .interrupted])
        try verifyEditor()
        print("Transcript, tool history, legacy decoding and Swift file checks passed")
    }

    private static func verifyStreaming(_ input: String) {
        let stream = ReplyBlock.Stream()
        let sample = input + "\n~~~\n\nRésumé\n\n> مرحبا\n> 👩🏽‍💻\n\n---\n"
        var growing = ""
        for scalar in sample.unicodeScalars {
            growing.unicodeScalars.append(scalar)
            precondition(stream.blocks(for: growing) == ReplyBlock.parse(growing))
        }
        for text in ["a\rb", "a\r\nb", "a\r", "a\r\n", "", "# Other\nbody", "# Other\n> quote",
                     "x\n\n~~~diff\n+hi\n---\n", "x\n\n~~~diff\n+hi\n---\n~~~", input] {
            precondition(stream.blocks(for: text) == ReplyBlock.parse(text))
        }
        let patch = ["--- old", "+++ new"] + Array(repeating: "+added", count: 15) + ["-removed", ""]
        let code = patch.joined(separator: "\n")
        let folded = SourceOutline(code, diff: true, expanded: false)
        precondition(folded.truncated && folded.lines.count == 16)
        precondition(folded.additions == 15 && folded.removals == 1)
        let full = SourceOutline(code, diff: true, expanded: true)
        precondition(!full.truncated && full.lines.joined(separator: "\n") == code)
        let plain = SourceOutline(code, diff: false, expanded: false)
        precondition(plain.truncated && plain.lines == folded.lines && plain.additions == 0)
    }

    private static func verifyEditor() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "Hello.swift")
        try SwiftSource.save("first", directory: directory, name: "Hello", original: nil)
        let source = try SwiftSource.read(file)
        precondition(source == "first")
        try SwiftSource.save("second", directory: directory, name: "Hello.swift", original: source)
        do {
            try SwiftSource.save("stale", directory: directory, name: "Hello.swift", original: source)
            fatalError("Overwrote a newer edit")
        } catch SwiftSource.Issue.changed {}
        do {
            try SwiftSource.save("unsafe", directory: directory, name: "../escape", original: nil)
            fatalError("Accepted a path as a filename")
        } catch SwiftSource.Issue.filename {}
    }
}
