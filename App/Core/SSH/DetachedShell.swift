import Foundation

// Use short relative socket names to stay within Unix socket path limits.
struct DetachedShell: Sendable {
    let profile: UUID
    let owner: UUID

    private var directory: String {
        "\"$HOME/.tact-shells/\(profile.uuidString)/\(owner.uuidString)\""
    }

    static func valid(_ name: String) -> Bool {
        name.wholeMatch(of: #/[A-Za-z0-9][A-Za-z0-9_-]{0,31}/#) != nil
    }

    static func names(_ output: String) -> [String] {
        Set(output.split(whereSeparator: \.isNewline).map(String.init).filter(valid)).sorted()
    }

    private var check: String {
        "test -n \"$HOME\" && command -v dtach >/dev/null || exit 127; "
    }

    var listing: String {
        check + "test -d \(directory) || exit 0; cd \(directory) || exit 1; "
            + "for s in *; do if test -S \"$s\"; then printf '%s\\n' \"$s\"; fi; done"
    }

    func command(_ name: String, create: Bool) -> String? {
        guard Self.valid(name) else { return nil }
        let enter = "cd \(directory) || exit 1; "
        if !create { return check + enter + "exec dtach -a ./\(name) -E -r none" }
        return check + "umask 077; mkdir -p \(directory) || exit 1; " + enter
            + "exec dtach -c ./\(name) -E -r none /bin/sh -c 'cd \"$HOME\" && exec /bin/sh -i'"
    }
}
