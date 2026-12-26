import CryptoKit
import Foundation

struct AlpineRelease: Sendable {
    private static let source = URL(string: "https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/aarch64/")!
    let version: String
    let filename: String
    let size: Int
    let digest: String

    func destination(in folder: URL) -> URL { folder.appending(path: filename) }

    static func latest() async throws -> Self {
        let url = source.appending(path: "latest-releases.yaml")
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        // Read only the flat release fields. Never interpret paths or commands from the catalog.
        for entry in String(decoding: data, as: UTF8.self).components(separatedBy: "\n-\n") {
            var fields: [String: String] = [:]
            for line in entry.split(separator: "\n") where line.hasPrefix("  ") && !line.hasPrefix("   ") {
                let pair = line.split(separator: ":", maxSplits: 1)
                if pair.count == 2 {
                    fields[pair[0].trimmingCharacters(in: .whitespaces)] = pair[1].trimmingCharacters(in: .whitespaces)
                }
            }
            guard fields["arch"] == "aarch64", fields["flavor"] == "alpine-minirootfs",
                  let version = fields["version"], version.wholeMatch(of: #/[0-9]+\.[0-9]+\.[0-9]+/#) != nil,
                  let file = fields["file"], file == "alpine-minirootfs-\(version)-aarch64.tar.gz",
                  let size = Int(fields["size"] ?? ""), (1...67108864).contains(size),
                  let digest = fields["sha256"], digest.count == 64 else { continue }
            return Self(version: version, filename: file, size: size, digest: digest)
        }
        throw URLError(.cannotParseResponse)
    }

    func verified(_ url: URL) throws -> Bool {
        guard try url.resourceValues(forKeys: [.fileSizeKey]).fileSize == size else { return false }
        let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == digest
    }

    func download(to folder: URL) async throws {
        let (temp, response) = try await URLSession.shared.download(from: Self.source.appending(path: filename))
        defer { try? FileManager.default.removeItem(at: temp) }
        guard (response as? HTTPURLResponse)?.statusCode == 200, try verified(temp) else {
            throw URLError(.cannotDecodeContentData)
        }
        try Task.checkCancellation()
        try FileManager.default.copyItem(at: temp, to: destination(in: folder))
    }
}
