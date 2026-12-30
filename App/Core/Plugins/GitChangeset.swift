import Foundation

struct GitChangeset: Sendable {
    let branch: String
    let parent: String
    let tree: String
    var files: [String: String] = [:]

    static func validSHA(_ value: String) -> Bool { value.wholeMatch(of: #/[a-f0-9]{40}/#) != nil }

    static func validPath(_ value: String) -> Bool {
        value.utf8.count <= 256 && !value.contains("..") &&
        value.split(separator: "/", omittingEmptySubsequences: false).allSatisfy {
            $0.wholeMatch(of: #/[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,95}/#) != nil && !$0.hasSuffix(".lock") && !$0.hasSuffix(".")
        }
    }

    mutating func stage(_ path: String, text: String) throws {
        guard Self.validPath(path), files.count < 16 || files[path] != nil,
              text.utf8.count <= 65536, !text.contains("\0"),
              !files.keys.contains(where: { $0.hasPrefix(path + "/") || path.hasPrefix($0 + "/") })
        else { throw Provider.Failure.configuration }
        files[path] = text
    }
}

extension GitHubRepository {
    func fetchBranch(_ branch: String) async throws -> GitChangeset {
        guard fileUpdates, GitChangeset.validPath(branch), !branch.hasPrefix("refs/") else { throw Provider.Failure.configuration }
        struct Head: Decodable {
            struct Commit: Decodable {
                struct Object: Decodable { let sha: String }
                let sha: String
                struct Details: Decodable { let tree: Object }
                let commit: Details
            }
            let name: String
            let commit: Commit
        }
        let bytes = try await fetch(repositoryRequest("branches/" + branch, listing: false))
        let head = try JSONDecoder().decode(Head.self, from: bytes)
        guard head.name == branch, GitChangeset.validSHA(head.commit.sha),
              GitChangeset.validSHA(head.commit.commit.tree.sha) else { throw Provider.Failure.incomplete }
        return GitChangeset(branch: branch, parent: head.commit.sha, tree: head.commit.commit.tree.sha)
    }

    private func createObject(_ path: String, payload: [String: Any]) async throws -> String {
        struct Object: Decodable { let sha: String }
        var request = repositoryRequest("git/" + path, listing: false)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        try Task.checkCancellation()
        let bytes = try await NetworkClient.createdData(request)
        let sha = try JSONDecoder().decode(Object.self, from: bytes).sha
        guard GitChangeset.validSHA(sha) else { throw Provider.Failure.incomplete }
        return sha
    }

    func push(_ staged: GitChangeset, message: String) async throws -> String {
        guard fileUpdates, !staged.files.isEmpty, staged.files.count <= 16,
              (1...256).contains(message.utf8.count), !containsCredential(message),
              staged.files.allSatisfy({ GitChangeset.validPath($0.key) && !containsCredential($0.value) && !containsCredential($0.key) })
        else { throw Provider.Failure.configuration }
        let head = try await fetchBranch(staged.branch)
        guard head.parent == staged.parent, head.tree == staged.tree else { throw Provider.Failure.changed }
        let files = staged.files.map { ["path": $0.key, "mode": "100644", "type": "blob", "content": $0.value] }
        let tree = try await createObject("trees", payload: ["base_tree": head.tree, "tree": files])
        let commit = try await createObject("commits", payload: ["message": message, "tree": tree, "parents": [head.parent]])
        var request = repositoryRequest("git/refs/heads/" + staged.branch, listing: false)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["sha": commit, "force": false])
        try Task.checkCancellation()
        do {
            let result = try await NetworkClient.createdData(request, status: 200)
            guard try Self.confirmsBranch(result, branch: staged.branch, sha: commit) else { throw RepositoryPublicationError() }
            return commit
        } catch { throw RepositoryPublicationError() }
    }
}
