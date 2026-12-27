import Foundation

enum BotDelivery {
    enum Issue: Error { case tooLong, unconfirmed }
    static let sent = "Sent"
    static let maximumParts = 8
    static let partSize = 4_000

    // Measure conservatively in UTF-16, keeping emoji sequences and combining marks intact.
    static func parts(_ reply: String) throws -> [String] {
        var parts: [String] = []
        var part = ""
        var length = 0
        for character in reply {
            let size = character.utf16.count
            guard size <= partSize else { throw Issue.tooLong }
            if length + size > partSize {
                parts.append(part)
                guard parts.count < maximumParts else { throw Issue.tooLong }
                part = ""
                length = 0
            }
            part.append(character)
            length += size
        }
        if !part.isEmpty { parts.append(part) }
        guard !parts.isEmpty else { throw Provider.Failure.incomplete }
        return parts
    }

    @MainActor
    static func deliver(_ reply: String,
                        pause: () async throws -> Void = { try await Task.sleep(for: .seconds(1)) },
                        record: (String) throws -> Void,
                        send: (String) async throws -> Void) async throws {
        let messages: [String]
        do { messages = try parts(reply) }
        catch Issue.tooLong {
            try record("Too long to send. Copy the full reply here.")
            throw Issue.tooLong
        }
        for (index, text) in messages.enumerated() {
            if index > 0 { try await pause() }
            try Task.checkCancellation()
            let progress = messages.count == 1 ? "Delivery unconfirmed" :
                "\(index) of \(messages.count) sent. Part \(index + 1) unconfirmed."
            // Persist the uncertainty before the side effect, including on a forced quit.
            try record(progress)
            do { try await send(text) }
            catch { throw Issue.unconfirmed }
            let confirmed = index + 1
            try record(confirmed == messages.count ? sent : "\(confirmed) of \(messages.count) sent")
        }
    }
}
