import Foundation

enum WorkspaceExport {
    // The archive contains regular files under one identity only. Never follow links.
    @concurrent static func build(root: URL, includeMemory: Bool) async throws -> Data {
        let manager = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        guard try root.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
              let files = manager.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                             options: [.skipsHiddenFiles]) else { throw CocoaError(.fileReadNoPermission) }
        var entries: [(String, Data, Int)] = []
        var budget = 32 * 1024 * 1024
        let depth = root.pathComponents.count
        while let file = files.nextObject() as? URL {
            try Task.checkCancellation()
            let info = try file.resourceValues(forKeys: keys)
            if info.isSymbolicLink == true { files.skipDescendants(); continue }
            guard info.isRegularFile == true else { continue }
            let name = file.pathComponents.dropFirst(depth).joined(separator: "/")
            let lower = name.lowercased()
            guard !lower.hasSuffix(".oci.tar"), !lower.hasSuffix(".img"),
                  includeMemory || lower != "memory.md" else { continue }
            guard WorkspacePath.resolve(name, under: root)?.path == file.path else { throw CocoaError(.fileReadInvalidFileName) }
            guard entries.count < 512, let size = info.fileSize, size <= budget else { throw CocoaError(.fileReadTooLarge) }
            let handle = try FileHandle(forReadingFrom: file)
            defer { try? handle.close() }
            let bytes = try handle.read(upToCount: size + 1) ?? Data()
            guard bytes.count == size else { throw CocoaError(.fileReadCorruptFile) }
            budget -= bytes.count
            entries.append((name, bytes, 0o100644))
        }
        guard !entries.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        return try StudioArchive.store(entries)
    }
}
