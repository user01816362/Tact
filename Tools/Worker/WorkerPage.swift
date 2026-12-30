import Foundation
import CryptoKit

extension WorkerConfig {
    struct Page {
        let digest: Data
        let text: String
    }

    // Only a host operator can add a destination. No cookies, login, redirects,
    // embedded resources, scripts, downloads or form submissions.
    func page(_ address: String) async throws -> Page {
        guard allowedPages.contains(address), let url = URL(string: address) else { throw URLError(.badURL) }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 30
        let session = URLSession(configuration: config, delegate: WorkerTransport(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (stream, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              ["text/plain", "text/html", "application/json"].contains(response.mimeType ?? "")
        else { throw URLError(.badServerResponse) }
        var bytes = Data()
        for try await byte in stream {
            guard bytes.count < 524288 else { throw URLError(.dataLengthExceedsMaximum) }
            bytes.append(byte)
        }
        guard let body = String(data: bytes, encoding: .utf8), !body.isEmpty else { throw URLError(.cannotDecodeContentData) }
        let text = response.mimeType == "text/html" ? try await WorkerBrowser.extract(body) : body
        return Page(digest: Data(SHA256.hash(data: Data(text.utf8))), text: String(decoding: text.utf8.prefix(12000), as: UTF8.self))
    }

    var allowedPages: [String] {
        (pages ?? []).prefix(10).filter { value in
            guard value.utf8.count <= 512, let address = URL(string: value, encodingInvalidCharacters: false) else { return false }
            return address.scheme == "https" && address.host != nil && address.user == nil &&
                address.password == nil && address.query == nil && address.fragment == nil
        }
    }
}
