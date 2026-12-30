import Foundation

extension OfflineRepository {
    // A checkout always creates a new folder. Existing agent files and memory
    // never become implicit inputs to a commit or targets of a checkout.
    @concurrent func checkout(in root: URL, budget: RunBudget) async throws -> String {
        guard clean, let head = history.last, tracked == (try snapshot(head)) else { throw BranchIssue.dirty }
        let manager = FileManager.default
        let name = "Checkout-" + UUID().uuidString
        guard let target = WorkspacePath.resolve(name, under: root) else { throw CocoaError(.fileWriteNoPermission) }
        var total = 0
        for (path, id) in tracked {
            let parts = path.split(separator: "/", omittingEmptySubsequences: false)
            guard (1...8).contains(parts.count), parts.allSatisfy({ Self.validComponent(String($0)) }),
                  let blob = objects[id], blob.kind == 3, blob.bytes.count <= 16777216 - total
            else { throw CocoaError(.fileReadCorruptFile) }
            total += blob.bytes.count
        }
        guard try budget.permitsWrite(root: root, path: name, bytes: total) else { throw CocoaError(.fileWriteOutOfSpace) }
        let stage = root.appending(path: "." + name)
        try manager.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: stage) }
        for (path, id) in tracked {
            try Task.checkCancellation()
            guard let blob = objects[id] else { throw CocoaError(.fileReadCorruptFile) }
            let file = stage.appending(path: path)
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try blob.bytes.write(to: file, options: [.withoutOverwriting, .completeFileProtection])
        }
        try Task.checkCancellation()
        try manager.moveItem(at: stage, to: target)
        return name
    }
}
