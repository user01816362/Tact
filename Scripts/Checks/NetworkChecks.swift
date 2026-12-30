import Foundation

enum NetworkChecks {
    static func verify() async throws {
        try await registryPages()
        try await retries()
        try streams()
        try recovery()
        print("Retry, cancellation, stream assembly and recovery checks passed")
    }

    private static func registryPages() async throws {
        let base = URL(string: "https://hub.docker.com/v2/search/repositories/?query=linux")!
        for end in [nil, "", "  "] as [String?] {
            let result: RegistryResults<Int> = try await RegistryHTTP.collect(from: base) { url in
                url == base ? ([1], "?page=2") : ([2], end)
            }
            precondition(result.items == [1, 2] && !result.partial)
        }
        for link in [base.absoluteString, "https://other.invalid/", "/wrong", "https://hub.docker.com:8080/v2/search/repositories/"] {
            let result: RegistryResults<Int> = try await RegistryHTTP.collect(from: base) { url in
                precondition(url == base)
                return ([1], link)
            }
            precondition(result.items == [1] && result.partial)
        }
        let interrupted: RegistryResults<Int> = try await RegistryHTTP.collect(from: base) { url in
            guard url == base else { throw URLError(.timedOut) }
            return ([1], "?page=2")
        }
        precondition(interrupted.items == [1] && interrupted.partial)
    }

    private static func retries() async throws {
        let url = URL(string: "https://example.invalid")!
        func failure(_ code: Int, _ headers: [String: String] = [:]) -> HTTPFailure {
            HTTPFailure(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: headers)!,
                        now: Date(timeIntervalSince1970: 0))
        }
        func delay(_ error: Error, _ kind: RetryPolicy.Kind = .generation, waited: Double = 0) -> Double? {
            RetryPolicy.delay(for: error, kind: kind, retries: 0, waited: waited, jitter: 0)
        }
        precondition(delay(failure(429, ["Retry-After": "4", "retry-after-ms": "1300"])) == 4)
        precondition(delay(failure(503, ["Retry-After": "Thu, 01 Jan 1970 00:00:12 GMT"])) == 12)
        precondition(delay(failure(429, ["retry-after-ms": "1250"])) == 1.25)
        precondition(delay(failure(429, ["Retry-After": "61"])) == nil)
        precondition(delay(failure(503, ["x-should-retry": "false"])) == nil)
        precondition(delay(failure(429, ["Retry-After": "30"]), waited: 40) == nil)
        precondition(delay(failure(401)) == nil && delay(failure(403)) == nil)
        precondition(delay(failure(502)) == nil && delay(failure(502), .read) != nil)
        precondition(delay(URLError(.secureConnectionFailed), .read) == nil)
        precondition(delay(URLError(.timedOut)) == nil && delay(URLError(.networkConnectionLost)) == nil)
        precondition(delay(URLError(.notConnectedToInternet)) != nil)
        precondition(delay(failure(503), .delivery) == nil)
        var attempts = 0
        let value: Int = try await RetryPolicy.perform(.generation, sleep: { _ in }) {
            attempts += 1
            if attempts < 3 { throw URLError(.cannotConnectToHost) }
            return 42
        }
        precondition(attempts == 3 && value == 42)
        attempts = 0
        do {
            try await RetryPolicy.perform(.read, sleep: { _ in }) { () throws -> Void in
                attempts += 1
                throw URLError(.timedOut)
            }
            fatalError("Retry cap ignored")
        } catch is URLError { precondition(attempts == RetryPolicy.maximumRetries + 1) }
        attempts = 0
        do {
            try await RetryPolicy.perform(.read, sleep: { _ in throw CancellationError() }) { () throws -> Void in
                attempts += 1
                throw URLError(.timedOut)
            }
            fatalError("Retried a cancelled wait")
        } catch is CancellationError { precondition(attempts == 1) }
    }

    private static func streams() throws {
        var buffer = CompletionBuffer()
        let start = #"{"choices":[{"delta":{"content":"Look","tool_calls":[{"index":1,"id":"b","function":{"name":"list_files","arguments":"{}"}},{"index":0,"id":"a","function":{"name":"read_file","arguments":"{\"name\":"}}]}}]}"#
        let end = #"{"choices":[{"delta":{"content":"ing","tool_calls":[{"index":0,"function":{"arguments":"\"Hello.swift\"}"}}]},"finish_reason":"tool_calls"}]}"#
        _ = try buffer.consume(Data(start.utf8))
        do {
            _ = try buffer.finish(done: false)
            fatalError("Incomplete stream executed")
        } catch Provider.Failure.incomplete {}
        _ = try buffer.consume(Data(end.utf8))
        do {
            _ = try buffer.finish(done: false)
            fatalError("Accepted a tool batch without the stream terminator")
        } catch Provider.Failure.incomplete {}
        let response = try buffer.finish(done: true)
        precondition(response.content == "Looking")
        precondition(response.calls.map(\.id) == ["a", "b"])
        precondition(response.calls.first?.arguments["name"] == "Hello.swift")
        var plain = CompletionBuffer()
        _ = try plain.consume(Data(#"{"choices":[{"message":{"content":"Answer"}}]}"#.utf8))
        let reply = try plain.finish(done: false)
        precondition(reply.content == "Answer" && reply.calls.isEmpty)
        var truncated = CompletionBuffer()
        _ = try truncated.consume(Data(#"{"choices":[{"delta":{"content":"partial"},"finish_reason":"length"}]}"#.utf8))
        do {
            _ = try truncated.finish(done: true)
            fatalError("Accepted truncated output")
        } catch Provider.Failure.limit {}
    }

    private static func recovery() throws {
        let action = RunRecovery.Exchange.Result(id: "first", operation: "remember", input: #"{"text":"a"}"#, output: "Saved")
        let state = RunRecovery(endpoint: "https://example.invalid", exchanges: [.init(content: "Saving", actions: [action])])
        let roundTrip = try JSONDecoder().decode(RunRecovery.self, from: JSONEncoder().encode(state))
        precondition(roundTrip.prefix == "Saving\n\n")
        precondition(roundTrip.messages(after: []).last?["tool_call_id"] as? String == "first")
        for id in ["first", "newID"] {
            do {
                try roundTrip.validate([.init(id: id, operation: "remember", input: action.input, arguments: ["text": "a"])])
                fatalError("Duplicate write accepted")
            } catch Provider.Failure.duplicate {}
        }
    }
}
