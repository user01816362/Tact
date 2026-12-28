import Foundation

struct MCPClient: Sendable {
    let endpoint: String
    let token: String

    struct Catalog: Sendable {
        let tools: [PluginServer.Tool]
        let skipped: Int
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 90
        return URLSession(configuration: config, delegate: DirectConnection(), delegateQueue: nil)
    }()

    func discover() async throws -> Catalog {
        var cursor: String?
        var seen = Set<String>()
        var tools = [PluginServer.Tool]()
        var names = Set<String>()
        var skipped = 0
        repeat {
            try Task.checkCancellation()
            let id = UUID().uuidString
            let request = try MCPProtocol.request(id: id, endpoint: endpoint, token: token, cursor: cursor)
            let data = try await response(to: request, id: id)
            let page = try MCPProtocol.page(data, id: id)
            skipped += page.skipped
            guard tools.count + page.tools.count + skipped <= MCPProtocol.maximumTools else {
                throw MCPProtocol.Failure.limit
            }
            for tool in page.tools {
                guard names.insert(tool.name).inserted else { throw MCPProtocol.Failure.invalid }
                tools.append(tool)
            }
            cursor = page.cursor
            if let cursor, seen.count >= 15 || !seen.insert(cursor).inserted { throw MCPProtocol.Failure.limit }
        } while cursor != nil
        return Catalog(tools: tools, skipped: skipped)
    }

    func call(_ tool: PluginServer.Tool, arguments: String) async throws -> MCPProtocol.Payload {
        try Task.checkCancellation()
        let id = UUID().uuidString
        let request = try MCPProtocol.request(id: id, endpoint: endpoint, token: token, tool: tool, arguments: arguments)
        return try MCPProtocol.output(await response(to: request, id: id), id: id)
    }

    private func response(to request: URLRequest, id: String) async throws -> Data {
        // A disconnected tools/call may already have committed a change. Never replay it.
        let (bytes, response) = try await Self.session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse else { throw MCPProtocol.Failure.invalid }
        switch http.statusCode {
        case 200: break
        case 401, 403: throw MCPProtocol.Failure.denied
        case 400, 404, 406: throw MCPProtocol.Failure.unsupported
        default: throw MCPProtocol.Failure.unavailable
        }
        guard response.expectedContentLength <= MCPProtocol.maximumBytes else { throw MCPProtocol.Failure.limit }
        var stream = MCPEventReader(id: id)
        var body = Data()
        let events = response.mimeType == "text/event-stream"
        guard events || response.mimeType == "application/json" else { throw MCPProtocol.Failure.invalid }
        for try await byte in bytes {
            guard body.count < MCPProtocol.maximumBytes else { throw MCPProtocol.Failure.limit }
            body.append(byte)
            if events, let result = try stream.append(byte) { return result }
        }
        guard !events else { throw MCPProtocol.Failure.invalid }
        return body
    }
}
