import Foundation

enum MCPProtocol {
    static let version = "2026-07-28"
    static let maximumBytes = 1_048_576
    static let maximumTools = 256

    enum Failure: LocalizedError {
        case invalid, unsupported, denied, limit, unavailable, secret, unconfirmed
        var errorDescription: String? {
            switch self {
            case .invalid: "The server returned an invalid MCP response."
            case .unsupported: "The server must support MCP 2026-07-28 over HTTPS."
            case .denied: "Check the server access token and permissions."
            case .limit: "The server exceeded the tool or response limit."
            case .unavailable: "Couldn’t reach the tool server. Check its HTTPS address."
            case .unconfirmed: "Server action unconfirmed. Check the server before trying again."
            case .secret: "Unlock the device or replace the saved access token."
            }
        }
    }

    struct Page: Sendable {
        let tools: [PluginServer.Tool]
        let cursor: String?
        let skipped: Int
    }

    struct Payload: Sendable {
        let text: String
        let failed: Bool
    }

    static func request(id: String, endpoint: String, token: String, cursor: String? = nil,
                        tool: PluginServer.Tool? = nil, arguments: String = "{}") throws -> URLRequest {
        guard let url = PluginServer.url(endpoint), token.utf8.count <= 8192,
              token.utf8.allSatisfy({ (33...126).contains($0) }) else { throw Failure.invalid }
        var request = URLRequest(url: url, timeoutInterval: 45)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        let method = tool == nil ? "tools/list" : "tools/call"
        request.setValue(version, forHTTPHeaderField: "MCP-Protocol-Version")
        request.setValue(method, forHTTPHeaderField: "Mcp-Method")
        if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        var params: [String: Any] = ["_meta": [
            "io.modelcontextprotocol/protocolVersion": version,
            "io.modelcontextprotocol/clientInfo": ["name": "Tact", "version": "1.0.0"],
            "io.modelcontextprotocol/clientCapabilities": [String: String]()
        ] as [String: Any]]
        if let tool {
            guard validName(tool.name), let data = PluginServer.canonicalArguments(arguments) else {
                throw Failure.invalid
            }
            request.setValue(tool.name, forHTTPHeaderField: "Mcp-Name")
            params["name"] = tool.name
            params["arguments"] = try JSONSerialization.jsonObject(with: data)
        } else if let cursor { params["cursor"] = cursor }
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "jsonrpc": "2.0", "id": id, "method": method, "params": params
        ])
        return request
    }

    private static func validName(_ name: String) -> Bool {
        name.wholeMatch(of: #/[a-zA-Z0-9_.-]{1,128}/#) != nil
    }

    static func result(_ data: Data, id: String) throws -> [String: Any]? {
        guard data.count <= maximumBytes,
              let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              envelope["jsonrpc"] as? String == "2.0" else { throw Failure.invalid }
        if envelope["id"] == nil, let method = envelope["method"] as? String,
           method.hasPrefix("notifications/") { return nil }
        guard envelope["id"] as? String == id, envelope["error"] == nil,
              let result = envelope["result"] as? [String: Any] else { throw Failure.invalid }
        return result
    }

    static func page(_ data: Data, id: String) throws -> Page {
        guard let object = try result(data, id: id), let items = object["tools"] as? [[String: Any]],
              items.count <= maximumTools else { throw Failure.invalid }
        let tools: [PluginServer.Tool] = try items.compactMap { item in
            guard let name = item["name"] as? String, validName(name),
                  let schema = item["inputSchema"] as? [String: Any], schema["type"] as? String == "object"
            else { return nil }
            let bytes = try JSONSerialization.data(withJSONObject: schema, options: [.sortedKeys])
            // Header mirrors need a separate trusted validator. Skip unsupported schemas entirely.
            guard bytes.count <= 8_192, let value = String(data: bytes, encoding: .utf8),
                  !value.contains("\"x-mcp-header\"") else { return nil }
            let summary = String((item["description"] as? String ?? "").prefix(512))
            return PluginServer.Tool(id: UUID(), name: name, summary: summary, schema: value)
        }
        let cursor = object["nextCursor"] as? String
        guard (cursor?.utf8.count ?? 0) <= 4096 else { throw Failure.limit }
        return Page(tools: tools, cursor: cursor, skipped: items.count - tools.count)
    }

    static func output(_ data: Data, id: String) throws -> Payload {
        guard let result = try result(data, id: id), result["inputRequests"] == nil else { throw Failure.invalid }
        let text: String
        if let structured = result["structuredContent"] as? [String: Any] {
            text = String(decoding: try JSONSerialization.data(withJSONObject: structured, options: [.sortedKeys]), as: UTF8.self)
        } else if let content = result["content"] as? [[String: Any]] {
            let parts = content.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
            guard !parts.isEmpty else { throw Failure.unsupported }
            text = parts.joined(separator: "\n")
        } else { throw Failure.invalid }
        guard text.utf8.count <= 65_536 else { throw Failure.limit }
        return Payload(text: text, failed: result["isError"] as? Bool == true)
    }
}
