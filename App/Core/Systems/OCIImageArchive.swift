import Foundation

struct OCIArchiveResult: Sendable {
    let file: URL
    let imageDigest: String
    let size: Int64
}

actor OCIImageArchiveDownloader {
    static let shared = OCIImageArchiveDownloader()

    func download(
        distribution: RegistryImageSource,
        version: String,
        to directory: URL,
        progress: @MainActor @Sendable (String) -> Void
    ) async throws -> OCIArchiveResult {
        guard RegistryVersionCatalog.usableTag(version),
              FileManager.default.fileExists(atPath: directory.path) else {
            throw URLError(.badURL)
        }
        try Task.checkCancellation()
        await progress("Authorizing image download")
        let token = try await RegistryHTTP.bearerToken(for: distribution)
        await progress(String(localized: "Reading \(distribution.name) \(version) manifest"))
        let verified = try await verifiedManifest(distribution: distribution, version: version, token: token, directory: directory)
        let manifestData = verified.data
        let manifestObject = verified.manifest
        let manifestDigest = verified.digest
        let manifestContentType = verified.contentType
        let totalSize = verified.totalSize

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
                await progress(String(localized: "Downloading layer \(offset + 1) of \(manifestObject.layers.count)"))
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

    private static func safeName(_ value: String) -> String {
        let allowed = value.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || "-_".unicodeScalars.contains($0) }
        let result = zip(value.unicodeScalars, allowed).map { $1 ? String($0) : "-" }.joined()
        return String(result.prefix(80)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }
}
