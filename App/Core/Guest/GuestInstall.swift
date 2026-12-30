import Foundation
import CryptoKit

enum GuestInstall {
    @concurrent static func copy(_ source: URL, to destination: URL, scoped: Bool, digest: String? = nil) async throws {
        if scoped && !source.startAccessingSecurityScopedResource() { throw CocoaError(.fileReadNoPermission) }
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: source)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: GuestCPU.size), (4096...(GuestCPU.size - 16384)).contains(bytes.count),
              bytes[48..<53].elementsEqual("RISCV".utf8) || bytes[56..<60].elementsEqual([0x52, 0x53, 0x43, 0x05])
        else { throw CocoaError(.fileReadCorruptFile) }
        if let digest {
            let actual = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            guard actual == digest.lowercased() else { throw CocoaError(.fileReadCorruptFile) }
        }
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: destination, options: [.atomic, .completeFileProtection])
    }
}
