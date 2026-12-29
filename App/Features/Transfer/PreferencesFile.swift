import SwiftUI
import UniformTypeIdentifiers

struct PreferencesFile: Codable, FileDocument, Sendable {
    static let readableContentTypes: [UTType] = [.json]
    let version: Int
    let language: String?
    let voice: String?
    let clearCache: Bool
    let sources: [ImageSource]
    let registries: [RegistryImageSource]

    init(_ archive: Archive) {
        version = 1
        language = archive.dictationLocale
        voice = archive.replyVoice
        clearCache = archive.clearCache == true
        sources = archive.sources ?? []
        registries = archive.registrySources ?? []
    }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self = try Self.decode(bytes)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try JSONEncoder().encode(self))
    }

    static func decode(_ bytes: Data) throws -> Self {
        guard bytes.count <= 1_048_576 else { throw CocoaError(.fileReadTooLarge) }
        let file = try JSONDecoder().decode(Self.self, from: bytes)
        guard file.version == 1, file.sources.count <= 100, file.registries.count <= 100,
              (file.language?.utf8.count ?? 0) <= 128, (file.voice?.utf8.count ?? 0) <= 512,
              file.sources.allSatisfy({ $0.valid && $0.address.utf8.count <= 2048 && $0.name.count <= 120 }),
              file.registries.allSatisfy({
                  RegistryImageSource.create(registry: $0.registry, repository: $0.repository)?.id == $0.id
              }) else { throw CocoaError(.fileReadCorruptFile) }
        return file
    }

    func merge(into archive: inout Archive) {
        archive.clearCache = clearCache
        archive.dictationLocale = language
        archive.replyVoice = voice
        var files = archive.sources ?? []
        var repositories = archive.registrySources ?? []
        for var source in sources where !files.contains(where: { $0.address == source.address }) {
            source.id = UUID()
            files.append(source)
        }
        for source in registries where !repositories.contains(where: { $0.id == source.id }) {
            repositories.append(source)
        }
        archive.sources = files
        archive.registrySources = repositories
    }
}
