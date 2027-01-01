import Foundation

struct ModelReply: Sendable {
    struct Call: Sendable {
        let id: String
        let operation: String
        let input: String
        let arguments: [String: String]
    }

    let content: String
    let calls: [Call]
    var usage: TokenUsage?
}

// A provider can split a single tool's JSON across many events and interleave calls by index.
struct CompletionBuffer {
    private struct Envelope: Decodable {
        struct Choice: Decodable {
            struct Part: Decodable {
                struct Tool: Decodable {
                    struct Function: Decodable {
                        let name: String?
                        let arguments: String?
                    }
                    let index: Int?
                    let id: String?
                    let function: Function?
                }
                let content: String?
                let tool_calls: [Tool]?
            }
            let index: Int?
            let message: Part?
            let delta: Part?
            let finish_reason: String?
        }
        let choices: [Choice]
    }

    private struct Pending {
        var id = ""
        var name = ""
        var input = ""
    }

    private var text = ""
    private var bytes = 0
    private var usage: TokenUsage?
    private var pending: [Int: Pending] = [:]
    var preparingCount: Int { pending.count }
    private var reason: String?
    private(set) var reasoningActive = false
    private(set) var receivedMessage = false

    mutating func consume(_ data: Data) throws -> String {
        bytes += data.count
        guard bytes <= 16_777_216 else { throw Provider.Failure.limit }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            throw Provider.Failure.incomplete
        }
        // Streaming services can send usage in an empty choices chunk after finish_reason.
        if data.range(of: Data(#""usage""#.utf8)) != nil,
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let metrics = object["usage"] as? [String: Any], let report = TokenUsage.decode(metrics) {
            usage = report
        }
        guard let choice = envelope.choices.first(where: { ($0.index ?? 0) == 0 }) else { return "" }
        guard reason == nil && !receivedMessage else { throw Provider.Failure.incomplete }
        receivedMessage = choice.message != nil
        reason = choice.finish_reason
        let part = choice.delta ?? choice.message
        let addition = part?.content ?? ""
        // Retain only a phase transition. Private reasoning never enters the transcript.
        if !addition.isEmpty || part?.tool_calls != nil || reason != nil {
            reasoningActive = false
        } else if data.range(of: Data("reasoning".utf8)) != nil,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = root["choices"] as? [[String: Any]],
                  let delta = choices.first(where: { ($0["index"] as? Int ?? 0) == 0 })?["delta"] as? [String: Any],
                  ["reasoning", "reasoning_content", "reasoning_details"].contains(where: {
                      (delta[$0] as? String)?.isEmpty == false || (delta[$0] as? [Any])?.isEmpty == false
                  }) {
            reasoningActive = true
        }
        text += addition
        for (offset, fragment) in (part?.tool_calls ?? []).enumerated() {
            guard let index = fragment.index ?? (receivedMessage ? offset : nil), (0..<8).contains(index) else {
                throw Provider.Failure.incomplete
            }
            if let id = fragment.id, !id.isEmpty {
                let previous = pending[index]?.id ?? ""
                guard previous.isEmpty || previous == id else { throw Provider.Failure.incomplete }
                pending[index, default: Pending()].id = id
            }
            pending[index, default: Pending()].name += fragment.function?.name ?? ""
            pending[index, default: Pending()].input += fragment.function?.arguments ?? ""
        }
        return addition
    }

    func finish(done: Bool) throws -> ModelReply {
        guard done || receivedMessage || reason == "stop" || reason == "tool_calls" else {
            throw Provider.Failure.incomplete
        }
        if reason == "length" { throw Provider.Failure.limit }
        if let reason, reason != "stop" && reason != "tool_calls" { throw Provider.Failure.incomplete }
        guard !pending.isEmpty else {
            guard !text.isEmpty, reason != "tool_calls" else { throw Provider.Failure.incomplete }
            return ModelReply(content: text, calls: [], usage: usage)
        }
        // A truncated or malformed batch must never execute even its first action.
        guard done || receivedMessage,
              reason == "tool_calls" || (receivedMessage && reason == nil) else { throw Provider.Failure.incomplete }
        var seen = Set<String>()
        var calls: [ModelReply.Call] = []
        for index in 0..<pending.count {
            guard let call = pending[index], !call.id.isEmpty, !call.name.isEmpty,
                  call.id.utf8.count <= 512, call.name.utf8.count <= 96,
                  call.input.utf8.count <= 524_288,
                  let arguments = try? JSONDecoder().decode([String: String].self, from: Data(call.input.utf8))
            else { throw Provider.Failure.incomplete }
            guard seen.insert(call.id).inserted else { throw Provider.Failure.duplicate }
            calls.append(.init(id: call.id, operation: call.name, input: call.input, arguments: arguments))
        }
        return ModelReply(content: text, calls: calls, usage: usage)
    }
}
