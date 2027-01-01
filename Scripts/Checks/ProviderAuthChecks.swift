import Foundation

enum ProviderAuthChecks {
    static func verify() throws {
        let client = try ProxyClient(address: "https://proxy.example:8443", key: "management")
        for bad in ["http://proxy.example", "https://key@proxy.example", "https://proxy.example/api", "https://proxy.example?host=other"] {
            precondition((try? ProxyClient(address: bad, key: "key")) == nil)
        }
        let start = try client.request(.start("antigravity"))
        precondition(start.httpMethod == "POST" && start.url?.path == "/v8/management/oauth/auth-url")
        precondition(start.url?.port == 8443 && start.value(forHTTPHeaderField: "Authorization") == "Bearer management")
        precondition((try? client.request(.start("../other"))) == nil)
        let targeted = try client.request(.start("codex", target: "account"))
        let renewal = try client.request(.renew("file", "account"))
        let live = try client.request(.quota("quota-plugin", "account"))
        let decoder = JSONDecoder()
        let targetFields = try decoder.decode([String: String].self, from: targeted.httpBody ?? Data())
        let renewalFields = try decoder.decode([String: String].self, from: renewal.httpBody ?? Data())
        precondition(targetFields == ["auth_index": "account"])
        precondition(renewalFields == ["name": "file", "auth_index": "account"])
        precondition(live.url?.path == "/v8/management/plugins/quota-plugin/quota" && live.httpMethod == "POST")
        precondition((try? client.request(.quota("..", "account"))) == nil)
        let quota = try decoder.decode(ProxyQuota.self, from: Data(#"{"groups":[{"buckets":[{"remainingFraction":0.8},{"remainingFraction":-1},{}]}]}"#.utf8))
        let buckets = quota.groups?.first?.buckets
        precondition(buckets?.count == 3 && buckets?[0].remaining == 0.8)
        precondition(buckets?[1].remaining == nil && buckets?[2].remaining == nil)
        let callback = try client.request(.submit("antigravity", "nonce", "one-time"))
        precondition(callback.value(forHTTPHeaderField: "Authorization") == nil && callback.url?.query == nil)
        let payload = try JSONDecoder().decode([String: String].self, from: callback.httpBody ?? Data())
        precondition(payload == ["provider":"antigravity", "state":"nonce", "code":"one-time"])
        let cancel = try client.request(.cancel("nonce"))
        precondition(cancel.httpMethod == "DELETE" && cancel.url?.query == "state=nonce")
        let redirect = "http://localhost:5555/oauth-callback"
        let url = URL(string: "https://identity.example/auth")!.appending(queryItems: [
            .init(name: "state", value: "nonce"), .init(name: "redirect_uri", value: redirect)
        ])
        let challenge = ProxyChallenge(url: url, state: "nonce", flow: nil, user_code: nil, expires_in: 300)
        precondition(challenge.valid && challenge.loopback?.absoluteString == redirect)
        precondition(!ProxyChallenge(url: url, state: "nonce", flow: nil, user_code: nil, expires_in: 0).valid)
        precondition(!ProxyChallenge(url: url, state: "wrong", flow: nil, user_code: nil, expires_in: 100).valid)
        let valid = redirect + "?state=nonce&code=ok"
        precondition(challenge.code(from: valid) == "ok")
        let invalid = [valid + "&code=two", valid + "&state=nonce", valid + "&error=denied",
                       valid + "#other", valid.replacingOccurrences(of: "nonce", with: "no"),
                       valid.replacingOccurrences(of: "localhost", with: "other.example"),
                       valid.replacingOccurrences(of: "5555", with: "6000"),
                       valid.replacingOccurrences(of: "oauth-callback", with: "other")]
        for item in invalid { precondition(challenge.code(from: item) == nil) }
        let target = URL(string: redirect)!
        let request = "GET /oauth-callback?state=nonce&code=ok HTTP/1.1\r\nHost: localhost:5555\r\n\r\n"
        precondition(CallbackRequest.parse(Data(request.utf8), target: target) == valid)
        let wrong = request.replacingOccurrences(of: "localhost", with: "example.org")
        precondition(CallbackRequest.parse(Data(wrong.utf8), target: target) == nil)
        precondition(CallbackRequest.parse(Data(request.utf8.prefix(18)), target: target) == nil)
        let login = OpenRouterLogin()
        let result = login.callback.absoluteString + "?code=abc"
        precondition(login.returnedCode(result) == "abc" && OpenRouterLogin().returnedCode(result) == nil)
        precondition(login.returnedCode(result + "&code=dup") == nil)
        let sample = Data(#"{"files":[{"provider":"test","quota":{"signals":{"remaining":"10"}},"cooldowns":[{"model_key":"demo","remaining_seconds":45}]}]}"#.utf8)
        let report = try JSONDecoder().decode(ProxyAccounts.self, from: sample)
        let received = Date()
        precondition(report.files.first?.cooldowns?.first?.deadline(received: received) == received.addingTimeInterval(45))
        precondition(report.files.first?.quota?.signals?["remaining"] == "10")
        let adopting = try decoder.decode(ProxyStatus.self, from: Data(#"{"status":"ok","saved":true,"adopted":false}"#.utf8))
        precondition(adopting.awaitingAdoption && !adopting.ready)
        let blocked = try decoder.decode(ProxyStatus.self, from: Data(#"{"status":"ok","saved":true,"adopted":true,"quota_blocked":true}"#.utf8))
        precondition(!blocked.awaitingAdoption && blocked.ready && blocked.quota_blocked == true)
        for value in [#"{"status":"wait"}"#, #"{"status":"ok","saved":false}"#, #"{"status":"ok","adopted":false}"#] {
            let status = try JSONDecoder().decode(ProxyStatus.self, from: Data(value.utf8))
            precondition(!status.ready)
        }
    }
}
