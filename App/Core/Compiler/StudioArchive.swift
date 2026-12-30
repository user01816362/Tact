import Foundation

// Two fixed ZIP entries, stored without compression. Preserve the executable bit on extraction.
enum StudioArchive {
    private static let checksums: [UInt32] = (0..<256).map { byte in
        var value = UInt32(byte)
        for _ in 0..<8 { value = (value >> 1) ^ ((value & 1) == 0 ? 0 : 0xedb88320) }
        return value
    }

    static func package(executable: Data, metadata: Data) throws -> Data {
        try store([("Payload/TactProject.app/TactProject", executable, 0o100755),
                   ("Payload/TactProject.app/Info.plist", metadata, 0o100644)])
    }

    static func store(_ entries: [(String, Data, Int)]) throws -> Data {
        var archive = Data()
        var directory = Data()
        for (file, bytes, mode) in entries {
            try Task.checkCancellation()
            let name = Data(file.utf8)
            let offset = archive.count
            let crc = bytes.reduce(UInt32.max) { value, byte in
                checksums[Int((value ^ UInt32(byte)) & 255)] ^ (value >> 8)
            }
            var header = Data()
            header.words(20, 0, 0, 0, 33)
            header.dwords(Int(~crc), bytes.count, bytes.count)
            header.words(name.count, 0)
            archive.dwords(0x04034b50)
            archive.append(header)
            archive.append(name)
            archive.append(bytes)
            directory.dwords(0x02014b50)
            directory.words(0x0314)
            directory.append(header)
            directory.words(0, 0, 0)
            directory.dwords(mode << 16, offset)
            directory.append(name)
        }
        let start = archive.count
        archive.append(directory)
        archive.dwords(0x06054b50)
        archive.words(0, 0, entries.count, entries.count)
        archive.dwords(directory.count, start)
        archive.words(0)
        return archive
    }
}

private extension Data {
    mutating func words(_ values: Int...) {
        for value in values {
            append(UInt8(truncatingIfNeeded: value))
            append(UInt8(truncatingIfNeeded: value >> 8))
        }
    }

    mutating func dwords(_ values: Int...) {
        for value in values { words(value, value >> 16) }
    }
}
