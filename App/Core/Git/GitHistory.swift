import Foundation

extension OfflineRepository {
    struct Revision {
        let tree: String
        let parents: [String]
        let message: String
    }

    func revision(_ id: String) throws -> Revision {
        guard let object = objects[id], object.kind == 1,
              let body = String(data: object.bytes, encoding: .utf8),
              let split = body.range(of: "\n\n") else { throw CocoaError(.fileReadCorruptFile) }
        let lines = body[..<split.lowerBound].split(separator: "\n")
        guard let first = lines.first, first.hasPrefix("tree ") else { throw CocoaError(.fileReadCorruptFile) }
        let parents = lines.filter { $0.hasPrefix("parent ") }.map { String($0.dropFirst(7)) }
        guard String(first.dropFirst(5)).wholeMatch(of: #/[0-9a-f]{40}/#) != nil, parents.count <= 8,
              parents.allSatisfy({ $0.wholeMatch(of: #/[0-9a-f]{40}/#) != nil }) else { throw CocoaError(.fileReadCorruptFile) }
        return Revision(tree: String(first.dropFirst(5)), parents: parents, message: String(body[split.upperBound...].dropLast()))
    }

    func ancestors(_ start: String, firstOnly: Bool = false) throws -> [String] {
        var queue = [start], seen = Set<String>(), order = [String]()
        while let id = queue.popLast() {
            guard seen.insert(id).inserted else { continue }
            order.append(id)
            let parents = try revision(id).parents
            queue.append(contentsOf: parents.prefix(firstOnly ? 1 : parents.count).reversed())
        }
        return order
    }

    func reachableObjects() throws -> Set<String> {
        var included = Set<String>()
        var remaining = 131072
        for head in heads.values {
            for id in try ancestors(head) where included.insert(id).inserted {
                _ = try files(in: revision(id).tree, collecting: &included, remaining: &remaining, skipKnown: true)
            }
        }
        return included
    }

    func snapshot(_ id: String) throws -> [String: String] {
        var found = Set<String>()
        var remaining = 8192
        return try files(in: revision(id).tree, collecting: &found, remaining: &remaining)
    }

    private func files(in tree: String, collecting found: inout Set<String>, remaining: inout Int, prefix: String = "",
                       depth: Int = 0, skipKnown: Bool = false) throws -> [String: String] {
        guard depth < 8, let object = objects[tree], object.kind == 2 else { throw CocoaError(.fileReadCorruptFile) }
        if !found.insert(tree).inserted && skipKnown { return [:] }
        var files = [String: String]()
        var rest = object.bytes[...]
        while !rest.isEmpty {
            remaining -= 1
            guard remaining >= 0, let zero = rest.firstIndex(of: 0), rest.endIndex - zero >= 21 else { throw CocoaError(.fileReadCorruptFile) }
            let entry = String(decoding: rest[..<zero], as: UTF8.self).split(separator: " ", maxSplits: 1)
            guard entry.count == 2, Self.validComponent(String(entry[1])) else { throw CocoaError(.fileReadCorruptFile) }
            let path = prefix + String(entry[1])
            let hash = rest[(zero + 1)...(zero + 20)].map { String(format: "%02x", $0) }.joined()
            rest = rest[(zero + 21)...]
            guard files.count < 8192, files[path] == nil else { throw CocoaError(.fileReadCorruptFile) }
            if entry[0] == "40000" {
                let nested = try self.files(in: hash, collecting: &found, remaining: &remaining, prefix: path + "/", depth: depth + 1, skipKnown: skipKnown)
                files.merge(nested) { old, _ in old }
            } else {
                guard entry[0] == "100644", objects[hash]?.kind == 3 else { throw CocoaError(.fileReadCorruptFile) }
                files[path] = hash
                found.insert(hash)
            }
        }
        return files
    }
}
