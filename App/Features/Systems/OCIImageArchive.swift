import CryptoKit
import Foundation

struct OCIArchiveResult: Sendable {
    let file: URL
    let imageDigest: String
    let size: Int64
}

actor OCIImageArchiveDownloader {
    static let shared = OCIImageArchiveDownloader()
    private static let maximumImageSize: Int64 = 8_000_000_000
    private static let manifestAccept = [
        "application/vnd.oci.image.index.v1+json",
        "application/vnd.docker.distribution.manifest.list.v2+json",
        "application/vnd.oci.image.manifest.v1+json",
        "application/vnd.docker.distribution.manifest.v2+json"
    ].joined(separator: ", ")

    private struct Descriptor: Decodable {
        let mediaType: String
        let digest: String
        let size: Int64
        let platform: Platform?
    }

    private struct Platform: Decodable {
        let architecture: String
        let os: String
    }

    private struct ImageIndex: Decodable {
        let manifests: [Descriptor]
    }

    private struct ImageManifest: Decodable {
        let schemaVersion: Int
        let mediaType: String?
        let config: Descriptor
        let layers: [Descriptor]
    }

    private struct ImageConfiguration: Decodable {
        let architecture: String
        let os: String
    }

    private struct ExportIndex: Encodable {
        let schemaVersion = 2
        let mediaType = "application/vnd.oci.image.index.v1+json"
        let manifests: [ExportDescriptor]
    }

    private struct ExportDescriptor: Encodable {
        let mediaType: String
        let size: Int64
        let digest: String
        let platform: ExportPlatform
        let annotations: [String: String]
    }

    private struct ExportPlatform: Encodable {
        let architecture: String
        let os: String
    }

    func download(
        distribution: RegistryImageSource,
        version: String,
        to directory: URL,
        progress: @MainActor @Sendable (String) -> Void
    ) async throws -> OCIArchiveResult {
        guard RegistryVersionCatalogTag.isValid(version),
              FileManager.default.fileExists(atPath: directory.path) else {
            throw URLError(.badURL)
        }
        try Task.checkCancellation()
        await progress("Authorizing image download")
        let token = try await RegistryVersionCatalog.bearerToken(for: distribution)
        await progress("Reading \(distribution.name) \(version) manifest")
        let initial = try await manifest(distribution: distribution, reference: version, token: token)

        var manifestData = initial.data
        var manifestContentType = initial.contentType
        var expectedDigest: String?
        if let index = try? JSONDecoder().decode(ImageIndex.self, from: initial.data) {
            guard let arm64 = index.manifests.first(where: {
                $0.platform?.os == "linux" && $0.platform?.architecture == "arm64"
            }) else {
                throw DownloadError.noARM64Image
            }
            _ = try digestPath(arm64.digest)
            expectedDigest = arm64.digest.lowercased()
            let selected = try await manifest(distribution: distribution, reference: arm64.digest, token: token)
            manifestData = selected.data
            manifestContentType = selected.contentType
        }

        guard let manifestObject = try? JSONDecoder().decode(ImageManifest.self, from: manifestData),
              manifestObject.schemaVersion == 2,
              !manifestObject.layers.isEmpty,
              manifestObject.layers.count <= 128,
              manifestData.count <= 4_194_304 else {
            throw DownloadError.invalidManifest
        }
        let manifestDigest = Self.sha256(manifestData)
        if let expectedDigest, expectedDigest != manifestDigest {
            throw DownloadError.digestMismatch
        }

        let descriptors = [manifestObject.config] + manifestObject.layers
        guard manifestObject.config.size <= 16_777_216 else { throw DownloadError.invalidManifest }
        var totalSize: Int64 = Int64(manifestData.count)
        var largestBlob: Int64 = 0
        for descriptor in descriptors {
            _ = try digestPath(descriptor.digest)
            guard descriptor.size >= 0 else { throw DownloadError.invalidManifest }
            let (sum, overflow) = totalSize.addingReportingOverflow(descriptor.size)
            guard !overflow, sum <= Self.maximumImageSize else { throw DownloadError.imageTooLarge }
            totalSize = sum
            largestBlob = max(largestBlob, descriptor.size)
        }
        try checkAvailableSpace(in: directory, required: totalSize + largestBlob + 16 * 1_024 * 1_024)

        await progress("Checking ARM64 image configuration")
        let configFile = try await downloadBlob(manifestObject.config, distribution: distribution, token: token)
        defer { try? FileManager.default.removeItem(at: configFile) }
        let configValues = try configFile.resourceValues(forKeys: [.fileSizeKey])
        guard configValues.fileSize.map({ Int64($0) }) == manifestObject.config.size,
              try await Self.sha256(file: configFile) == manifestObject.config.digest.lowercased() else {
            throw DownloadError.digestMismatch
        }
        let configData = try Data(contentsOf: configFile, options: .mappedIfSafe)
        guard configData.count <= 16_777_216,
              let configuration = try? JSONDecoder().decode(ImageConfiguration.self, from: configData),
              configuration.os == "linux", configuration.architecture == "arm64" else {
            throw DownloadError.noARM64Image
        }

        let mediaType = manifestObject.mediaType ?? manifestContentType
        guard !mediaType.isEmpty else { throw DownloadError.invalidManifest }
        let indexData = try JSONEncoder().encode(ExportIndex(manifests: [
            ExportDescriptor(
                mediaType: mediaType,
                size: Int64(manifestData.count),
                digest: manifestDigest,
                platform: ExportPlatform(architecture: "arm64", os: "linux"),
                annotations: ["org.opencontainers.image.ref.name": "\(distribution.reference):\(version)"]
            )
        ]))
        let layoutData = Data("{\"imageLayoutVersion\":\"1.0.0\"}\n".utf8)
        let imageDigest = manifestDigest
        let shortDigest = String(imageDigest.dropFirst("sha256:".count).prefix(12))
        let fileName = "\(Self.safeName(distribution.id))-\(Self.safeName(version))-\(shortDigest)-arm64.oci.tar"
        let destination = directory.appending(path: fileName)
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            throw DownloadError.alreadyExists
        }

        let partial = FileManager.default.temporaryDirectory.appending(path: "tact-\(UUID().uuidString).partial")
        guard FileManager.default.createFile(atPath: partial.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        var complete = false
        defer {
            if !complete { try? FileManager.default.removeItem(at: partial) }
        }

        let writer = try OCITarWriter(file: partial)
        do {
            try await writer.append(layoutData, path: "oci-layout")
            try await writer.append(indexData, path: "index.json")
            try await writer.append(manifestData, path: "blobs/sha256/\(String(imageDigest.dropFirst("sha256:".count)))")
            try await writer.append(file: configFile, path: "blobs/sha256/\(try digestPath(manifestObject.config.digest))", size: manifestObject.config.size)

            for (offset, layer) in manifestObject.layers.enumerated() {
                try Task.checkCancellation()
                await progress("Downloading layer \(offset + 1) of \(manifestObject.layers.count)")
                let blob = try await downloadBlob(layer, distribution: distribution, token: token)
                do {
                    let blobValues = try blob.resourceValues(forKeys: [.fileSizeKey])
                    guard blobValues.fileSize.map({ Int64($0) }) == layer.size,
                          try await Self.sha256(file: blob) == layer.digest.lowercased() else {
                        throw DownloadError.digestMismatch
                    }
                    try await writer.append(
                        file: blob,
                        path: "blobs/sha256/\(try digestPath(layer.digest))",
                        size: layer.size
                    )
                } catch {
                    try? FileManager.default.removeItem(at: blob)
                    throw error
                }
                try? FileManager.default.removeItem(at: blob)
            }

            try await writer.finish()
            try await writer.close()
            try Task.checkCancellation()
            try FileManager.default.moveItem(at: partial, to: destination)
            complete = true
        } catch {
            try? await writer.close()
            throw error
        }
        await progress("Saved verified OCI archive")
        let size = try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize.map { Int64($0) } ?? totalSize
        return OCIArchiveResult(file: destination, imageDigest: imageDigest, size: size)
    }

    private func manifest(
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
                activeToken = try await RegistryVersionCatalog.bearerToken(for: distribution)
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

    private func downloadBlob(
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
                activeToken = try await RegistryVersionCatalog.bearerToken(for: distribution)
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

    private func digestPath(_ value: String) throws -> String {
        guard value.hasPrefix("sha256:"),
              String(value.dropFirst("sha256:".count)).wholeMatch(of: #/[A-Fa-f0-9]{64}/#) != nil else {
            throw DownloadError.unsupportedDigest
        }
        return String(value.dropFirst("sha256:".count)).lowercased()
    }

    private func checkAvailableSpace(in directory: URL, required: Int64) throws {
        guard let free = try FileManager.default.attributesOfFileSystem(forPath: directory.path)[.systemFreeSize] as? NSNumber else {
            throw DownloadError.storageUnavailable
        }
        guard free.int64Value >= required else { throw DownloadError.insufficientSpace }
    }

    private static func sha256(_ data: Data) -> String {
        "sha256:" + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func sha256(file: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
            try Task.checkCancellation()
            hash.update(data: data)
        }
        return "sha256:" + hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func safeName(_ value: String) -> String {
        let allowed = value.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || "-_".unicodeScalars.contains($0) }
        let result = zip(value.unicodeScalars, allowed).map { $1 ? String($0) : "-" }.joined()
        return String(result.prefix(80)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    private enum DownloadError: LocalizedError {
        case alreadyExists
        case digestMismatch
        case imageTooLarge
        case insufficientSpace
        case invalidManifest
        case noARM64Image
        case storageUnavailable
        case unsupportedDigest

        var errorDescription: String? {
            switch self {
            case .alreadyExists: "This verified image version is already in the Library."
            case .digestMismatch: "The registry content did not match its SHA-256 digest."
            case .imageTooLarge: "This image exceeds Tact’s 8 GB download limit."
            case .insufficientSpace: "There is not enough free storage to download and package this image."
            case .invalidManifest: "The image registry returned an unsupported manifest."
            case .noARM64Image: "This image does not publish a Linux ARM64 version."
            case .storageUnavailable: "Tact could not check available storage for this image."
            case .unsupportedDigest: "The image uses a digest algorithm Tact does not support."
            }
        }
    }
}

private enum RegistryVersionCatalogTag {
    static func isValid(_ value: String) -> Bool {
        value.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}/#) != nil
    }
}
