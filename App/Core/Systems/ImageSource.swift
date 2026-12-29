import Foundation
import CryptoKit

struct ImageSource: Identifiable, Codable, Sendable {
    var id = UUID()
    var name = ""
    var address = ""
    var checksum = ""
    var catalog = false

    var valid: Bool {
        guard !name.isEmpty, let url = URL(string: address), url.scheme == "https",
              url.host != nil, url.user == nil, url.password == nil, url.query == nil else { return false }
        return catalog || checksum.wholeMatch(of: #/[A-Fa-f0-9]{64}/#) != nil
    }

    func fetch() async throws -> [SystemImage] {
        guard valid, let url = URL(string: address) else { throw URLError(.badURL) }
        if !catalog {
            return [SystemImage(name: name, url: url, sha256: checksum)]
        }
        let (bytes, response) = try await URLSession.shared.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.scheme == "https" else {
            throw URLError(.badServerResponse)
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 1_048_576 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        let items = try JSONDecoder().decode([SystemImage].self, from: data)
        guard (1...100).contains(items.count), items.allSatisfy({
            ImageSource(name: $0.name, address: $0.url.absoluteString, checksum: $0.sha256).valid
        }), Set(items.map(\.id)).count == items.count else { throw URLError(.cannotParseResponse) }
        return items
    }
}

struct SystemImage: Decodable, Identifiable, Sendable {
    let name: String
    let url: URL
    let sha256: String
    var id: String { sha256.lowercased() }

    func download(to directory: URL, isolated: Bool = false) async throws {
        let session = isolated ? URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil) : URLSession.shared
        defer { if isolated { session.invalidateAndCancel() } }
        let (file, response) = try await session.download(from: url)
        defer { try? FileManager.default.removeItem(at: file) }
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.scheme == "https" else {
            throw URLError(.badServerResponse)
        }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let bytes = try handle.read(upToCount: 1_048_576), !bytes.isEmpty {
            try Task.checkCancellation()
            hash.update(data: bytes)
        }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == id else {
            throw URLError(.cannotDecodeContentData)
        }
        let filename = isolated ? id + ".img" : url.lastPathComponent
        guard filename.wholeMatch(of: #/[A-Za-z0-9][A-Za-z0-9_.-]{0,159}/#) != nil else { throw URLError(.badURL) }
        try Task.checkCancellation()
        try FileManager.default.copyItem(at: file, to: directory.appending(path: filename))
    }
}
