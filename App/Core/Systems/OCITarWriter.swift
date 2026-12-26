import Foundation

actor OCITarWriter {
    private let handle: FileHandle

    init(file: URL) throws {
        handle = try FileHandle(forWritingTo: file)
    }

    func append(_ data: Data, path: String) throws {
        try handle.write(contentsOf: Self.header(path: path, size: Int64(data.count)))
        try handle.write(contentsOf: data)
        try pad(Int64(data.count))
    }

    func append(file: URL, path: String, size: Int64) async throws {
        guard size >= 0 else { throw CocoaError(.fileReadCorruptFile) }
        try handle.write(contentsOf: Self.header(path: path, size: size))
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }
        var written: Int64 = 0
        while written < size {
            try Task.checkCancellation()
            let count = Int(min(Int64(1_048_576), size - written))
            guard let chunk = try input.read(upToCount: count), !chunk.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            try handle.write(contentsOf: chunk)
            written += Int64(chunk.count)
        }
        if let extra = try input.read(upToCount: 1), !extra.isEmpty {
            throw CocoaError(.fileReadCorruptFile)
        }
        try pad(size)
    }

    func finish() throws {
        try handle.write(contentsOf: Data(repeating: 0, count: 1_024))
        try handle.synchronize()
    }

    func close() throws { try handle.close() }

    private func pad(_ size: Int64) throws {
        let remainder = Int(size % 512)
        if remainder > 0 {
            try handle.write(contentsOf: Data(repeating: 0, count: 512 - remainder))
        }
    }

    private static func header(path: String, size: Int64) throws -> Data {
        guard path.utf8.count < 100, size >= 0 else { throw CocoaError(.fileWriteInvalidFileName) }
        var value = Data(repeating: 0, count: 512)
        field(path, width: 100, offset: 0, in: &value)
        octal(0o644, width: 8, offset: 100, in: &value)
        octal(0, width: 8, offset: 108, in: &value)
        octal(0, width: 8, offset: 116, in: &value)
        octal(size, width: 12, offset: 124, in: &value)
        octal(0, width: 12, offset: 136, in: &value)
        value.replaceSubrange(148..<156, with: Data(repeating: 32, count: 8))
        value[156] = 48
        field("ustar", width: 6, offset: 257, in: &value)
        field("00", width: 2, offset: 263, in: &value)
        let checksum = value.reduce(UInt64(0)) { $0 + UInt64($1) }
        let digits = String(checksum, radix: 8)
        let checksumField = String(repeating: "0", count: max(0, 6 - digits.count)) + digits + "\0 "
        value.replaceSubrange(148..<156, with: Data(checksumField.utf8))
        return value
    }

    private static func field(_ text: String, width: Int, offset: Int, in data: inout Data) {
        let bytes = Data(text.utf8.prefix(width))
        data.replaceSubrange(offset..<(offset + bytes.count), with: bytes)
    }

    private static func octal(_ number: Int64, width: Int, offset: Int, in data: inout Data) {
        let digits = String(number, radix: 8)
        let value = String(repeating: "0", count: max(0, width - digits.count - 1)) + digits + "\0"
        field(value, width: width, offset: offset, in: &data)
    }
}
