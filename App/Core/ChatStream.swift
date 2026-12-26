import Foundation

private final class DirectConnection: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        // A redirect could forward the conversation to another service.
        completionHandler(nil)
    }
}

extension Provider {
    private struct Chunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta
        }
        let choices: [Choice]
    }

    func stream(_ messages: [[String: String]], receive: @Sendable (String) async -> Void) async throws {
        let token = try key()
        guard let url, !model.isEmpty, !token.isEmpty else { throw Failure.configuration }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model, "stream": true, "messages": messages
        ])
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure.http(status) }
        let decoder = JSONDecoder()
        var received = false
        for try await line in bytes.lines where line.hasPrefix("data:") {
            try Task.checkCancellation()
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" && received { return }
            guard let chunk = try? decoder.decode(Chunk.self, from: Data(payload.utf8)) else {
                throw Failure.incomplete
            }
            if let text = chunk.choices.first?.delta.content, !text.isEmpty {
                received = true
                await receive(text)
            }
        }
        throw Failure.incomplete
    }
}
