import Foundation

final class DirectConnection: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        // A redirect could forward the conversation to another service.
        completionHandler(nil)
    }
}


enum NetworkClient {
    // Reuse connections without retaining cookies, credentials or response caches between profiles.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 75
        config.timeoutIntervalForResource = 300
        config.waitsForConnectivity = false
        return URLSession(configuration: config, delegate: DirectConnection(), delegateQueue: nil)
    }()

    static func data(_ request: URLRequest, kind: RetryPolicy.Kind,
                     observe: RetryObserver? = nil) async throws -> Data {
        try await RetryPolicy.perform(kind, observe: observe) {
            let (body, response) = try await session.data(for: request)
            try validate(response)
            return body
        }
    }

    // Only opening the request is retryable. Once accepted, the consumer owns the stream.
    static func open(_ request: URLRequest, observe: RetryObserver?) async throws -> (URLSession.AsyncBytes, URLResponse) {
        try await RetryPolicy.perform(.generation, observe: observe) {
            let (bytes, response) = try await session.bytes(for: request)
            do { try validate(response) }
            catch {
                bytes.task.cancel()
                throw error
            }
            return (bytes, response)
        }
    }

    // Never retry a creation request. A lost response can mean the write succeeded.
    static func createdNumber(_ request: URLRequest, status: Int = 201, key: String = "number") async throws -> Int {
        let bytes = try await createdData(request, status: status)
        guard let object = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let number = object[key] as? Int, number > 0 else { throw URLError(.cannotParseResponse) }
        return number
    }

    static func createdData(_ request: URLRequest, status: Int = 201) async throws -> Data {
        let (stream, response) = try await session.bytes(for: request)
        defer { stream.task.cancel() }
        guard let http = response as? HTTPURLResponse, http.statusCode == status else {
            throw URLError(.badServerResponse)
        }
        var bytes = Data()
        for try await byte in stream {
            guard bytes.count < 1048576 else { throw URLError(.dataLengthExceedsMaximum) }
            bytes.append(byte)
        }
        return bytes
    }

    // Keep the management key on the original HTTPS origin. Never retry a state change.
    static func management(_ request: URLRequest) async throws -> Data {
        let (stream, response) = try await session.bytes(for: request)
        defer { stream.task.cancel() }
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200...299).contains(http.statusCode) else { throw HTTPFailure(http) }
        var data = Data()
        for try await byte in stream {
            guard data.count < 2_097_152 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return data
    }

    // Device authorization reports pending and slow_down as OAuth errors on HTTP 400.
    static func deviceResponse(_ request: URLRequest) async throws -> Data {
        guard request.url?.absoluteString == "https://huggingface.co/oauth/token" else { throw URLError(.badURL) }
        let (body, response) = try await session.bytes(for: request)
        defer { body.task.cancel() }
        guard let http = response as? HTTPURLResponse, [200, 400].contains(http.statusCode) else { throw URLError(.badServerResponse) }
        var bytes = Data()
        for try await byte in body {
            guard bytes.count < 65536 else { throw URLError(.dataLengthExceedsMaximum) }
            bytes.append(byte)
        }
        if http.statusCode == 400 {
            guard let object = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                  object["error"] is String else { throw URLError(.cannotParseResponse) }
        }
        return bytes
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else { throw HTTPFailure(http) }
    }
}
