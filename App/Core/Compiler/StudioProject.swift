import Foundation

struct StudioProject {
    let sources: URL
    let sdk: URL

    enum Issue: Error { case sdk, sources, compiler, package }

    func build(package: StudioPackage?, frontend: ([String]) throws -> Bool, linker: ([String]) throws -> Bool) throws -> URL {
        guard sources.startAccessingSecurityScopedResource() else { throw Issue.sources }
        defer { sources.stopAccessingSecurityScopedResource() }
        guard sdk.startAccessingSecurityScopedResource() else { throw Issue.sdk }
        defer { sdk.stopAccessingSecurityScopedResource() }

        let object = try compile(frontend: frontend)
        guard let package else { return object }
        defer { try? FileManager.default.removeItem(at: object) }
        return try package.link(object: object, sdk: sdk, linker: linker)
    }

    func compile(frontend: ([String]) throws -> Bool) throws -> URL {
        let manager = FileManager.default
        guard sdk.lastPathComponent.hasPrefix("iPhoneOS"), sdk.pathExtension == "sdk",
              manager.fileExists(atPath: sdk.appending(path: "SDKSettings.plist").path),
              manager.fileExists(atPath: sdk.appending(path: "usr/lib/swift").path) else { throw Issue.sdk }
        let files = try manager.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil,
                                                     options: .skipsHiddenFiles)
            .filter { $0.pathExtension == "swift" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard (1...32).contains(files.count) else { throw Issue.sources }

        let scratch = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try manager.createDirectory(at: scratch, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: scratch) }
        let output = scratch.appending(path: "TactProject.o")
        var arguments = ["swift-frontend", "-emit-object", "-parse-as-library",
                         "-target", "arm64-apple-ios27.0", "-module-name", "TactProject",
                         "-sdk", sdk.path, "-module-cache-path", scratch.appending(path: "Modules").path,
                         "-o", output.path]
        for (index, file) in files.enumerated() {
            try Task.checkCancellation()
            let input = scratch.appending(path: "Source\(index).swift")
            let source = try SwiftSource.read(file)
            try Data(source.utf8).write(to: input, options: [.withoutOverwriting, .completeFileProtection])
            arguments.append(input.path)
        }
        guard try frontend(arguments) else { throw Issue.compiler }
        let handle = try FileHandle(forReadingFrom: output)
        defer { try? handle.close() }
        // Little-endian 64-bit Mach-O, ARM64 CPU, MH_OBJECT.
        guard let header = try handle.read(upToCount: 16), header.count == 16,
              header.starts(with: [0xcf, 0xfa, 0xed, 0xfe, 12, 0, 0, 1]),
              header.suffix(4).elementsEqual([1, 0, 0, 0]) else { throw Issue.compiler }
        let exported = URL.temporaryDirectory.appending(path: "TactProject-\(UUID()).o")
        try manager.moveItem(at: output, to: exported)
        return exported
    }
}
