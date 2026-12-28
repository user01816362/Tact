import Foundation

enum StreamChecks {
    private actor Transcript {
        var text = ""
        func append(_ fragment: String) { text += fragment }
    }

    static func verify() async throws {
        let partial = AsyncThrowingStream<String, Error> { stream in
            stream.yield(": keep-alive")
            stream.yield(#"data: {"choices":[{"delta":{"content":"in progress"}}]}"#)
            stream.finish(throwing: URLError(.networkConnectionLost))
        }
        let transcript = Transcript()
        do {
            _ = try await Provider.readReply(partial, mimeType: "text/event-stream") { chunk in
                await transcript.append(chunk)
            }
            fatalError("Lost connection accepted as a complete reply")
        } catch let error as URLError { precondition(error.code == .networkConnectionLost) }
        let saved = await transcript.text
        precondition(saved == "in progress")

        let complete = AsyncStream<String> { stream in
            stream.yield(#"data: {"choices":[{"delta":{"content":"One"}}]}"#)
            stream.yield(#"data: {"choices":[{"delta":{"content":" two"},"finish_reason":"stop"}]}"#)
            stream.yield(#"data: {"choices":[],"usage":{"prompt_tokens":37,"completion_tokens":5,"total_tokens":42,"completion_tokens_details":{"reasoning_tokens":2}}}"#)
            stream.yield("data: [DONE]")
            stream.finish()
        }
        let reply = try await Provider.readReply(complete, mimeType: "text/event-stream") { _ in }
        precondition(reply.usage?.total == 42 && reply.usage?.reasoning == 2)
        precondition(reply.content == "One two" && reply.calls.isEmpty)

        let json = AsyncStream<String> { stream in
            stream.yield(#"{"choices":["#)
            stream.yield(#"{"message":{"content":"No stream"},"finish_reason":"stop"}]}"#)
            stream.finish()
        }
        let plain = try await Provider.readReply(json, mimeType: "application/json") { _ in }
        precondition(plain.content == "No stream")
        print("Partial disconnect, stream framing and JSON fallback checks passed")
    }
}
