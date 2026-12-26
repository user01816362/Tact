import Foundation

struct ToolReview: Identifiable {
    let id = UUID()
    let agentName: String
    let operation: String
    let arguments: String
}

extension Workspace {
    @MainActor
    func agentRun(provider: Provider, history: [[String: String]], agent: Agent, conversation: UUID) async throws -> String {
        guard let url = provider.url else { throw Provider.Failure.configuration }
        let key = try provider.key()
        let tools = AgentTools(id: agent.id, base: root)
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var messages: [[String: Any]] = history
        var delegated = false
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
                        notify("Approval needed")
                        decision = continuation
                        let request = ToolReview(agentName: agent.name, operation: name, arguments: input)
                        review = request
                        presentation = .toolReview(request)
                    }
                }
                try Task.checkCancellation()
                let result: String
                if !allowed {
                    result = "Denied by user."
                } else if name == "delegate" {
                    let tasks = (args["tasks"] ?? "").components(separatedBy: "\n---\n").filter { !$0.isEmpty }
                    if !delegated, (1...3).contains(tasks.count) {
                        delegated = true
                        if let i = data.chats.firstIndex(where: { $0.id == conversation }),
                           let j = data.chats[i].turns.indices.last {
                            data.chats[i].turns[j].events = (data.chats[i].turns[j].events ?? []) + tasks.map { "Assigned · " + String($0.prefix(100)) }
                        }
                        result = try await provider.delegate(tasks)
                    } else {
                        result = "One delegation per turn, with one to three assignments."
                    }
                } else {
                    result = try await tools.execute(name, args: args)
                    if name == "remember" || name == "write_file" { filesRevision += 1 }
                }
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
        presentation = nil
        let pending = decision
        decision = nil
        pending?.resume(returning: allow)
    }
}
