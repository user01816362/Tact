import Foundation

enum SwiftSource {
    static let limit = 65_536

    enum Issue: LocalizedError {
        case invalid, changed, filename

        var errorDescription: String? {
            switch self {
            case .invalid: "Choose a UTF-8 Swift file up to 64 KiB."
            case .changed: "This file changed while you were editing. Copy your changes before reopening it."
            case .filename: "Use a name up to 90 characters with letters, numbers, underscores or hyphens."
            }
        }
    }

    static func read(_ url: URL) throws -> String {
        let file = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard url.pathExtension.lowercased() == "swift", file.isRegularFile == true,
              file.isSymbolicLink != true, let size = file.fileSize, size <= limit else { throw Issue.invalid }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let bytes = try handle.read(upToCount: limit + 1) ?? Data()
        guard bytes.count == size, let text = String(data: bytes, encoding: .utf8) else { throw Issue.invalid }
        return text
    }

    static func save(_ text: String, directory: URL, name: String, original: String?) throws {
        guard text.utf8.count <= limit else { throw Issue.invalid }
        let data = Data(text.utf8)
        if let original {
            let file = directory.appending(path: name)
            guard try read(file).utf8.elementsEqual(original.utf8) else { throw Issue.changed }
            try data.write(to: file, options: [.atomic, .completeFileProtection])
        } else {
            let base = name.hasSuffix(".swift") ? String(name.dropLast(6)) : name
            guard base.wholeMatch(of: #/[a-zA-Z0-9_-]{1,90}/#) != nil else { throw Issue.filename }
            let file = directory.appending(path: base + ".swift")
            try data.write(to: file, options: [.withoutOverwriting, .completeFileProtection])
        }
    }
}
