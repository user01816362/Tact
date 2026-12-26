import Foundation

extension OCIImageArchiveDownloader {
    struct Descriptor: Decodable {
        let mediaType: String
        let digest: String
        let size: Int64
        let platform: Platform?
    }

    struct Platform: Decodable {
        let architecture: String
        let os: String
    }

    struct ImageIndex: Decodable {
        let manifests: [Descriptor]
    }

    struct ImageManifest: Decodable {
        let schemaVersion: Int
        let mediaType: String?
        let config: Descriptor
        let layers: [Descriptor]
    }

    struct ImageConfiguration: Decodable {
        let architecture: String
        let os: String
    }

    struct ExportIndex: Encodable {
        let schemaVersion = 2
        let mediaType = "application/vnd.oci.image.index.v1+json"
        let manifests: [ExportDescriptor]
    }

    struct ExportDescriptor: Encodable {
        let mediaType: String
        let size: Int64
        let digest: String
        let platform: ExportPlatform
        let annotations: [String: String]
    }

    struct ExportPlatform: Encodable {
        let architecture: String
        let os: String
    }

    enum DownloadError: LocalizedError {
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
