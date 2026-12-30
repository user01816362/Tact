import Foundation

enum ProfileSnapshot {
    struct Metadata: Codable, Sendable {
        let profile: UUID
        let name: String
    }

    static func directory(_ profile: UUID) -> URL {
        URL.applicationSupportDirectory.appending(path: "Backups/" + profile.uuidString)
    }

    static func generation(_ profile: UUID, _ id: UUID) -> URL {
        URL.applicationSupportDirectory.appending(path: "Restored/" + profile.uuidString + "/" + id.uuidString)
    }

    static func key(_ profile: UUID) -> String { "activeGeneration." + profile.uuidString }

    static func current(_ profile: UUID) -> URL? {
        guard let value = UserDefaults.standard.string(forKey: key(profile)),
              let id = UUID(uuidString: value) else { return nil }
        return generation(profile, id)
    }

    @concurrent static func copy(root: URL, documents: URL, archive: Data, destination: URL, metadata: Metadata) async throws {
        let manager = FileManager.default
        let stage = destination.deletingLastPathComponent().appending(path: "." + UUID().uuidString)
        try manager.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: stage) }
        // The original profile shares its parent with every other profile.
        for name in ["Library", "Agents", "Bots", "Attachments", "SpeechModels", "GitHistory", "Guests"] {
            try Task.checkCancellation()
            let source = name == "Library" ? documents : root.appending(path: name)
            guard manager.fileExists(atPath: source.path) else { continue }
            try copyFolder(source, to: stage.appending(path: name))
        }
        try JSONEncoder().encode(metadata).write(to: stage.appending(path: "Profile.json"), options: [.atomic, .completeFileProtection])
        try archive.write(to: stage.appending(path: "Workspace.json"), options: [.atomic, .completeFileProtection])
        try Task.checkCancellation()
        try manager.moveItem(at: stage, to: destination)
    }

    private static func copyFolder(_ source: URL, to target: URL) throws {
        let manager = FileManager.default
        var pending = [(source, target)]
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
        while let (from, to) = pending.popLast() {
            guard try from.resourceValues(forKeys: keys).isSymbolicLink == false else { throw CocoaError(.fileReadNoPermission) }
            try manager.createDirectory(at: to, withIntermediateDirectories: false)
            for item in try manager.contentsOfDirectory(at: from, includingPropertiesForKeys: Array(keys)) {
                try Task.checkCancellation()
                let info = try item.resourceValues(forKeys: keys)
                guard info.isSymbolicLink == false else { throw CocoaError(.fileReadNoPermission) }
                let file = to.appending(path: item.lastPathComponent)
                if info.isDirectory == true { pending.append((item, file)) }
                else if info.isRegularFile == true { try manager.copyItem(at: item, to: file) }
                else { throw CocoaError(.fileReadUnsupportedScheme) }
            }
        }
    }
}

extension Workspace {
    var snapshotReady: Bool {
        canPersistProfile && compacting == nil && pendingCompactions.isEmpty && running == nil && parallelReplies.isEmpty && imageProgress.isEmpty && channels.isEmpty &&
        terminals.isEmpty && pages.isEmpty && pendingReviews.isEmpty && images.values.allSatisfy(\.isEmpty) &&
        drafts.values.allSatisfy(\.isEmpty) && groupDrafts.values.allSatisfy { $0.text.isEmpty }
    }

    func snapshotData() throws -> Data {
        guard snapshotReady else { throw Provider.Failure.changed }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(data)
    }
}
