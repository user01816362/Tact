import Foundation

enum RemoteShell: Sendable {
    case host
    case container(id: String, offline: Bool)

    static func docker(id: String, offline: Bool) -> Self? {
        guard id.wholeMatch(of: #/[a-f0-9]{64}/#) != nil else { return nil }
        return .container(id: id, offline: offline)
    }

    var label: String {
        switch self {
        case .host: ""
        case .container(let id, let offline): " · Docker " + String(id.prefix(12)) + (offline ? " · none" : "")
        }
    }

    // Only the inner sh parses the submitted script. The outer POSIX shell receives a single argument.
    func prepare(_ command: String) -> String {
        guard case .container(let id, let offline) = self else { return command }
        let quoted = "'" + command.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
        let check = offline
            ? #"test "$(docker container inspect --format '{{.HostConfig.NetworkMode}}' \#(id))" = none || exit 125"# + "\n"
            : ""
        return check + "exec docker container exec " + id + " /bin/sh -c " + quoted
    }
}
