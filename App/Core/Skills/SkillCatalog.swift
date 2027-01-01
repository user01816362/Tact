import Foundation

struct SkillCatalog {
    struct Listing: Identifiable, Sendable {
        let repository: String
        let commit: String
        let blob: String
        let path: String
        var id: String { repository + "/" + path }
        var name: String { String(path.split(separator: "/").dropLast().last ?? "") }
    }

    static func browse(_ repository: String) async throws -> [Listing] {
        struct Tree: Decodable {
            struct Item: Decodable { let sha: String; let path: String; let type: String; let size: Int? }
            let tree: [Item]
            let truncated: Bool
        }
        guard repository.wholeMatch(of: #/[A-Za-z0-9_-]+\/[A-Za-z0-9_-][A-Za-z0-9._-]{0,100}/#) != nil,
              repository.count <= 160 else { throw Provider.Failure.configuration }
        let base = "https://api.github.com/repos/" + repository
        var request = URLRequest(url: URL(string: base + "/commits/HEAD")!)
        request.setValue("application/vnd.github.sha", forHTTPHeaderField: "Accept")
        let hash = try await NetworkClient.management(request)
        let commit = String(decoding: hash, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard commit.wholeMatch(of: #/[0-9a-f]{40}/#) != nil else { throw Provider.Failure.incomplete }
        let url = URL(string: base + "/git/trees/" + commit + "?recursive=1")!
        let bytes = try await NetworkClient.management(URLRequest(url: url))
        let tree = try JSONDecoder().decode(Tree.self, from: bytes)
        guard !tree.truncated else { throw Provider.Failure.limit }
        return tree.tree.compactMap { row in
            guard row.type == "blob", (row.size ?? 0) <= 65536, row.path.hasSuffix("/SKILL.md"),
                  row.path.utf8.count <= 512, row.path.split(separator: "/").allSatisfy({
                      $0 != "." && $0 != ".." && $0.wholeMatch(of: #/[A-Za-z0-9._-]+/#) != nil
                  }) else { return nil }
            return Listing(repository: repository, commit: commit, blob: row.sha, path: row.path)
        }
    }

    static func fetch(_ item: Listing) async throws -> SkillDocument {
        let path = [item.repository, item.commit, item.path].joined(separator: "/")
        guard let url = URL(string: "https://raw.githubusercontent.com/" + path) else { throw Provider.Failure.configuration }
        let bytes = try await NetworkClient.management(URLRequest(url: url))
        guard let raw = String(data: bytes, encoding: .utf8), var doc = SkillDocument.parse(raw),
              doc.name == item.name else { throw Provider.Failure.incomplete }
        doc.source = item.id
        doc.revision = item.commit
        doc.sourceBlob = item.blob
        return doc
    }
}
