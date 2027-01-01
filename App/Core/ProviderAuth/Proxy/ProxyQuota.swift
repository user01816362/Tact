import Foundation

// CLIProxyAPI v8 returns normalized provider windows separately from routing cooldowns.
struct ProxyQuota: Decodable {
    let subscription: Subscription?
    let summary: [Metric]?
    let groups: [Group]?

    struct Subscription: Decodable {
        let plan: String?
        let tierName: String?
    }

    struct Metric: Decodable {
        let label: String
        let value: Double
        let unit: String?
        let currency: String?
    }

    struct Group: Decodable {
        let displayName: String?
        let buckets: [Bucket]?
    }

    struct Bucket: Decodable {
        let window: String?
        let remainingFraction: Double?
        let resetTime: String?
        let description: String?

        var remaining: Double? {
            guard let remainingFraction, (0...1).contains(remainingFraction) else { return nil }
            return remainingFraction
        }
    }

    struct Reading {
        let quota: ProxyQuota
        let received = Date()
    }
}
