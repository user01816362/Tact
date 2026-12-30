import Foundation

struct ServerDraft {
    let original: PluginServer?
    var icon: URL?
    var name: String
    var endpoint: String
    var session: PluginSession?
    var token = ""
    var keepLogin: Bool
    var enabled: Bool
    var available: [PluginServer.Tool]
    var selected: Set<UUID>
    var skipped = 0
    var discovered: Bool

    init(_ server: PluginServer? = nil) {
        original = server
        icon = server?.icon
        name = server?.name ?? ""
        endpoint = server?.endpoint ?? ""
        keepLogin = server?.authenticated == true
        enabled = server?.enabled ?? true
        available = server?.tools ?? []
        selected = Set(available.map(\.id))
        discovered = server != nil
    }

    var address: String { endpoint.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var sameAccount: Bool {
        guard let original, original.endpoint == address else { return false }
        return original.authenticated ? keepLogin : token.isEmpty
    }

    var canSave: Bool {
        discovered && !selected.isEmpty && selected.count <= PluginServer.maximumTools
            && (1...80).contains(cleanName.count) && PluginServer.url(address) != nil
    }

    mutating func invalidate() {
        available = []
        selected.removeAll()
        skipped = 0
        discovered = false
    }

    mutating func apply(_ catalog: MCPClient.Catalog) {
        let previous = sameAccount ? original?.tools ?? [] : []
        available = catalog.tools.map { item in previous.first(where: { $0.matches(item) }) ?? item }
        selected.formIntersection(available.map(\.id))
        skipped = catalog.skipped
        discovered = true
    }

    func server() throws -> PluginServer {
        guard canSave else { throw MCPProtocol.Failure.invalid }
        let id = sameAccount ? original?.id ?? UUID() : UUID()
        return PluginServer(id: id, endpoint: address, authenticated: keepLogin || !token.isEmpty,
                            name: cleanName, enabled: enabled, tools: available.filter { selected.contains($0.id) }, icon: icon)
    }
}
