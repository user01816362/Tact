import Foundation

struct RetryNotice: Sendable {
    let attempt: Int
    let reason: String
    let until: Date
}

typealias RetryObserver = @MainActor @Sendable (RetryNotice?) -> Void

enum RetryPolicy {
    // A generation can incur charges. A delivery can become visible to other people.
    enum Kind: Sendable { case read, generation, delivery }
    static let maximumRetries = 3
    static let waitBudget: TimeInterval = 60

    static func delay(for error: Error, kind: Kind, retries: Int, waited: TimeInterval,
                      jitter: Double = .random(in: 0...0.5)) -> TimeInterval? {
        guard retries < maximumRetries, kind != .delivery else { return nil }
        let delay: Double
        if let failure = error as? HTTPFailure {
            guard !failure.retryForbidden else { return nil }
            switch failure.code {
            case 408, 429, 503: break
            case 500, 502, 504: guard kind == .read else { return nil }
            default: return nil
            }
            delay = max(pow(2.0, Double(retries)), failure.retryAfter ?? 0)
        } else if let network = error as? URLError {
            switch network.code {
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                delay = 3 * pow(2.0, Double(retries))
            case .timedOut, .networkConnectionLost:
                guard kind == .read else { return nil }
                delay = pow(2.0, Double(retries))
            default: return nil
            }
        } else {
            return nil
        }
        let remaining = waitBudget - waited
        guard delay.isFinite, delay <= remaining else { return nil }
        return min(remaining, delay + jitter)
    }

    static func perform<Value>(
        _ kind: Kind,
        observe: RetryObserver? = nil,
        sleep: (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) },
        attempt: () async throws -> Value
    ) async throws -> Value {
        var count = 0
        var waited: TimeInterval = 0
        while true {
            try Task.checkCancellation()
            do {
                let value = try await attempt()
                try Task.checkCancellation()
                return value
            } catch {
                try Task.checkCancellation()
                guard let pause = delay(for: error, kind: kind, retries: count, waited: waited) else { throw error }
                count += 1
                waited += pause
                let reason = (error as? HTTPFailure)?.reason ?? "Waiting for a connection"
                await observe?(RetryNotice(attempt: count, reason: reason, until: Date().addingTimeInterval(pause)))
                do { try await sleep(pause) }
                catch {
                    await observe?(nil)
                    throw error
                }
                await observe?(nil)
            }
        }
    }
}
