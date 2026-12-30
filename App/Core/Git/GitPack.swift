import CryptoKit
import Foundation
import zlib

struct GitPack {
    let bytes: Data
    private var cursor = 12
    private var remaining = 16 * 1024 * 1024
    private let invalid = CocoaError(.fileReadCorruptFile)

    init(_ data: Data) throws {
        guard (32...20971520).contains(data.count), data.starts(with: Data("PACK\0\0\0\u{2}".utf8)),
              Data(Insecure.SHA1.hash(data: data.dropLast(20))) == data.suffix(20)
        else { throw CocoaError(.fileReadCorruptFile) }
        bytes = Data(data.dropLast(20))
    }

    private mutating func byte() throws -> Int {
        guard cursor < bytes.count else { throw invalid }
        defer { cursor += 1 }
        return Int(bytes[cursor])
    }

    private mutating func inflate(_ size: Int) throws -> Data {
        guard size <= remaining, cursor < bytes.count else { throw invalid }
        var result = Data(count: max(1, size))
        var length = uLong(result.count)
        var used = uLong(bytes.count - cursor)
        let offset = cursor
        let status = result.withUnsafeMutableBytes { (out: UnsafeMutableRawBufferPointer) in
            bytes.withUnsafeBytes { (input: UnsafeRawBufferPointer) in
                uncompress2(out.bindMemory(to: UInt8.self).baseAddress, &length,
                            input.bindMemory(to: UInt8.self).baseAddress!.advanced(by: offset), &used)
            }
        }
        guard status == Z_OK, length == uLong(size), used > 0 else { throw invalid }
        cursor += Int(used)
        remaining -= size
        return Data(result.prefix(size))
    }

    // No thin packs or offset deltas are requested. Resolve reference deltas only
    // against objects in this response, including forward references.
    mutating func unpack() throws -> OfflineRepository {
        let count = bytes[8..<12].reduce(0) { ($0 << 8) | Int($1) }
        guard (1...8192).contains(count) else { throw invalid }
        var repository = OfflineRepository()
        var deltas = [(String, Data)]()
        for _ in 0..<count {
            try Task.checkCancellation()
            var flag = try byte()
            let kind = (flag >> 4) & 7
            var size = flag & 15, shift = 4
            while flag & 128 != 0 {
                guard shift <= 25 else { throw invalid }
                flag = try byte()
                size |= (flag & 127) << shift
                shift += 7
            }
            if kind == 7 {
                guard bytes.count - cursor >= 20 else { throw invalid }
                let id = bytes[cursor..<(cursor + 20)].map { String(format: "%02x", $0) }.joined()
                cursor += 20
                deltas.append((id, try inflate(size)))
            } else {
                guard (1...3).contains(kind) else { throw invalid }
                _ = try repository.insert(kind, inflate(size))
            }
        }
        guard cursor == bytes.count else { throw invalid }
        for _ in 0..<64 where !deltas.isEmpty {
            var pending = [(String, Data)]()
            for (base, delta) in deltas {
                guard let object = repository.objects[base] else { pending.append((base, delta)); continue }
                let result = try GitDelta.apply(delta, to: object.bytes, maximum: remaining)
                remaining -= result.count
                _ = try repository.insert(object.kind, result)
            }
            guard pending.count < deltas.count else { throw invalid }
            deltas = pending
        }
        guard deltas.isEmpty, repository.objects.count == count else { throw invalid }
        return repository
    }
}

private enum GitDelta {
    static func apply(_ delta: Data, to base: Data, maximum: Int) throws -> Data {
        var cursor = 0
        let invalid = CocoaError(.fileReadCorruptFile)
        func byte() throws -> Int {
            guard cursor < delta.count else { throw invalid }
            defer { cursor += 1 }
            return Int(delta[cursor])
        }
        func length() throws -> Int {
            var value = 0
            for shift in stride(from: 0, through: 28, by: 7) {
                let part = try byte()
                value |= (part & 127) << shift
                if part < 128 { return value }
            }
            throw invalid
        }
        guard try length() == base.count else { throw invalid }
        let size = try length()
        guard size <= maximum else { throw invalid }
        var output = Data()
        while cursor < delta.count {
            let op = try byte()
            if op & 128 == 0 {
                guard op > 0, cursor + op <= delta.count, output.count + op <= size else { throw invalid }
                output.append(contentsOf: delta[cursor..<(cursor + op)])
                cursor += op
            } else {
                var offset = 0, n = 0
                for bit in 0..<4 where op & (1 << bit) != 0 { offset |= try byte() << (bit * 8) }
                for bit in 0..<3 where op & (16 << bit) != 0 { n |= try byte() << (bit * 8) }
                if n == 0 { n = 65536 }
                guard offset + n <= base.count, output.count + n <= size else { throw invalid }
                output.append(contentsOf: base[offset..<(offset + n)])
            }
        }
        guard output.count == size else { throw invalid }
        return output
    }
}
