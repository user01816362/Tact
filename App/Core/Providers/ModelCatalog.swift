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
        let body = try await NetworkClient.data(request, kind: .read)
        let ids = try JSONDecoder().decode(ModelList.self, from: body).data.map(\.id)
        return Set(ids.filter { !$0.isEmpty }).sorted()
    }
}
