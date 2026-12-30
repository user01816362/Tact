import Foundation

struct GitHubRepository: Sendable {
    let id = UUID()
    enum Feed: String, CaseIterable {
        case branches, commits, issues, pulls, releases, runs

        var title: String {
            switch self {
            case .branches: "Branches"
            case .commits: "Commits"
            case .issues: "Issues and pull requests"
            case .pulls: "Pull requests"
            case .releases: "Releases"
            case .runs: "Workflow runs"
            }
        }
    }

    let name: String
    private let token: String

    func containsCredential(_ text: String) -> Bool { !token.isEmpty && text.contains(token) }

    let merging: Bool
    let fileUpdates: Bool
    let publishing: Bool
    let dispatchEnabled: Bool
    let branchCreation: Bool

    init?(name: String, token: String, publishing: Bool = false, dispatchEnabled: Bool = false, branchCreation: Bool = false, fileUpdates: Bool = false, merging: Bool = false) {
        self.merging = merging
        self.fileUpdates = fileUpdates
        self.branchCreation = branchCreation
        self.dispatchEnabled = dispatchEnabled
        guard !(publishing || dispatchEnabled || branchCreation || fileUpdates || merging) || !token.isEmpty else { return nil }
        self.publishing = publishing
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.wholeMatch(of: #/[A-Za-z0-9][A-Za-z0-9-]{0,38}\/[A-Za-z0-9_.-]{1,100}/#) != nil,
              !value.hasSuffix("/."), !value.hasSuffix("/.."), !token.contains(where: { $0.isNewline }) else { return nil }
        self.name = value
        self.token = token
    }

    func request(_ feed: Feed, listing: Bool = true) -> URLRequest {
        let path = feed == .runs ? "actions/runs" : feed.rawValue
        return repositoryRequest(path, listing: listing)
    }

    func repositoryRequest(_ path: String, listing: Bool) -> URLRequest {
        let url = URL(string: "https://api.github.com/repos/")!.appending(path: name + "/" + path)
        var request = URLRequest(url: listing ? url.appending(queryItems: [URLQueryItem(name: "per_page", value: "20")]) : url)
        request.setValue("Tact-iOS", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
        if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        return request
    }

    func load(_ feed: Feed) async throws -> [String] {
        let bytes = try await fetch(request(feed))
        let rows = try Self.decode(bytes, feed)
        guard token.isEmpty || !rows.contains(where: { $0.contains(token) }) else { throw Provider.Failure.incomplete }
        return rows
    }

    func fetch(_ request: URLRequest) async throws -> Data {
        guard let url = request.url, url.scheme == "https", url.host == "api.github.com",
              url.path.hasPrefix("/repos/" + name + "/") else { throw Provider.Failure.changed }
        let (stream, _) = try await NetworkClient.open(request, observe: nil)
        defer { stream.task.cancel() }
        var bytes = Data()
        for try await byte in stream {
            guard bytes.count < 4_194_304 else { throw Provider.Failure.limit }
            bytes.append(byte)
        }
        guard token.isEmpty || bytes.range(of: Data(token.utf8)) == nil else { throw Provider.Failure.incomplete }
        return bytes
    }

    static func decode(_ bytes: Data, _ feed: Feed) throws -> [String] {
        typealias Fields = [String: Any]
        let json = try JSONSerialization.jsonObject(with: bytes)
        let payload: Any? = feed == .runs ? (json as? Fields)?["workflow_runs"] : json
        guard let items = payload as? [Fields] else { throw URLError(.cannotParseResponse) }
        return items.prefix(20).map { item in
            let commit = item["commit"] as? Fields
            let values: [Any?]
            switch feed {
            case .branches: values = [item["name"], commit?["sha"]]
            case .commits: values = [item["sha"], commit?["message"]]
            case .issues, .pulls: values = [item["number"], item["title"], item["html_url"]]
            case .releases: values = [item["tag_name"], item["name"], item["html_url"]]
            case .runs: values = [item["id"], item["name"], item["status"], item["conclusion"], item["html_url"]]
            }
            let parts = values.compactMap { ($0 as? String) ?? ($0 as? NSNumber)?.stringValue }
            return String(parts.joined(separator: " · ").prefix(600))
        }
    }
}
