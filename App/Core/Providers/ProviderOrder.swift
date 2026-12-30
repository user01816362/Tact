import Foundation

enum ProviderOrder: String, Codable, CaseIterable {
    case recent, newest, oldest, name

    func arrange(_ connections: [Provider], active: String?, added: [String: Date], used: [String: Date]) -> [Provider] {
        connections.sorted { left, right in
            let a = left.endpoint
            let b = right.endpoint
            if a == b { return false }
            if a == active { return true }
            if b == active { return false }
            switch self {
            case .recent:
                if used[a] != used[b] { return (used[a] ?? .distantPast) > (used[b] ?? .distantPast) }
                fallthrough
            case .newest:
                if added[a] != added[b] { return (added[a] ?? .distantPast) > (added[b] ?? .distantPast) }
            case .oldest:
                if added[a] != added[b] { return (added[a] ?? .distantPast) < (added[b] ?? .distantPast) }
            case .name: break
            }
            guard self == .name else { return false }
            let result = left.displayName.localizedStandardCompare(right.displayName)
            return result == .orderedSame ? a < b : result == .orderedAscending
        }
    }
}
