import Foundation

enum WorkspaceChecks {
    static func verify() throws {
        let reserved = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let mapped = BrowserStoreID.resolve(reserved)
        precondition(mapped != reserved && mapped == BrowserStoreID.resolve(BrowserStoreID.originalProfile))
        precondition(mapped.uuid.6 >> 4 == 4)
        let bot = UUID()
        precondition(BrowserStoreID.resolve(bot) == bot && mapped != bot)

        let manager = FileManager.default
        let base = manager.temporaryDirectory.appending(path: UUID().uuidString)
        let root = base.appending(path: "Owner")
        let outside = base.appending(path: "Other")
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: base) }
        try manager.createDirectory(at: outside, withIntermediateDirectories: true)
        try manager.createSymbolicLink(at: root.appending(path: "Alias"), withDestinationURL: outside)
        try manager.createDirectory(at: root.appending(path: "Docs"), withIntermediateDirectories: false)
        let listing = try WorkspacePath.listing(root)
        precondition(listing == "Docs/")
        precondition(WorkspacePath.resolve("Docs/Plan.md", under: root)?.lastPathComponent == "Plan.md")
        for path in ["", "/absolute", "a//b", "../memory.md", "a/../b", "./b", "a/b/c/d/e/f/g/h/i", "Alias/private"] {
            precondition(WorkspacePath.resolve(path, under: root) == nil)
        }
        print("Stable browser IDs and workspace path isolation passed")
    }
}
