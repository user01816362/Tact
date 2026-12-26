import Foundation

enum ImageRegistry: String, Codable, Hashable, Sendable, CaseIterable {
    case dockerHub
    case ghcr
}

struct RegistryImageSource: Identifiable, Codable, Hashable, Sendable {
    let name: String
    let detail: String
    let repository: String
    let registry: ImageRegistry

    var id: String { "\(registry.rawValue):\(repository)" }

    static func create(registry: ImageRegistry, repository: String, name: String = "", detail: String = "") -> Self? {
        let value = repository.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let components = value.split(separator: "/")
        let normalized: String
        if registry == .dockerHub, components.count == 1 {
            normalized = "library/\(value)"
        } else {
            normalized = value
        }
        let pathCount = normalized.split(separator: "/").count
        let validPathCount = registry == .dockerHub ? pathCount == 2 : (2...4).contains(pathCount)
        guard validPathCount,
              normalized.wholeMatch(of: #/[a-z0-9]+(?:[._-][a-z0-9]+)*(?:\/[a-z0-9]+(?:[._-][a-z0-9]+)*){1,3}/#) != nil else {
            return nil
        }
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return Self(
            name: label.isEmpty ? normalized.split(separator: "/").last.map(String.init) ?? normalized : label,
            detail: detail,
            repository: normalized,
            registry: registry
        )
    }

    var reference: String {
        let path = repository.hasPrefix("library/") ? String(repository.dropFirst("library/".count)) : repository
        return "\(registry == .dockerHub ? "docker.io" : "ghcr.io")/\(path)"
    }
}
