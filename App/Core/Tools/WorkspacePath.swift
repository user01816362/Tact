import Foundation

enum WorkspacePath {
    // Tool paths never expand home directories, URLs, relative traversal or symbolic links.
    static func resolve(_ name: String, under root: URL) -> URL? {
        let parts = name.split(separator: "/", omittingEmptySubsequences: false)
        guard (1...8).contains(parts.count), name.utf8.count <= 384 else { return nil }
        guard (try? FileManager.default.destinationOfSymbolicLink(atPath: root.path)) == nil else { return nil }
        var target = root
        for part in parts {
            guard part.wholeMatch(of: #/[a-zA-Z0-9_-][a-zA-Z0-9_.-]{0,95}/#) != nil else { return nil }
            target.append(path: String(part))
            if (try? FileManager.default.destinationOfSymbolicLink(atPath: target.path)) != nil { return nil }
        }
        return target
    }

    static func listing(_ directory: URL) throws -> String {
        let contents = try FileManager.default.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        let names = contents.compactMap { url -> String? in
            guard let info = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
                  info.isSymbolicLink != true else { return nil }
            return url.lastPathComponent + (info.isDirectory == true ? "/" : "")
        }
        return String(names.sorted().prefix(500).joined(separator: "\n").prefix(32_000))
    }
}
