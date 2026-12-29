import Foundation

struct StorageInventory: Sendable {
    var total: Int64 = 0
    var memory: Int64 = 0
    var images: Int64 = 0

    @concurrent static func scan(_ paths: [URL]) async throws -> [URL: StorageInventory] {
        var results = [URL: StorageInventory]()
        for path in paths {
            try Task.checkCancellation()
            var usage = StorageInventory()
            let manager = FileManager.default
            var folder: ObjCBool = false
            if manager.fileExists(atPath: path.path, isDirectory: &folder) {
                if folder.boolValue {
                    let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
                    guard let items = manager.enumerator(at: path, includingPropertiesForKeys: keys) else { continue }
                    while let file = items.nextObject() as? URL {
                        try Task.checkCancellation()
                        guard let info = try? file.resourceValues(forKeys: Set(keys)),
                              info.isRegularFile == true, info.isSymbolicLink != true else { continue }
                        let bytes = Int64(info.fileSize ?? 0)
                        usage.total += bytes
                        let name = file.lastPathComponent.lowercased()
                        if name == "memory.md" && file.deletingLastPathComponent().path == path.path {
                            usage.memory += bytes
                        } else if name.hasSuffix(".oci.tar") || name.hasSuffix(".img") {
                            usage.images += bytes
                        }
                    }
                } else {
                    usage.total = Int64((try? path.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                }
            }
            results[path] = usage
        }
        return results
    }
}
