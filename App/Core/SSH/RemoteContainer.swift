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

struct ManagedContainer: Identifiable {
    let id: String
    let name: String
    let state: String

    static func label(profile: UUID, owner: UUID) -> String {
        "com.user01816362.tact.workspace=" + profile.uuidString + "-" + owner.uuidString
    }

    static func list(profile: UUID, owner: UUID) -> String {
        "docker container ls --all --no-trunc --filter label=" + label(profile: profile, owner: owner)
            + #" --format '{{.ID}}\t{{.Names}}\t{{.State}}'"#
    }

    init?(_ row: Substring) {
        let columns = row.split(separator: "\t").map(String.init)
        guard columns.count == 3, RemoteShell.docker(id: columns[0], offline: true) != nil,
              columns[1].hasPrefix("tact-"), UUID(uuidString: String(columns[1].dropFirst(5))) != nil,
              ["running", "exited", "created"].contains(columns[2]) else { return nil }
        id = columns[0]
        name = columns[1]
        state = columns[2]
    }

    func change(profile: UUID, owner: UUID) -> String {
        let action = state == "running" ? "stop" : "start"
        let expected = Self.label(profile: profile, owner: owner)
        return "test \"$(docker container ls --all --no-trunc --quiet --filter id=\(id) --filter label=\(expected) --filter status=\(state))\" = \(id) || exit 125\n"
            + "test \"$(docker container inspect --format '{{.HostConfig.NetworkMode}}' \(id))\" = none || exit 125\n"
            + "docker container \(action) \(id)"
    }
}
