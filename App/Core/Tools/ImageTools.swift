import Foundation

extension Workspace {
    func imageTool(_ call: ModelReply.Call, owner: Identity, conversation: UUID) async throws -> ToolOutput {
        let sources = (data.sources ?? []).filter { $0.valid && !$0.catalog }
        let repositories = data.registrySources ?? []
        if call.operation == "image_sources" {
            var rows = sources.prefix(100).map { "Direct \($0.id) \($0.name.prefix(80)) \($0.checksum)" }
            rows += repositories.prefix(100).map { "Registry \($0.id)" }
            return .success(rows.isEmpty ? "No saved sources." : rows.joined(separator: "\n"))
        }
        let selection = call.arguments["source"] ?? ""
        let directory = folder(for: owner)
        if call.operation == "image_download" {
            guard let source = sources.first(where: { $0.id == UUID(uuidString: selection) }),
                  let image = try await source.fetch().first else {
                return .failure("Choose a saved direct image source with a pinned SHA-256 digest.")
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try await image.download(to: directory, isolated: true)
            filesRevision += 1
            return .success("Verified and saved image \(image.id). No operating system was started.")
        }
        guard let source = repositories.first(where: { $0.id == selection }) else {
            return .failure("Choose a saved registry source.")
        }
        if call.operation == "image_versions" {
            let filter = String((call.arguments["filter"] ?? "").prefix(128))
            let versions = try await RegistryVersionCatalog.fetch(for: source, search: filter)
            var labels = versions.items.prefix(100).map { "\($0.name) \($0.subtitle)" }
            if versions.partial { labels.append("Partial results. Retry to load more versions.") }
            return .success(labels.isEmpty ? "No versions found." : labels.joined(separator: "\n"))
        }
        guard call.operation == "image_archive", let tag = call.arguments["version"],
              RegistryVersionCatalog.usableTag(tag) else { return .failure("Choose an exact registry tag.") }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { imageProgress[conversation] = nil }
        let result = try await OCIImageArchiveDownloader.shared.download(
            distribution: source, version: tag, to: directory
        ) { [weak self] notice in self?.imageProgress[conversation] = notice }
        filesRevision += 1
        return .success("Saved verified ARM64 archive \(result.file.lastPathComponent) at \(result.imageDigest). No OS started.")
    }
}
