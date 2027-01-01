import Foundation

// Installation documents are immutable. Commit their references with the conversation
// archive before retiring replaced files. Exported profile snapshots remain self-contained.
struct SkillStorage {
    private var records: [UUID: UUID] = [:]

    private func path(_ id: UUID, root: URL) -> URL {
        root.appending(path: "SkillRecords/" + id.uuidString + ".json")
    }

    mutating func load(_ ids: [UUID], root: URL) throws -> [InstalledSkill] {
        guard ids.count <= 128 else { throw CocoaError(.fileReadCorruptFile) }
        var opened: [UUID: UUID] = [:]
        let items = try ids.map { id in
            let bytes = try Data(contentsOf: path(id, root: root))
            let item = try JSONDecoder().decode(InstalledSkill.self, from: bytes)
            guard opened[item.id] == nil else { throw CocoaError(.fileReadCorruptFile) }
            opened[item.id] = id
            return item
        }
        records = opened
        return items
    }

    mutating func commit(_ items: [InstalledSkill], changed: UUID?, root: URL,
                         writeArchive: ([UUID]) throws -> Void) throws {
        var next: [UUID: UUID] = [:]
        var created: [URL] = []
        do {
            let refs = try items.map { item in
                guard next[item.id] == nil else { throw CocoaError(.fileWriteUnknown) }
                if item.id != changed, let saved = records[item.id] {
                    next[item.id] = saved
                    return saved
                }
                let id = UUID()
                let url = path(id, root: root)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(item).write(to: url, options: [.atomic, .completeFileProtection])
                created.append(url)
                next[item.id] = id
                return id
            }
            try writeArchive(refs)
        } catch {
            for file in created { try? FileManager.default.removeItem(at: file) }
            throw error
        }
        for (item, id) in records where next[item] != id {
            try? FileManager.default.removeItem(at: path(id, root: root))
        }
        records = next
    }
}
