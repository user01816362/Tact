import Foundation

struct RunBudget: Codable, Equatable {
    var rounds = 10
    var children = 3
    var storageMiB = 0

    var roundLimit: Int { min(max(rounds, 1), 10) }
    var childLimit: Int { min(max(children, 0), 3) }

    func permitsWrite(root: URL, path: String, bytes: Int) throws -> Bool {
        guard storageMiB != 0 else { return true }
        guard (1...4096).contains(storageMiB), bytes >= 0,
              let target = WorkspacePath.resolve(path, under: root) else { return false }
        let manager = FileManager.default
        if !manager.fileExists(atPath: root.path) { return bytes <= storageMiB * 1048576 }
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        var remaining = storageMiB * 1048576 - bytes
        var pending = [root]
        while let folder = pending.popLast() {
            try Task.checkCancellation()
            for file in try manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys)) {
                let info = try file.resourceValues(forKeys: keys)
                guard info.isSymbolicLink == false else { continue }
                if info.isDirectory == true { pending.append(file); continue }
                guard info.isRegularFile == true, file.standardizedFileURL != target.standardizedFileURL else { continue }
                guard let size = info.fileSize, size <= remaining else { return false }
                remaining -= size
            }
        }
        return remaining >= 0
    }
}
