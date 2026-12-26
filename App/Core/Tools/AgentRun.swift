import Foundation

struct ToolReview: Identifiable {
    let id = UUID()
    let operation: String
    let arguments: String
}

extension Workspace {
    @MainActor
    func agentRun(provider: Provider, history: [[String: String]], agent: Agent, conversation: UUID) async throws -> String {
        guard let url = provider.url else { throw Provider.Failure.configuration }
        let key = try provider.key()
        let tools = AgentTools(id: agent.id)
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var messages: [[String: Any]] = history
        for _ in 0..<10 {
            try Task.checkCancellation()
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: [
                "model": provider.model, "messages": messages, "tools": AgentTools.definitions
            ])
            let (body, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else { throw Provider.Failure.http(status) }
            guard let payload = try JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let choices = payload["choices"] as? [[String: Any]],
                  let message = choices.first?["message"] as? [String: Any] else { throw Provider.Failure.incomplete }
            guard let calls = message["tool_calls"] as? [[String: Any]], !calls.isEmpty else {
                guard let text = message["content"] as? String else { throw Provider.Failure.incomplete }
                return text
            }
            guard calls.count <= 8 else { throw Provider.Failure.incomplete }
            messages.append(message)
            for call in calls {
                try Task.checkCancellation()
                guard let callID = call["id"] as? String, let function = call["function"] as? [String: Any],
                      let name = function["name"] as? String, let input = function["arguments"] as? String,
                      let args = try? JSONDecoder().decode([String: String].self, from: Data(input.utf8)) else {
                    throw Provider.Failure.incomplete
                }
                let allowed: Bool
                if agent.access == .automatic {
                    allowed = true
                } else {
                    allowed = await withCheckedContinuation { continuation in
                        decision = continuation
                        review = ToolReview(operation: name, arguments: input)
                    }
                }
                try Task.checkCancellation()
                let result = allowed ? try tools.execute(name, args: args) : "Denied by user."
                if let i = data.chats.firstIndex(where: { $0.id == conversation }),
                   let j = data.chats[i].turns.indices.last {
                    data.chats[i].turns[j].events = (data.chats[i].turns[j].events ?? []) + [name + (allowed ? " · allowed" : " · denied")]
                    save()
                }
                messages.append(["role": "tool", "tool_call_id": callID, "content": result])
            }
        }
        throw Provider.Failure.incomplete
    }

    func decide(_ allow: Bool) {
        review = nil
        let pending = decision
        decision = nil
        pending?.resume(returning: allow)
    }
}
