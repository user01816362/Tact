import Foundation

struct GitHTTPS: Sendable {
    let base: URL
    let token: String

    init?(_ address: String, token: String) {
        guard let url = URL(string: address, encodingInvalidCharacters: false), url.scheme == "https",
              url.host != nil, url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.path.hasSuffix(".git"), !url.pathComponents.contains(".."), !token.contains(where: \.isNewline)
        else { return nil }
        self.base = url
        self.token = token
    }

    private func request(_ service: String, body: Data? = nil) async throws -> Data {
        let url = body == nil ? base.appending(path: "info/refs").appending(queryItems: [URLQueryItem(name: "service", value: service)])
                              : base.appending(path: service)
        var request = URLRequest(url: url)
        let mime = "application/x-" + service
        request.setValue(mime + (body == nil ? "-advertisement" : "-result"), forHTTPHeaderField: "Accept")
        request.setValue("git/2.0 (Tact)", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty {
            request.setValue("Basic " + Data(("x-access-token:" + token).utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue(mime + "-request", forHTTPHeaderField: "Content-Type")
        }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 120
        let session = URLSession(configuration: config, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 20971520 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return data
    }

    func fetch(_ name: String, into repository: OfflineRepository) async throws -> OfflineRepository {
        let service = "git-upload-pack"
        let tip = try GitWire.advertised(await request(service), branch: name, service: service)
        let want = GitWire.packet("want " + tip + "\n") + Data("0000".utf8) + GitWire.packet("done\n")
        let response = try await request(service, body: want)
        guard response.starts(with: Data("0008NAK\nPACK".utf8)) else { throw URLError(.cannotParseResponse) }
        return try await repository.fetching(Data(response.dropFirst(8)), tip: tip, name: name, source: base.absoluteString)
    }

    func push(_ repository: OfflineRepository) async throws -> String {
        let service = "git-receive-pack"
        let name = repository.branch
        guard base.absoluteString == repository.origin, let tip = repository.history.last,
              let expected = repository.heads["remote_" + name], expected != tip else { throw URLError(.badURL) }
        let remote = try GitWire.advertised(await request(service), branch: name, service: service)
        guard remote == expected else { throw OfflineRepository.BranchIssue.nonlinear }
        let update = GitWire.packet(remote + " " + tip + " refs/heads/" + name + "\0report-status\n") + Data("0000".utf8)
        let pack = try await repository.pushPack(remote: remote)
        try Task.checkCancellation()
        let result = try await request(service, body: update + pack)
        let lines = try GitWire.lines(result)
        guard lines.first == "unpack ok", lines.contains("ok refs/heads/" + name) else { throw URLError(.badServerResponse) }
        return tip
    }
}
