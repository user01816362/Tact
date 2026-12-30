import CryptoKit
import Foundation

extension OfflineRepository {
    @concurrent func bundle() async throws -> Data {
        guard let head = history.last else { throw CocoaError(.fileNoSuchFile) }
        var header = "# v2 git bundle\n"
        for (name, id) in heads.sorted(by: { $0.key < $1.key }) {
            guard Self.validBranch(name), objects[id]?.kind == 1, id.wholeMatch(of: #/[0-9a-f]{40}/#) != nil
            else { throw CocoaError(.fileReadCorruptFile) }
            header += "\(id) refs/heads/\(name)\n"
        }
        header += "\(head) HEAD\n\n"
        return try Data(header.utf8) + packData()
    }

    func packData() throws -> Data {
        let included = try reachableObjects()
        var pack = Data("PACK".utf8)
        pack.word(2)
        pack.word(included.count)
        for id in included.sorted() {
            try Task.checkCancellation()
            guard let object = objects[id], (1...3).contains(object.kind) else { throw CocoaError(.fileReadCorruptFile) }
            var size = object.bytes.count
            var byte = object.kind << 4 | (size & 15)
            size >>= 4
            while size > 0 {
                pack.append(UInt8(byte | 128))
                byte = size & 127
                size >>= 7
            }
            pack.append(UInt8(byte))
            pack.storedStream(object.bytes)
        }
        let checksum = Data(Insecure.SHA1.hash(data: pack))
        return pack + checksum
    }
}

private extension Data {
    mutating func word(_ n: Int) {
        for shift in [24, 16, 8, 0] { append(UInt8(truncatingIfNeeded: n >> shift)) }
    }

    // RFC 1950 wrapper around byte-aligned, uncompressed DEFLATE blocks.
    mutating func storedStream(_ data: Data) {
        append(contentsOf: [0x78, 0x01])
        var a = 1, b = 0, offset = 0
        repeat {
            let count = Swift.min(65535, data.count - offset)
            append(offset + count == data.count ? 1 : 0)
            for value in [count, ~count] {
                append(UInt8(truncatingIfNeeded: value))
                append(UInt8(truncatingIfNeeded: value >> 8))
            }
            let block = data[offset..<(offset + count)]
            for byte in block { a = (a + Int(byte)) % 65521; b = (b + a) % 65521 }
            append(contentsOf: block)
            offset += count
        } while offset < data.count
        word((b << 16) | a)
    }
}
