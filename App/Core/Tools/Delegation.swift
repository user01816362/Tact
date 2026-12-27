import Foundation

extension Provider {
    private struct Completion: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String }
            let message: Message
        }
        let choices: [Choice]
    }

    private func child(_ assignment: String) async throws -> String {
        guard let url else { throw Failure.configuration }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer " + (try key()), forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "messages": [
                ["role": "system", "content": "Complete the assigned part of a larger task. You have no tools or access to the parent chat. Return a concise answer and identify any missing evidence."],
                ["role": "user", "content": assignment]
            ]
        ])
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (body, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure.http(status) }
        let answer = try JSONDecoder().decode(Completion.self, from: body)
        guard let result = answer.choices.first?.message.content else { throw Failure.incomplete }
        return String(result.prefix(12000))
    }

    @MainActor
    func delegate(_ assignments: [String], progress: (Int, ToolStep.State) -> Void) async throws -> String {
        try await withThrowingTaskGroup(of: (Int, Result<String, Error>).self) { group in
            for (index, assignment) in assignments.enumerated() {
                group.addTask {
                    try Task.checkCancellation()
                    do { return (index, .success(try await child(assignment))) }
                    catch { return (index, .failure(error)) }
                }
            }
            var ordered = Array(repeating: "", count: assignments.count)
            for try await (index, answer) in group {
                switch answer {
                case .success(let text):
                    progress(index, .completed)
                    ordered[index] = "Agent \(index + 1)\n\(text)"
                case .failure(let error):
                    progress(index, Task.isCancelled ? .stopped : .failed)
                    throw error
                }
            }
            return ordered.joined(separator: "\n\n")
        }
    }
}
