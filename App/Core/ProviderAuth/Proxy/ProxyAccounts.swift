import Foundation

struct ProxyAccounts: Decodable {
    let files: [ProxyAccount]
}

struct ProxyAccount: Decodable {
    let supports_quota: Bool?
    let quota_plugin_id: String?
    let recovery_stage: String?
    let provider: String?

    struct Identity: Hashable {
        let index: String?
        let name: String?
        let provider: String?
        let plugin: String?
    }

    var identity: Identity {
        Identity(index: auth_index, name: name, provider: provider, plugin: quota_plugin_id)
    }
    let auth_index: String?
    let label: String?
    let name: String?
    let disabled: Bool?
    let unavailable: Bool?
    let requires_sign_in: Bool?
    let next_refresh_after: String?
    let quota: Quota?
    let model_quotas: [String: Quota]?
    let cooldowns: [Cooldown]?

    struct Quota: Decodable {
        let observed_at: String?
        let signals: [String: String]?
    }

    struct Cooldown: Decodable {
        let model_key: String?
        let reason: String?
        let remaining_seconds: Int?
        let retry_at: String?

        func deadline(received: Date) -> Date? {
            if let remaining_seconds, (1...31_536_000).contains(remaining_seconds) {
                return received.addingTimeInterval(Double(remaining_seconds))
            }
            guard let retry_at else { return nil }
            return ProxyAccount.date(retry_at)
        }
    }

    static func date(_ value: String) -> Date? {
        (try? Date(value, strategy: .iso8601)) ??
            (try? Date(value, strategy: .iso8601.time(includingFractionalSeconds: true)))
    }
}
