import Foundation

enum DeliveryChecks {
    @MainActor
    static func verify() async throws {
        let reply = String(repeating: "a", count: 3999) + "👨‍👧" + String(repeating: "é", count: 4000)
        let parts = try BotDelivery.parts(reply)
        precondition(parts.count == 3 && parts.joined() == reply)
        precondition(parts.allSatisfy { $0.utf16.count <= 4000 })
        var log = [String]()
        var sent = [String]()
        do {
            try await BotDelivery.deliver(reply, pause: {}, record: { log.append($0) }) { part in
                sent.append(part)
                if sent.count == 2 { throw URLError(.networkConnectionLost) }
            }
            fatalError("An uncertain send continued")
        } catch BotDelivery.Issue.unconfirmed {}
        precondition(sent == Array(parts.prefix(2)))
        precondition(log.last == "1 of 3 sent. Part 2 unconfirmed.")
        do {
            try await BotDelivery.deliver(reply, pause: {}, record: { _ in throw Provider.Failure.storage }) { _ in
                fatalError("Sent despite a failed checkpoint")
            }
            fatalError("Missing storage error")
        } catch Provider.Failure.storage {}
        do {
            _ = try BotDelivery.parts(String(repeating: "a", count: 32_001))
            fatalError("Oversized reply passed the send limit")
        } catch BotDelivery.Issue.tooLong {}
        try await BotDelivery.deliver("short", record: { log.append($0) }) { _ in }
        precondition(log.last == "Sent")
        print("Unicode splitting, interrupted delivery, size cap and storage checks passed")
    }
}
