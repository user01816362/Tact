import Foundation

extension OfflineRepository {
    enum BranchIssue: LocalizedError {
        case invalid, dirty, nonlinear, conflict(String)

        var errorDescription: String? {
            switch self {
            case .invalid: String(localized: "Choose an unused branch name with letters, numbers, hyphens or underscores.")
            case .dirty: String(localized: "Commit or unstage files first.")
            case .nonlinear: String(localized: "This history requires a manual merge.")
            case .conflict(let path): String(localized: "Both branches changed this file.") + " " + path
            }
        }
    }

    static func validBranch(_ name: String) -> Bool {
        name != "HEAD" && name.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9_-]{0,63}/#) != nil
    }

    mutating func select(_ name: String, create: Bool = false) throws {
        guard clean else { throw BranchIssue.dirty }
        var refs = heads
        if create {
            guard Self.validBranch(name), !name.lowercased().hasPrefix("remote_"), refs.count < 64, history.last != nil,
                  !refs.keys.contains(where: { $0.lowercased() == name.lowercased() }) else { throw BranchIssue.invalid }
            refs[name] = history.last
        }
        guard let id = refs[name] else { throw BranchIssue.invalid }
        let files = try snapshot(id)
        history = Array(try ancestors(id, firstOnly: true).reversed())
        tracked = files
        selectedBranch = name
        branches = refs
    }

    mutating func integrate(_ name: String, rebase: Bool) throws {
        guard clean else { throw BranchIssue.dirty }
        guard let ours = history.last, let theirs = heads[name], name != branch else { throw BranchIssue.invalid }
        let upstream = Set(try ancestors(theirs))
        let local = try ancestors(ours)
        if local.contains(theirs) { return }
        var next = self
        if upstream.contains(ours) {
            next.history = Array(try ancestors(theirs, firstOnly: true).reversed())
            next.tracked = try snapshot(theirs)
        } else if rebase {
            let commits = history.reversed().prefix { !upstream.contains($0) }
            next.history = Array(try ancestors(theirs, firstOnly: true).reversed())
            next.tracked = try snapshot(theirs)
            for id in commits.reversed() {
                let original = try revision(id)
                guard original.parents.count == 1, let parent = original.parents.first else { throw BranchIssue.nonlinear }
                let previous = next.tracked
                try next.applyChanges(from: parent, to: id)
                if next.tracked != previous { try next.record(original.message) }
            }
        } else {
            let common = local.filter { upstream.contains($0) }
            guard let base = common.first, Set(common).isSubset(of: Set(try ancestors(base))) else { throw BranchIssue.nonlinear }
            try next.applyChanges(from: base, to: theirs)
            try next.record("Merge " + name + " into " + branch, merging: theirs)
        }
        self = next
    }

    private mutating func applyChanges(from base: String, to tip: String) throws {
        let before = try snapshot(base), after = try snapshot(tip)
        for path in Set(before.keys).union(after.keys).sorted() where before[path] != after[path] {
            guard tracked[path] == before[path] || tracked[path] == after[path] else { throw BranchIssue.conflict(path) }
            tracked[path] = after[path]
        }
    }
}
