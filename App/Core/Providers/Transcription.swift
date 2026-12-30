import Foundation

struct Transcription: Codable, Equatable {
    let endpoint: String
    let model: String
    var serviceID: UUID?
    var name: String?
    var requiresKey: Bool?

    var validModel: Bool {
        (1...256).contains(model.utf8.count) && !model.contains(where: { $0.isNewline })
            && !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func credentialStore(profile: UUID) -> Provider? {
        guard let serviceID else { return nil }
        // Separate Keychain accounts even if the chat and speech URLs coincide.
        return Provider(namespace: profile, endpoint: "speech|\(serviceID)|\(endpoint)")
    }

    var destination: URL? {
        guard let url = Provider.secureURL(endpoint) else { return nil }
        if serviceID != nil { return url }
        guard url.path.hasSuffix("/chat/completions") else { return nil }
        return url.deletingLastPathComponent().deletingLastPathComponent().appending(path: "audio/transcriptions")
    }

    func request(audio: Data, token: String) throws -> URLRequest {
        guard let destination, validModel, !audio.isEmpty, audio.count <= 4_194_304,
              !token.contains(where: { $0.isNewline }),
              !token.isEmpty || (serviceID != nil && requiresKey == false) else {
            throw Provider.Failure.configuration
        }
        let boundary = UUID().uuidString
        var request = URLRequest(url: destination)
        request.httpMethod = "POST"
        if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"model\"\r\n\r\n\(model)\r\n".utf8)
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"voice.m4a\"\r\n".utf8))
        body.append(Data("Content-Type: audio/mp4\r\n\r\n".utf8))
        body.append(audio)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body
        return request
    }

    func transcript(audio: Data, token: String) async throws -> String {
        let request = try request(audio: audio, token: token)
        try Task.checkCancellation()
        let data = try await NetworkClient.data(request, kind: .delivery)
        struct Reply: Decodable { let text: String }
        guard data.count <= 1_048_576, let reply = try? JSONDecoder().decode(Reply.self, from: data),
              !reply.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Provider.Failure.incomplete }
        return reply.text
    }
}
