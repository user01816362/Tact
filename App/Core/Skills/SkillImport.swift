import Foundation
import Synchronization

// The coordinator callback and its caller share the same noncopyable mutex.
private final class SkillReadResult: Sendable {
    let document = Mutex<SkillDocument?>(nil)
}

extension SkillDocument {
    @concurrent static func readFile(_ url: URL) async throws -> Self {
        try Task.checkCancellation()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let result = SkillReadResult()
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { local in
            guard !Task.isCancelled,
                  let info = try? local.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                  info.isRegularFile == true, info.isSymbolicLink != true,
                  let handle = try? FileHandle(forReadingFrom: local) else { return }
            defer { try? handle.close() }
            guard let bytes = try? handle.read(upToCount: 65537), bytes.count <= 65536,
                  let text = String(data: bytes, encoding: .utf8) else { return }
            result.document.withLock { $0 = parse(text) }
        }
        try Task.checkCancellation()
        if let error { throw error }
        guard let doc = result.document.withLock({ $0 }) else { throw CocoaError(.fileReadCorruptFile) }
        return doc
    }
}
