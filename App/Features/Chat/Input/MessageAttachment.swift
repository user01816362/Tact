import PDFKit
import UIKit
import UniformTypeIdentifiers

enum MessageAttachment {
    static let maximumImages = 3

    enum Failure: LocalizedError {
        case image, file, text

        var errorDescription: String? {
            switch self {
            case .image: String(localized: "This image couldn’t be attached.")
            case .file: String(localized: "Choose a file smaller than 4 MB.")
            case .text: String(localized: "Choose a document with selectable text up to 64 KB.")
            }
        }
    }

    enum File {
        case image(Data)
        case text(String)
    }

    @concurrent static func read(_ url: URL) async throws -> File {
        guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { url.stopAccessingSecurityScopedResource() }
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        guard let size = info.fileSize, size <= 4_194_304 else { throw Failure.file }
        if info.contentType?.conforms(to: .image) == true {
            return .image(try Data(contentsOf: url))
        }
        let content: String
        if info.contentType?.conforms(to: .pdf) == true || url.pathExtension.lowercased() == "pdf" {
            content = PDFDocument(url: url)?.string ?? ""
        } else {
            content = try String(contentsOf: url, encoding: .utf8)
        }
        guard (1...64_000).contains(content.utf8.count) else { throw Failure.text }
        return .text("\n\n[\(url.lastPathComponent)]\n\(content)")
    }

    @MainActor
    static func jpeg(_ source: UIImage?) async throws -> Data {
        guard let source, source.size.width > 0, source.size.height > 0 else { throw Failure.image }
        let scale = min(1, 1536 / max(source.size.width, source.size.height))
        let target = CGSize(width: max(1, (source.size.width * scale).rounded()),
                            height: max(1, (source.size.height * scale).rounded()))
        guard let image = await source.byPreparingThumbnail(ofSize: target) else { throw Failure.image }
        try Task.checkCancellation()
        // Render the selected pixels into a fresh JPEG so source metadata stays on the device.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let bounds = CGRect(origin: .zero, size: target)
        let data = UIGraphicsImageRenderer(size: target, format: format)
            .jpegData(withCompressionQuality: 0.82) { context in
                UIColor.white.setFill()
                context.fill(bounds)
                image.draw(in: bounds)
            }
        guard (1...2_097_152).contains(data.count) else { throw Failure.image }
        return data
    }
}
