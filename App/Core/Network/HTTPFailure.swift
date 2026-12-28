import Foundation

struct HTTPFailure: LocalizedError {
    let code: Int
    let retryAfter: TimeInterval?
    let retryForbidden: Bool

    init(_ response: HTTPURLResponse, now: Date = .now) {
        code = response.statusCode
        retryForbidden = response.value(forHTTPHeaderField: "x-should-retry")?
            .trimmingCharacters(in: .whitespaces).lowercased() == "false"
        let seconds = Self.seconds(response.value(forHTTPHeaderField: "Retry-After"), now: now)
        let milliseconds = Self.number(response.value(forHTTPHeaderField: "retry-after-ms")).map { $0 / 1000 }
        retryAfter = [seconds, milliseconds].compactMap { $0 }.max()
    }

    private static func number(_ input: String?) -> Double? {
        guard let input, let value = Double(input.trimmingCharacters(in: .whitespaces)),
              value.isFinite, value >= 0 else { return nil }
        return value
    }

    private static func seconds(_ input: String?, now: Date) -> TimeInterval? {
        guard let input else { return nil }
        if let seconds = number(input) { return seconds }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter.date(from: input).map { max(0, $0.timeIntervalSince(now)) }
    }

    var reason: String {
        switch code {
        case 408: "Request timed out"
        case 429: "Rate limit reached"
        case 500, 502, 503, 504: "Service temporarily unavailable"
        default: "Request rejected"
        }
    }

    private var localizedReason: String {
        Bundle.main.localizedString(forKey: reason, value: reason, table: nil)
    }

    var errorDescription: String? {
        switch code {
        case 300...399: return "Redirect blocked. Check the endpoint in Settings."
        case 401, 403: return String(localized: "Access denied (HTTP \(code)). Check your API key and model permissions.")
        case 404: return "Endpoint or model not found. Check your provider settings."
        case 413: return "The request is too large. Start a shorter chat or remove attachments."
        default:
            if let retryAfter, retryAfter >= 1, retryAfter <= 86_400 {
                return String(localized: "\(localizedReason) (HTTP \(code)). Wait at least \(Int(ceil(retryAfter))) seconds.")
            }
            return String(localized: "\(localizedReason) (HTTP \(code)).")
        }
    }
}

enum RunError {
    // Keep service bodies, private URLs and possibly sensitive request details out of history.
    static func message(_ error: Error) -> String {
        if let failure = error as? HTTPFailure { return failure.localizedDescription }
        if let network = error as? URLError {
            switch network.code {
            case .networkConnectionLost, .timedOut:
                return "The connection ended. The service may have processed this request."
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot:
                return "A secure connection couldn’t be verified. Check the endpoint."
            default: return "Couldn’t reach the service. Check your connection and try again."
            }
        }
        return "The request couldn’t finish."
    }
}
