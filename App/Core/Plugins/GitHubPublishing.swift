import Foundation

struct RepositoryPublicationError: LocalizedError {
    var errorDescription: String? { String(localized: "Publication unconfirmed. Check GitHub before trying again.") }
}

extension GitHubRepository {
    func publication(_ operation: String, fields: [String: String]) throws -> URLRequest {
        guard publishing, let title = fields["title"], !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !title.contains(where: { $0.isNewline }), title.count <= 256,
              let body = fields["body"], body.utf8.count <= 32768 else { throw Provider.Failure.configuration }
        var payload: [String: Any] = ["title": title, "body": body]
        let feed: Feed
        switch operation {
        case "github_issue": feed = .issues
        case "github_draft":
            guard let head = fields["head"], let base = fields["base"], head != base,
                  [head, base].allSatisfy({ $0.wholeMatch(of: #/[a-zA-Z0-9_][a-zA-Z0-9_./-]{0,200}/#) != nil &&
                      !$0.contains("..") && !$0.hasSuffix("/") }) else { throw Provider.Failure.configuration }
            feed = .pulls
            payload["draft"] = true
            payload["head"] = head
            payload["base"] = base
        default: throw Provider.Failure.changed
        }
        var result = request(feed, listing: false)
        result.httpMethod = "POST"
        result.setValue("application/json", forHTTPHeaderField: "Content-Type")
        result.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return result
    }

    func publish(_ operation: String, fields: [String: String]) async throws -> String {
        let request = try publication(operation, fields: fields)
        try Task.checkCancellation()
        let number = try await NetworkClient.createdNumber(request)
        let path = operation == "github_issue" ? "issues" : "pull"
        return "https://github.com/\(name)/\(path)/\(number)"
    }
}

extension GitHubRepository {
    func createBranchRequest(_ branch: String, sha: String) throws -> URLRequest {
        guard branchCreation, !branch.hasPrefix("refs/"), branch.utf8.count <= 200,
              !branch.contains(".."), branch.split(separator: "/", omittingEmptySubsequences: false).allSatisfy({
                  $0.wholeMatch(of: #/[a-zA-Z0-9_][a-zA-Z0-9_.-]*/#) != nil &&
                      !$0.hasSuffix(".") && !$0.hasSuffix(".lock")
              }), sha.wholeMatch(of: #/[a-fA-F0-9]{40}/#) != nil else { throw Provider.Failure.configuration }
        var request = repositoryRequest("git/refs", listing: false)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["ref": "refs/heads/" + branch, "sha": sha])
        return request
    }

    static func confirmsBranch(_ data: Data, branch: String, sha: String) throws -> Bool {
        struct Reference: Decodable {
            struct Object: Decodable { let sha: String }
            let ref: String
            let object: Object
        }
        let result = try JSONDecoder().decode(Reference.self, from: data)
        return result.ref == "refs/heads/" + branch && result.object.sha.lowercased() == sha.lowercased()
    }
}
