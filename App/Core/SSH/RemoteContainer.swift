import Foundation

struct RemoteContainer: Identifiable, Sendable {
    let id: String
    let name: String
    let image: String
    let networks: String

    static let listing = #"docker container ls --no-trunc --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Networks}}'"#

    static func parse(_ output: String) -> [Self] {
        var seen = Set<String>()
        return output.split(whereSeparator: { $0.isNewline }).compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 4, RemoteShell.docker(id: fields[0], offline: true) != nil,
                  seen.insert(fields[0]).inserted else { return nil }
            return Self(id: fields[0], name: fields[1], image: fields[2], networks: fields[3])
        }
    }
}
