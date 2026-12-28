import Foundation
import Security

struct Provider: Codable, Equatable {
    var namespace: UUID?
    var streamTools: Bool?
    var endpoint = "https://api.openai.com/v1/chat/completions" {
        didSet {
            guard endpoint != oldValue else { return }
            resetSelection()
            streamUsage = nil
        }
    }
    var model = "" {
        didSet { if model != oldValue { resetSelection() } }
    }
    var name: String?
    var selection: ModelInfo?
    var effort: String?
    var manualContextLimit: Int?
    var manualEffort: Bool?
    var streamUsage: Bool?

    var url: URL? { Self.secureURL(endpoint) }

    private mutating func resetSelection() {
        selection = nil
        effort = nil
        manualContextLimit = nil
        manualEffort = nil
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "Tact.Provider",
         kSecAttrAccount as String: (namespace.map { $0.uuidString + "|" } ?? "") + endpoint]
    }

    func key() throws -> String {
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = result as? Data else { throw Failure.credentials }
        return String(decoding: data, as: UTF8.self)
    }

    func save(_ key: String) throws {
        if key.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure.credentials }
            return
        }
        let values: [String: Any] = [kSecValueData as String: Data(key.utf8),
                                     kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(values) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure.credentials }
    }

    enum Failure: LocalizedError {
        case credentials, configuration, incomplete, limit, duplicate, storage, changed
        var errorDescription: String? {
            switch self {
            case .credentials: "Unlock your device and try accessing Keychain again."
            case .configuration: "Check the HTTPS endpoint, model and API key in Settings."
            case .limit: "The run reached its tool or response limit."
            case .duplicate: "The provider repeated a tool call. Tact stopped before running it again."
            case .storage: "Tact couldn’t save progress. Check available storage before continuing."
            case .changed: "The model, endpoint or tool permissions changed. Start a new chat."
            case .incomplete: "The provider stopped before completing the reply."
            }
        }
    }
}
