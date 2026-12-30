import Foundation

extension OfflineRepository {
    @concurrent func fetching(_ pack: Data, tip: String, name: String, source: String) async throws -> Self {
        guard Self.validBranch(name), name.count <= 54, !name.lowercased().hasPrefix("remote_"), clean,
              history.isEmpty || origin == source else { throw CocoaError(.fileReadNoPermission) }
        var reader = try GitPack(pack)
        var incoming = try reader.unpack()
        incoming.selectedBranch = name
        incoming.history = [tip]
        let ids = try incoming.reachableObjects()
        guard ids.count == incoming.objects.count else { throw CocoaError(.fileReadCorruptFile) }
        let files = try incoming.snapshot(tip)
        let originalTree = try incoming.revision(tip).tree
        guard files.count <= 8192, Set(files.keys.map { $0.lowercased() }).count == files.count,
              try incoming.tree(files) == originalTree else { throw CocoaError(.fileReadCorruptFile) }
        let tracking = "remote_" + name
        if let existing = heads[tracking], try !incoming.ancestors(tip).contains(existing) {
            throw BranchIssue.nonlinear
        }
        if history.isEmpty {
            incoming.origin = source
            incoming.branches = [tracking: tip]
            try incoming.select(name)
            return incoming
        }
        guard branch != tracking else { throw BranchIssue.dirty }
        var next = self
        for object in incoming.objects.values { _ = try next.insert(object.kind, object.bytes) }
        guard next.objects.values.reduce(0, { $0 + $1.bytes.count }) <= 16777216 else { throw CocoaError(.fileWriteOutOfSpace) }
        var refs = heads
        refs[tracking] = tip
        next.branches = refs
        return next
    }

    @concurrent func pushPack(remote: String) async throws -> Data {
        guard let head = history.last, !branch.hasPrefix("remote_"), clean,
              try ancestors(head).contains(remote) else { throw BranchIssue.nonlinear }
        var selected = self
        selected.branches = nil
        return try selected.packData()
    }
}

enum GitWire {
    static func packet(_ line: String) -> Data {
        Data((String(format: "%04x", line.utf8.count + 4) + line).utf8)
    }

    static func lines(_ data: Data) throws -> [String] {
        var offset = 0, result = [String]()
        while offset < data.count {
            guard data.count - offset >= 4, result.count < 20000,
                  let size = Int(String(decoding: data[offset..<(offset + 4)], as: UTF8.self), radix: 16)
            else { throw URLError(.cannotParseResponse) }
            if size == 0 { offset += 4; continue }
            guard size >= 4, offset + size <= data.count else { throw URLError(.cannotParseResponse) }
            let text = String(decoding: data[(offset + 4)..<(offset + size)], as: UTF8.self)
            result.append(text.trimmingCharacters(in: .newlines))
            offset += size
        }
        return result
    }

    static func advertised(_ data: Data, branch: String, service: String) throws -> String {
        let refs = try lines(data)
        guard refs.first == "# service=" + service else { throw URLError(.badServerResponse) }
        for line in refs.dropFirst() {
            let ref = line.prefix { $0 != "\0" }.split(separator: " ")
            if ref.count == 2, String(ref[1]) == "refs/heads/" + branch,
               String(ref[0]).wholeMatch(of: #/[a-f0-9]{40}/#) != nil { return String(ref[0]) }
        }
        throw URLError(.resourceUnavailable)
    }
}
