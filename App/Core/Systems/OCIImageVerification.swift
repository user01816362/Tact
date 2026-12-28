import CryptoKit
import Foundation

extension OCIImageArchiveDownloader {
    private static let maximumImageSize: Int64 = 8_000_000_000

    struct VerifiedManifest {
        let data: Data
        let contentType: String
        let manifest: ImageManifest
        let digest: String
        let totalSize: Int64
    }

    func verifiedManifest(distribution: RegistryImageSource, version: String, token: String,
                          directory: URL) async throws -> VerifiedManifest {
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
        return VerifiedManifest(data: manifestData, contentType: manifestContentType,
                                manifest: manifestObject, digest: manifestDigest, totalSize: totalSize)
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

    static func sha256(file: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
            try Task.checkCancellation()
            hash.update(data: data)
        }
        return "sha256:" + hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

}
