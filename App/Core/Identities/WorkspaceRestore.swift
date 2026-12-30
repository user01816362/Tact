import Foundation

enum WorkspaceRestore {
    // Accept only Tact's exact stored ZIP format. Rebuilding verifies CRCs, offsets,
    // directory records and file modes before any files are written.
    static func entries(_ data: Data, root: URL) throws -> [(String, Data, Int)] {
        var cursor = 0
        var remaining = 32 * 1024 * 1024
        var result = [(String, Data, Int)]()
        var names = Set<String>()
        let invalid = CocoaError(.fileReadCorruptFile)
        func number(_ position: Int, _ width: Int) -> Int {
            (0..<width).reduce(0) { $0 | (Int(data[cursor + position + $1]) << ($1 * 8)) }
        }
        while data.count - cursor >= 30 && number(0, 4) == 0x04034b50 {
            try Task.checkCancellation()
            let size = number(18, 4)
            let nameLength = number(26, 2)
            let start = cursor + 30
            let end = start + nameLength
            guard result.count < 512, size <= remaining, end + size <= data.count,
                  let name = String(data: data[start..<end], encoding: .utf8),
                  !name.lowercased().hasSuffix(".img"), !name.lowercased().hasSuffix(".oci.tar"),
                  WorkspacePath.resolve(name, under: root) != nil,
                  names.insert(name.lowercased()).inserted else { throw invalid }
            result.append((name, data.subdata(in: end..<(end + size)), 0o100644))
            remaining -= size
            cursor = end + size
        }
        guard !result.isEmpty, try StudioArchive.store(result) == data else { throw invalid }
        return result
    }

    @concurrent static func restore(_ source: URL, into root: URL) async throws -> String {
        guard source.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { source.stopAccessingSecurityScopedResource() }
        let manager = FileManager.default
        let archive: Data
        if try source.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
            archive = try await WorkspaceExport.build(root: source, includeMemory: true)
        } else {
            let handle = try FileHandle(forReadingFrom: source)
            defer { try? handle.close() }
            let limit = 33 * 1024 * 1024
            guard let data = try handle.read(upToCount: limit + 1), data.count <= limit else { throw CocoaError(.fileReadTooLarge) }
            archive = data
        }
        let name = "Import-" + UUID().uuidString
        guard let destination = WorkspacePath.resolve(name, under: root) else { throw CocoaError(.fileWriteNoPermission) }
        let stage = root.appending(path: "." + name)
        let files = try entries(archive, root: stage)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        try manager.createDirectory(at: stage, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: stage) }
        for (path, bytes, _) in files {
            try Task.checkCancellation()
            guard let url = WorkspacePath.resolve(path, under: stage) else { throw CocoaError(.fileReadCorruptFile) }
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: url, options: [.withoutOverwriting, .completeFileProtection])
        }
        try Task.checkCancellation()
        try manager.moveItem(at: stage, to: destination)
        return name
    }
}
