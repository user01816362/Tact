import CryptoKit
import Foundation

struct OfflineRepository: Codable, Sendable {
    struct Object: Codable, Sendable {
        let kind: Int
        let bytes: Data
    }

    private(set) var objects: [String: Object] = [:]
    var history: [String] = []
    var tracked: [String: String] = [:]
    var branches: [String: String]?
    var origin: String?
    var selectedBranch: String?
    var branch: String { selectedBranch ?? "main" }
    var heads: [String: String] {
        var refs = branches ?? [:]
        refs[branch] = history.last
        return refs
    }
    var removed: Set<String>?
    var clean: Bool { staged.isEmpty && removed?.isEmpty != false }

    mutating func stage(_ path: String, content: Data?) {
        staged[path] = content
        var deletions = removed ?? []
        if content == nil { deletions.insert(path) } else { deletions.remove(path) }
        removed = deletions
    }

    var staged: [String: Data] = [:]

    mutating func insert(_ kind: Int, _ bytes: Data) throws -> String {
        guard (1...3).contains(kind) else { throw CocoaError(.fileReadCorruptFile) }
        let name = ["", "commit", "tree", "blob"][kind]
        // SHA-1 identifies objects in Git's traditional storage format.
        let digest = Insecure.SHA1.hash(data: Data("\(name) \(bytes.count)\0".utf8) + bytes)
        let id = digest.map { String(format: "%02x", $0) }.joined()
        if let existing = objects[id], existing.bytes != bytes || existing.kind != kind {
            throw CocoaError(.fileReadCorruptFile)
        }
        objects[id] = Object(kind: kind, bytes: bytes)
        return id
    }

    static func validComponent(_ name: String) -> Bool {
        name.wholeMatch(of: #/\.?[A-Za-z0-9_-][A-Za-z0-9_.-]{0,94}/#) != nil &&
        name.lowercased() != ".git" && !name.hasSuffix(".")
    }

    mutating func tree(_ files: [String: String]) throws -> String {
        var children = [String: [String: String]]()
        var entries = [String: String]()
        for (path, hash) in files {
            let parts = path.split(separator: "/", maxSplits: 1).map(String.init)
            guard let first = parts.first, Self.validComponent(first)
            else { throw CocoaError(.fileReadInvalidFileName) }
            if parts.count == 1 { entries[first] = hash }
            else { children[first, default: [:]][parts[1]] = hash }
        }
        for (name, files) in children {
            guard entries[name] == nil else { throw CocoaError(.fileReadInvalidFileName) }
            entries[name + "/"] = try tree(files)
        }
        var data = Data()
        for name in entries.keys.sorted() {
            let directory = name.hasSuffix("/")
            data.append(Data(((directory ? "40000 " + String(name.dropLast()) : "100644 " + name) + "\0").utf8))
            guard let hash = entries[name], hash.utf8.count == 40 else { throw CocoaError(.fileReadCorruptFile) }
            var part = hash[...]
            while !part.isEmpty {
                guard let byte = UInt8(part.prefix(2), radix: 16) else { throw CocoaError(.fileReadCorruptFile) }
                data.append(byte)
                part = part.dropFirst(2)
            }
        }
        return try insert(2, data)
    }

    mutating func commit(_ message: String) throws {
        guard !clean, (1...512).contains(message.utf8.count), !message.contains("\0") else { throw CocoaError(.fileReadCorruptFile) }
        var next = self
        for path in removed ?? [] { next.tracked[path] = nil }
        for (path, bytes) in staged {
            guard path.split(separator: "/").count <= 8, bytes.count <= 1048576 else { throw CocoaError(.fileReadTooLarge) }
            let id = try next.insert(3, bytes)
            next.tracked[path] = id
        }
        guard next.tracked != tracked else { throw CocoaError(.fileWriteFileExists) }
        try next.record(message)
        next.staged = [:]
        next.removed = nil
        self = next
    }

    mutating func record(_ message: String, merging: String? = nil) throws {
        let root = try tree(tracked)
        let parent = [history.last, merging].compactMap { $0 }.map { "parent " + $0 + "\n" }.joined()
        let author = "Tact <local@tact.invalid> \(Int(Date().timeIntervalSince1970)) +0000"
        let body = "tree \(root)\n" + parent + "author \(author)\ncommitter \(author)\n\n\(message)\n"
        let id = try insert(1, Data(body.utf8))
        history.append(id)
        guard objects.values.reduce(0, { $0 + $1.bytes.count }) <= 16777216 else { throw CocoaError(.fileWriteOutOfSpace) }
    }
}
