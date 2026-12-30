import Foundation

@main
enum StudioChecks {
    static func main() async throws {
        let directory = URL(filePath: CommandLine.arguments[1])
        precondition(ScriptRuntime.discovered("node\nunknown\npython3\nnode\n") == [.python, .node])
        precondition(ScriptRuntime.node.command("a\0b") == nil)
        precondition(ScriptRuntime.python.command(String(repeating: "X", count: 4096)) == nil)
        precondition(ScriptRuntime.python.command("print(1)") == "printf '%s' 'print(1)' | python3 -")
        var repository = OfflineRepository()
        repository.staged["notes/a.txt"] = Data("first".utf8)
        repository.staged["large.bin"] = Data(repeating: 42, count: 65536)
        try repository.commit("Initial files")
        repository.staged["notes/a.txt"] = Data("second".utf8)
        try repository.commit("Edit")
        let bundleData = try await repository.bundle()
        let pack = try repository.packData()
        let source = "https://example.invalid/test.git"
        let fixture = try Data(contentsOf: directory.appending(path: "fixture.pack"))
        let imported = try await OfflineRepository().fetching(fixture, tip: CommandLine.arguments[3], name: "main", source: source)
        precondition(imported.history.count == 3 && imported.tracked["sample.txt"] != nil)
        let tip = repository.history.last!
        let clone = try await OfflineRepository().fetching(pack, tip: tip, name: "main", source: source)
        precondition(clone.history == repository.history && clone.tracked == repository.tracked)
        precondition(clone.heads["remote_main"] == tip)
        let checkedOut = try await clone.checkout(in: directory, budget: RunBudget())
        let copied = try Data(contentsOf: directory.appending(path: checkedOut + "/notes/a.txt"))
        precondition(copied == Data("second".utf8))
        var deleted = clone
        deleted.stage("notes/a.txt", content: nil)
        try deleted.commit("Remove notes")
        precondition(deleted.tracked["notes/a.txt"] == nil && deleted.clean)
        let pushed = try await deleted.pushPack(remote: tip)
        let fetched = try await clone.fetching(pushed, tip: deleted.history.last!, name: "main", source: source)
        precondition(fetched.history == clone.history && fetched.heads["remote_main"] == deleted.history.last)
        let refs = GitWire.packet("# service=git-upload-pack\n") + Data("0000".utf8) +
            GitWire.packet(tip + " refs/heads/main\0report-status\n") + Data("0000".utf8)
        let advertised = try GitWire.advertised(refs, branch: "main", service: "git-upload-pack")
        precondition(advertised == tip)
        var bad = pack
        bad[12] ^= 1
        precondition((try? GitPack(bad)) == nil)
        try bundleData.write(to: directory.appending(path: "main.bundle"))
        try repository.select("feature", create: true)
        repository.staged["extra.txt"] = Data("feature".utf8)
        try repository.commit("Add feature")
        try repository.select("main")
        repository.staged["notes/a.txt"] = Data("third".utf8)
        try repository.commit("Update notes")
        var rebased = repository
        try rebased.select("feature")
        try rebased.integrate("main", rebase: true)
        precondition(rebased.history.count == 4 && rebased.tracked["notes/a.txt"] == repository.tracked["notes/a.txt"])
        try repository.integrate("feature", rebase: false)
        let merged = try await repository.bundle()
        try merged.write(to: directory.appending(path: "merged.bundle"))
        try repository.select("conflict", create: true)
        repository.staged["extra.txt"] = Data("conflicting".utf8)
        try repository.commit("Other edit")
        try repository.select("main")
        repository.staged["extra.txt"] = Data("new".utf8)
        try repository.commit("Local edit")
        let originalHead = repository.history.last
        for rebase in [false, true] {
            do {
                try repository.integrate("conflict", rebase: rebase)
                fatalError("Conflict accepted")
            } catch OfflineRepository.BranchIssue.conflict(_) {
                precondition(repository.history.last == originalHead)
            }
        }
        let sdk = URL(filePath: CommandLine.arguments[2])
        let folder = directory.appending(path: "Export", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let nested = folder.appending(path: "notes", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: false)
        try Data("example".utf8).write(to: nested.appending(path: "note.txt"))
        try Data("private".utf8).write(to: folder.appending(path: "memory.md"))
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "link"), withDestinationURL: folder.appending(path: "memory.md"))
        let archive = try await WorkspaceExport.build(root: folder, includeMemory: false)
        precondition(archive.range(of: Data("example".utf8)) != nil && archive.range(of: Data("private".utf8)) == nil)
        precondition(archive.range(of: Data("notes/note.txt".utf8)) != nil)
        let restored = try WorkspaceRestore.entries(archive, root: folder)
        precondition(restored.count == 1 && restored[0].0 == "notes/note.txt")
        var corrupt = archive
        corrupt[14] ^= 1
        precondition((try? WorkspaceRestore.entries(corrupt, root: folder)) == nil)
        let invalidPath = try StudioArchive.store([("../escape", Data(), 0o100644)])
        precondition((try? WorkspaceRestore.entries(invalidPath, root: folder)) == nil)
        let budget = RunBudget(rounds: 15, children: 0, storageMiB: 1)
        precondition(budget.roundLimit == 10 && budget.childLimit == 0)
        let fits = try budget.permitsWrite(root: folder, path: "notes/new", bytes: 1048576)
        precondition(!fits)
        try archive.write(to: directory.appending(path: "Export.zip"))
        let project = StudioProject(sources: directory, sdk: sdk)
        try SwiftSource.save("func value() -> Int { 42 }", directory: directory, name: "Value", original: nil)
        try SwiftSource.save("public func answer() -> Int { value() }", directory: directory, name: "Answer", original: nil)
        try SwiftSource.save("@main struct Entry { static func main() { print(answer()) } }",
                             directory: directory, name: "Entry", original: nil)
        let object = try project.compile { arguments in
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/xcrun")
            process.arguments = ["swiftc", "-frontend"] + arguments.dropFirst()
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }
        let package = StudioPackage(identifier: "org.example.fixture")
        precondition(!StudioPackage(identifier: "invalid/name").valid)
        let ipa = try package.link(object: object, sdk: sdk) { arguments in
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/xcrun")
            process.arguments = ["ld"] + arguments.dropFirst()
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }
        try FileManager.default.moveItem(at: ipa, to: directory.appending(path: "Sample.ipa"))
        try FileManager.default.removeItem(at: object)
        do {
            _ = try project.compile { arguments in
                let output = arguments[arguments.firstIndex(of: "-o")! + 1]
                try Data(repeating: 0, count: 16).write(to: URL(filePath: output))
                return true
            }
            fatalError("Accepted invalid object")
        } catch StudioProject.Issue.compiler {}
    }
}
