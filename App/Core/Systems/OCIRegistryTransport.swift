import Foundation

extension OCIImageArchiveDownloader {
    private static let manifestAccept = [
        "application/vnd.oci.image.index.v1+json",
        "application/vnd.docker.distribution.manifest.list.v2+json",
        "application/vnd.oci.image.manifest.v1+json",
        "application/vnd.docker.distribution.manifest.v2+json"
    ].joined(separator: ", ")

    func manifest(
        distribution: RegistryImageSource,
        reference: String,
        token: String
    ) async throws -> (data: Data, contentType: String) {
        guard let url = distribution.registry.url(path: "/v2/\(distribution.repository)/manifests/\(reference)") else {
            throw URLError(.badURL)
        }
        var activeToken = token
        for attempt in 0..<2 {
            var request = URLRequest(url: url)
            request.timeoutInterval = 45
            request.setValue("Bearer \(activeToken)", forHTTPHeaderField: "Authorization")
            request.setValue(Self.manifestAccept, forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            if http.statusCode == 401, attempt == 0 {
                activeToken = try await RegistryHTTP.bearerToken(for: distribution)
                continue
            }
            guard http.statusCode == 200, response.url?.scheme == "https", data.count <= 4_194_304 else {
                throw URLError(.badServerResponse)
            }
            let type = (http.value(forHTTPHeaderField: "Content-Type") ?? "")
                .split(separator: ";", maxSplits: 1).first.map(String.init) ?? ""
            return (data, type)
        }
        throw URLError(.userAuthenticationRequired)
    }

    func downloadBlob(
        _ descriptor: Descriptor,
        distribution: RegistryImageSource,
        token: String
    ) async throws -> URL {
        let digest = try digestPath(descriptor.digest)
        guard let url = distribution.registry.url(path: "/v2/\(distribution.repository)/blobs/sha256:\(digest)") else {
            throw URLError(.badURL)
        }
        var activeToken = token
        for attempt in 0..<2 {
            var request = URLRequest(url: url)
            request.timeoutInterval = 900
            request.setValue("Bearer \(activeToken)", forHTTPHeaderField: "Authorization")
            let (file, response) = try await URLSession.shared.download(for: request)
            guard let http = response as? HTTPURLResponse else {
                try? FileManager.default.removeItem(at: file)
                throw URLError(.badServerResponse)
            }
            if http.statusCode == 401, attempt == 0 {
                try? FileManager.default.removeItem(at: file)
                activeToken = try await RegistryHTTP.bearerToken(for: distribution)
                continue
            }
            guard http.statusCode == 200, response.url?.scheme == "https" else {
                try? FileManager.default.removeItem(at: file)
                throw URLError(.badServerResponse)
            }
            do {
                try Task.checkCancellation()
                return file
            } catch {
                try? FileManager.default.removeItem(at: file)
                throw error
            }
        }
        throw URLError(.userAuthenticationRequired)
    }

    func digestPath(_ value: String) throws -> String {
        guard value.hasPrefix("sha256:"),
              String(value.dropFirst("sha256:".count)).wholeMatch(of: #/[A-Fa-f0-9]{64}/#) != nil else {
            throw DownloadError.unsupportedDigest
        }
        return String(value.dropFirst("sha256:".count)).lowercased()
    }
}
