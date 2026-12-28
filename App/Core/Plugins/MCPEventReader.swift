import Foundation

/// Ignore progress events and stop on the matching JSON-RPC response, even on a persistent stream.
struct MCPEventReader {
    let id: String
    private var line = Data()
    private var values = Data()
    private var previousCR = false

    init(id: String) { self.id = id }

    mutating func append(_ byte: UInt8) throws -> Data? {
        defer { previousCR = byte == 13 }
        if previousCR && byte == 10 { return nil }
        guard byte == 13 || byte == 10 else {
            line.append(byte)
            return nil
        }
        defer { line.removeAll(keepingCapacity: true) }
        if line.isEmpty {
            defer { values.removeAll(keepingCapacity: true) }
            if !values.isEmpty, try MCPProtocol.result(values, id: id) != nil { return values }
        } else if line.starts(with: "data:".utf8) {
            if !values.isEmpty { values.append(10) }
            let payload = line.dropFirst(5)
            values.append(contentsOf: payload.dropFirst(payload.first == 32 ? 1 : 0))
        }
        return nil
    }
}
