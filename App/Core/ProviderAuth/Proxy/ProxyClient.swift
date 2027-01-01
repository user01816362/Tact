import Foundation

struct ProxyClient: Sendable {
    let origin: URL
    private let key: String

    init(address: String, key: String) throws {
        guard let url = Provider.secureURL(address), url.path.isEmpty || url.path == "/",
              (1...8192).contains(key.utf8.count), key.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw Provider.Failure.configuration
        }
        origin = url
        self.key = key
    }

    func isManagementKey(_ value: String) -> Bool { key == value }

    enum Operation {
        case quota(String, String)
        case start(String, target: String? = nil), renew(String, String), status(String), submit(String, String, String), cancel(String), accounts
    }

    func request(_ operation: Operation) throws -> URLRequest {
        let path: String
        var query: [URLQueryItem] = []
        var body: [String: String]?
        var method = "GET"
        switch operation {
        case .start(let provider, let target):
            guard provider.wholeMatch(of: #/[a-zA-Z0-9._-]{1,96}/#) != nil else { throw Provider.Failure.configuration }
            path = "oauth/auth-url"
            method = "POST"
            query = [.init(name: "provider", value: provider)]
            if let target { body = ["auth_index": target] }
        case .quota(let plugin, let index):
            guard plugin.wholeMatch(of: #/[a-zA-Z0-9_-][a-zA-Z0-9._-]{0,127}/#) != nil,
                  !index.isEmpty else { throw Provider.Failure.configuration }
            path = "plugins/" + plugin + "/quota"
            method = "POST"
            body = ["auth_index": index]
        case .renew(let name, let index):
            guard !name.isEmpty, !index.isEmpty else { throw Provider.Failure.configuration }
            path = "credentials/refresh"
            method = "POST"
            body = ["name": name, "auth_index": index]
        case .status(let state):
            path = "oauth/status"
            query = [.init(name: "state", value: state)]
        case .submit(let provider, let state, let code):
            path = "oauth/callback"
            method = "POST"
            body = ["provider": provider, "state": state, "code": code]
        case .cancel(let state):
            path = "oauth/session"
            method = "DELETE"
            query = [.init(name: "state", value: state)]
        case .accounts: path = "credentials"
        }
        var url = origin.appending(path: "v8/management/" + path)
        if !query.isEmpty { url = url.appending(queryItems: query) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = method
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if case .submit = operation { return request }
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        return request
    }

    func send(_ operation: Operation) async throws -> Data {
        try await NetworkClient.management(request(operation))
    }

    func read<T: Decodable>(_ operation: Operation, as type: T.Type) async throws -> T {
        let bytes = try await send(operation)
        return try JSONDecoder().decode(type, from: bytes)
    }
}
