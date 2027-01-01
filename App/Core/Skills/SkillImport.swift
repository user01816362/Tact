import Foundation
import Synchronization

extension SkillDocument {
    @concurrent static func readFile(_ url: URL) async throws -> Self {
        try Task.checkCancellation()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let result = Mutex<SkillDocument?>(nil)
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { local in
            guard !Task.isCancelled,
                  let info = try? local.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                  info.isRegularFile == true, info.isSymbolicLink != true,
                  let handle = try? FileHandle(forReadingFrom: local) else { return }
            defer { try? handle.close() }
            guard let bytes = try? handle.read(upToCount: 65537), bytes.count <= 65536,
                  let text = String(data: bytes, encoding: .utf8) else { return }
            result.withLock { $0 = parse(text) }
        }
        try Task.checkCancellation()
        if let error { throw error }
        guard let doc = result.withLock({ $0 }) else { throw CocoaError(.fileReadCorruptFile) }
        return doc
    }
}
