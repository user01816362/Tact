import Foundation

struct RegistryVersion: Identifiable, Hashable, Sendable {
    let name: String
    let size: Int64?
    let updatedAt: Date?
    var id: String { name }

    var subtitle: String {
        var values: [String] = []
        if let size, size > 0 {
            values.append(size.formatted(.byteCount(style: .file)))
        }
        if let updatedAt {
            values.append(updatedAt.formatted(date: .abbreviated, time: .omitted))
        }
        return values.joined(separator: " · ")
    }
}

extension RegistryVersionCatalog {
    static func sorted(_ versions: [RegistryVersion]) -> [RegistryVersion] {
        versions.sorted { lhs, rhs in
            let left = numericParts(lhs.name)
            let right = numericParts(rhs.name)
            if let left, let right {
                for (a, b) in zip(left, right) where a != b { return a > b }
                if left.count != right.count { return left.count > right.count }
            } else if left != nil {
                return true
            } else if right != nil {
                return false
            } else if lhs.updatedAt != rhs.updatedAt {
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private static func numericParts(_ tag: String) -> [Int]? {
        guard let match = tag.firstMatch(of: #/^\d+(?:\.\d+)*/#) else { return nil }
        let value = String(match.0).split(separator: ".").compactMap { Int($0) }
        return value.isEmpty ? nil : value
    }

}
