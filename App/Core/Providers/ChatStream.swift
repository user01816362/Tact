import Foundation

extension Provider {
    func request(body: Data) throws -> URLRequest {
        let token = try key()
        guard let url, !model.isEmpty, !token.isEmpty else { throw Failure.configuration }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }

    @discardableResult
    func stream(_ messages: [[String: String]], images: [ImageAttachment] = [], observe: RetryObserver? = nil, reasoning: (@Sendable (Bool) async -> Void)? = nil,
                receive: @Sendable (String) async -> Void) async throws -> TokenUsage? {
        let body = try payload(history: messages, images: images)
        let result = try await completion(body, observe: observe, reasoning: reasoning, receive: receive)
        guard result.calls.isEmpty else { throw Failure.incomplete }
        return result.usage
    }

    func completion(_ body: Data, observe: RetryObserver?,
                    reasoning: (@Sendable (Bool) async -> Void)? = nil, preparing: (@Sendable (Int) async -> Void)? = nil,
                    receive: @Sendable (String) async -> Void) async throws -> ModelReply {
        let request = try request(body: body)
        let (bytes, response) = try await NetworkClient.open(request, observe: observe)
        defer { bytes.task.cancel() }
        return try await Self.readReply(bytes.lines, mimeType: response.mimeType, reasoning: reasoning, preparing: preparing, receive: receive)
    }

    static func readReply<Lines: AsyncSequence>(_ lines: Lines, mimeType: String?,
                                                  reasoning: (@Sendable (Bool) async -> Void)? = nil, preparing: (@Sendable (Int) async -> Void)? = nil,
                                                  receive: @Sendable (String) async -> Void) async throws -> ModelReply
    where Lines.Element == String {
        var buffer = CompletionBuffer()
        var batch = ""
        var lastFlush = ContinuousClock.now
        var done = false
        var json = ""
        var streaming = false
        let isJSON = mimeType?.lowercased().contains("json") == true
        do {
            for try await line in lines {
                try Task.checkCancellation()
                if isJSON || !json.isEmpty || line.hasPrefix("{") {
                    guard !streaming else { throw Failure.incomplete }
                    json += line + "\n"
                    guard json.utf8.count <= 16_777_216 else { throw Failure.limit }
                    continue
                }
                guard line.hasPrefix("data:") else { continue }
                streaming = true
                let value = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                if value == "[DONE]" { done = true; break }
                if value.isEmpty { continue }
                let thinking = buffer.reasoningActive
                let count = buffer.preparingCount
                batch += try buffer.consume(Data(value.utf8))
                if thinking != buffer.reasoningActive { await reasoning?(buffer.reasoningActive) }
                if buffer.preparingCount != count { await preparing?(buffer.preparingCount) }
                if !batch.isEmpty && (batch.utf8.count >= 1024 || ContinuousClock.now - lastFlush >= .milliseconds(50)) {
                    await receive(batch)
                    batch = ""
                    lastFlush = .now
                }
            }
            if !json.isEmpty { batch += try buffer.consume(Data(json.utf8)) }
            try Task.checkCancellation()
        } catch {
            if !batch.isEmpty && !Task.isCancelled { await receive(batch) }
            throw error
        }
        if !batch.isEmpty { await receive(batch) }
        try Task.checkCancellation()
        return try buffer.finish(done: done)
    }
}
