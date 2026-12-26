import Foundation

extension Provider {
    private struct ModelList: Decodable {
        struct Entry: Decodable { let id: String }
        let data: [Entry]
    }

    func models(token: String) async throws -> [String] {
        guard let url, url.path.hasSuffix("/chat/completions"), !token.isEmpty else { throw Failure.configuration }
        let root = url.deletingLastPathComponent().deletingLastPathComponent()
        var request = URLRequest(url: root.appending(path: "models"))
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (body, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure.http(status) }
        let ids = try JSONDecoder().decode(ModelList.self, from: body).data.map(\.id)
        return Set(ids.filter { !$0.isEmpty }).sorted()
    }
}
