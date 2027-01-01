import Foundation

struct ProxyChallenge: Decodable, Sendable {
    let url: URL
    let state: String
    let flow: String?
    let user_code: String?
    let expires_in: Int?

    var valid: Bool {
        guard url.scheme == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.fragment == nil, url.absoluteString.utf8.count <= 16384,
              (1...512).contains(state.utf8.count), state.utf8.allSatisfy({ (33...126).contains($0) }),
              (1...3600).contains(expires_in ?? 600), (user_code?.count ?? 0) <= 128 else { return false }
        let states = parameters.filter { $0.name == "state" }
        return states.isEmpty || (states.count == 1 && states.first?.value == state)
    }

    private var parameters: [URLQueryItem] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    }

    var redirect: URL? {
        let values = parameters.filter { $0.name == "redirect_uri" }
        guard flow != "device", values.count == 1, let raw = values.first?.value,
              let target = URL(string: raw, encodingInvalidCharacters: false),
              target.user == nil, target.password == nil, target.fragment == nil,
              target.query == nil, !target.path.isEmpty else { return nil }
        return target
    }

    var loopback: URL? {
        guard let target = redirect, target.scheme == "http", let host = target.host,
              ["localhost", "127.0.0.1"].contains(host), let port = target.port,
              (1024...65535).contains(port) else { return nil }
        return target
    }

    // Only send a code for the exact callback address and the current proxy transaction.
    func code(from input: String) -> String? {
        guard valid, let target = redirect, target.scheme == "https" || loopback != nil,
              input.utf8.count <= 16384,
              let callback = URLComponents(string: input, encodingInvalidCharacters: false),
              callback.fragment == nil, callback.user == nil, callback.password == nil,
              callback.scheme == target.scheme, callback.host == target.host, callback.port == target.port,
              callback.percentEncodedPath == target.path(percentEncoded: true),
              let items = callback.queryItems, !items.contains(where: { $0.name == "error" }) else { return nil }
        let states = items.filter { $0.name == "state" }
        let codes = items.filter { $0.name == "code" }
        guard states.count == 1, states.first?.value == state, codes.count == 1,
              let code = codes.first?.value, (1...8192).contains(code.utf8.count),
              code.utf8.allSatisfy({ (33...126).contains($0) }) else { return nil }
        return code
    }
}

struct ProxyStatus: Decodable {
    let status: String
    let saved: Bool?
    let adopted: Bool?
    let requires_sign_in: Bool?
    let quota_blocked: Bool?
    let adoption_error: String?

    // The server can persist a grant before its running process adopts it.
    var awaitingAdoption: Bool {
        status == "ok" && saved == true && adopted == false && adoption_error == nil && requires_sign_in != true
    }
    var ready: Bool { status == "ok" && saved != false && adopted != false && requires_sign_in != true }
}
