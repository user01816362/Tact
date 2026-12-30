import Foundation

extension Archive {
    func orderedProviders(active: String? = nil) -> [Provider] {
        (providerOrder ?? .recent).arrange(connections, active: active, added: providerAdded ?? [:], used: providerUsed ?? [:])
    }

    mutating func recordUse(_ endpoint: String) {
        guard connections.contains(where: { $0.endpoint == endpoint }) else { return }
        if providerUsed == nil { providerUsed = [:] }
        providerUsed?[endpoint] = Date()
    }

    mutating func recordConnection(_ endpoint: String, replacing old: String?) {
        guard old != endpoint else { return }
        if let old {
            providerUsed?[old] = nil
            providerAdded?[old] = nil
        }
        if providerAdded == nil { providerAdded = [:] }
        providerAdded?[endpoint] = Date()
    }
}
