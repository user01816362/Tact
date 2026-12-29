import Foundation

extension Workspace {
    func imageTool(_ call: ModelReply.Call, owner: Identity) async throws -> ToolOutput {
        let sources = (data.sources ?? []).filter { $0.valid && !$0.catalog }
        if call.operation == "image_sources" {
            let rows = sources.prefix(100).map { "\($0.id) \($0.name.prefix(80)) \($0.checksum)" }
            return .success(rows.isEmpty ? "No pinned direct images configured." : rows.joined(separator: "\n"))
        }
        guard let source = sources.first(where: { $0.id == UUID(uuidString: call.arguments["source"] ?? "") }),
              let image = try await source.fetch().first else {
            return .failure("Choose a saved direct image source with a pinned SHA-256 digest.")
        }
        let directory = folder(for: owner)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try await image.download(to: directory, isolated: true)
        filesRevision += 1
        return .success("Verified and saved image \(image.id). No operating system was started.")
    }
}
