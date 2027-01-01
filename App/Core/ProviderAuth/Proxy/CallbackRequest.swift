import Foundation

extension Data {
    var containsHeaderEnd: Bool { range(of: Data("\r\n\r\n".utf8)) != nil }
}

enum CallbackRequest {
    static func parse(_ input: Data, target: URL) -> String? {
        guard input.count <= 16384, input.containsHeaderEnd, let host = target.host, let port = target.port,
              let text = String(data: input, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: "\r\n")
        let words = lines[0].split(separator: " ")
        let hosts = lines.filter { $0.lowercased().hasPrefix("host:") }
        guard words.count == 3, words[0] == "GET", words[2] == "HTTP/1.1",
              hosts.count == 1, hosts[0].dropFirst(5).trimmingCharacters(in: .whitespaces) == host + ":" + String(port),
              words[1].hasPrefix(target.path(percentEncoded: true) + "?"),
              let query = words[1].split(separator: "?", maxSplits: 1).last else { return nil }
        return target.absoluteString + "?" + String(query)
    }
}
