import Foundation

enum WorkspaceExport {
    // The archive contains regular files under one identity only. Never follow links.
    @concurrent static func build(root: URL, includeMemory: Bool) async throws -> Data {
        let manager = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        guard try root.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false
        else { throw CocoaError(.fileReadNoPermission) }
        var entries: [(String, Data, Int)] = []
        var budget = 32 * 1024 * 1024
        // Build names from individual entries. Foundation can expand /var to /private/var.
        var pending = [(root, "")]
        while let (directory, prefix) = pending.popLast() {
            let children = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys),
                                                            options: .skipsHiddenFiles)
            for child in children {
                try Task.checkCancellation()
                let info = try child.resourceValues(forKeys: keys)
                guard info.isSymbolicLink == false else { continue }
                let name = prefix + child.lastPathComponent
                guard let file = WorkspacePath.resolve(name, under: root) else { throw CocoaError(.fileReadInvalidFileName) }
                if info.isDirectory == true {
                    pending.append((file, name + "/"))
                    continue
                }
                guard info.isRegularFile == true else { continue }
                let lower = name.lowercased()
                guard !lower.hasSuffix(".oci.tar"), !lower.hasSuffix(".img"),
                      includeMemory || lower != "memory.md" else { continue }
                guard entries.count < 512, let size = info.fileSize, size <= budget else { throw CocoaError(.fileReadTooLarge) }
                let handle = try FileHandle(forReadingFrom: file)
                defer { try? handle.close() }
                let bytes = try handle.read(upToCount: size + 1) ?? Data()
                guard bytes.count == size else { throw CocoaError(.fileReadCorruptFile) }
                budget -= bytes.count
                entries.append((name, bytes, 0o100644))
            }
        }
        guard !entries.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        return try StudioArchive.store(entries)
    }
}
