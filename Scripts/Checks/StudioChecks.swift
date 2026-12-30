import Foundation

@main
enum StudioChecks {
    static func main() async throws {
        let directory = URL(filePath: CommandLine.arguments[1])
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
