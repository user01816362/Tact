import Foundation

struct ImageAttachment: Identifiable, Sendable {
    var id = UUID()
    let jpeg: Data
}

extension Provider {
    func payload(history: [[String: String]], images: [ImageAttachment] = [],
                 recovery: RunRecovery? = nil, tools: [ToolSpec] = [], stream: Bool = true) throws -> Data {
        var messages: [[String: Any]] = recovery?.messages(after: history) ?? history
        if !images.isEmpty {
            guard selectedModel?.allowsImages != false, let index = history.indices.last,
                  history[index]["role"] == "user", images.count <= 3 else { throw Failure.configuration }
            var parts: [[String: Any]] = []
            if let prompt = history[index]["content"], !prompt.isEmpty {
                parts.append(["type": "text", "text": prompt])
            }
            for image in images {
                guard !image.jpeg.isEmpty, image.jpeg.count <= 3_145_728 else { throw Failure.limit }
                let url = "data:image/jpeg;base64," + image.jpeg.base64EncodedString()
                parts.append(["type": "image_url", "image_url": ["url": url]])
            }
            messages[index]["content"] = parts
        }
        var body: [String: Any] = ["model": model, "messages": messages, "stream": stream]
        if !tools.isEmpty { body["tools"] = tools.map(\.definition) }
        applyOptions(to: &body)
        let result = try JSONSerialization.data(withJSONObject: body, options: .withoutEscapingSlashes)
        guard result.count <= (images.isEmpty ? 4_194_304 : 16_777_216) else { throw Failure.limit }
        return result
    }
}
