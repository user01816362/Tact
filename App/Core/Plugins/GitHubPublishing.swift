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
