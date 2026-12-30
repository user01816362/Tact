import Foundation

struct StudioRelease: Decodable, Sendable {
    struct Asset: Decodable, Sendable {
        let name: String
        let state: String
        let size: Int64
        let browser_download_url: String
    }

    let tag_name: String
    let draft: Bool
    let assets: [Asset]

    var installer: URL? {
        guard tag_name == "compiler", !draft,
              let file = assets.first(where: { $0.name == "Tact+Studio.ipa" && $0.state == "uploaded" }),
              file.size > 0,
              file.browser_download_url == "https://github.com/user01816362/Tact/releases/download/compiler/Tact%2BStudio.ipa",
              assets.contains(where: { $0.name == "TCToolchain.framework.zip" && $0.state == "uploaded" })
        else { return nil }
        var components = URLComponents()
        components.scheme = "altstore"
        components.host = "install"
        components.queryItems = [URLQueryItem(name: "url", value: file.browser_download_url)]
        return components.url
    }

    static func fetch() async throws -> Self {
        let url = URL(string: "https://api.github.com/repos/user01816362/Tact/releases/tags/compiler")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Tact-iOS", forHTTPHeaderField: "User-Agent")
        let data = try await NetworkClient.data(request, kind: .read)
        return try JSONDecoder().decode(Self.self, from: data)
    }
}
