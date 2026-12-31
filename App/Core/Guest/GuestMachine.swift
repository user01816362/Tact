import Foundation
import CryptoKit

actor GuestMachine {
    struct Frame: Sendable {
        let output: [UInt8]
        let halted: Bool
        let reboot: Bool
        let counter: UInt64
    }

    private var cpu = GuestCPU()
    private var ram = Data()
    private var digest = Data()

    #if GUEST_BOOT_TEST
    private var testShell = false
    func bootShellFixture(_ kernel: URL) throws {
        testShell = true
        defer { testShell = false }
        try start(kernel)
    }
    #endif

    func boot(_ image: Data) throws {
        guard (4...(GuestCPU.size - 16384)).contains(image.count) else { throw CocoaError(.fileReadTooLarge) }
        var description = GuestDeviceTree()
        #if GUEST_BOOT_TEST
        description.testShell = testShell
        #endif
        let tree = description.build()
        let offset = GuestCPU.size - 16384
        guard tree.count <= 16384 else { throw CocoaError(.fileReadTooLarge) }
        digest = Data(SHA256.hash(data: image))
        cpu = GuestCPU()
        cpu.x[11] = GuestCPU.base + UInt32(offset)
        ram = Data(count: GuestCPU.size)
        ram.replaceSubrange(0..<image.count, with: image)
        ram.replaceSubrange(offset..<(offset + tree.count), with: tree)
    }

    func start(_ url: URL, resume: URL? = nil) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        try boot(handle.read(upToCount: GuestCPU.size) ?? Data())
        if let resume { try restore(resume) }
    }

    func step() -> Frame {
        var state = cpu
        ram.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            state.run(100000, ram: buffer)
        }
        cpu = state
        defer { cpu.output.removeAll() }
        return Frame(output: cpu.output, halted: cpu.halted, reboot: cpu.reboot, counter: cpu.counter)
    }

    func diagnostic() -> String {
        let registers = [cpu.pc, cpu.savedPC, cpu.cause, cpu.bad, cpu.vector, cpu.status, cpu.enable]
        let values = registers.map { String($0, radix: 16) }.joined(separator: " ")
        return "pc mepc cause mtval mtvec status mie = " + values +
            " instructions=\(cpu.counter) ticks=\(cpu.ticks) compare=\(cpu.compare) halted=\(cpu.halted) waiting=\(cpu.waiting)"
    }

    func send(_ line: String) {
        let available = 4096 - cpu.input.count
        cpu.input.append(contentsOf: (line + "\r").utf8.prefix(available))
    }

    func snapshot(_ url: URL) throws {
        guard ram.count == GuestCPU.size else { throw CocoaError(.fileReadCorruptFile) }
        var bytes = Data("TACTRV01".utf8) + digest
        bytes.append(try JSONEncoder().encode(cpu))
        bytes.append(ram)
        let checksum = Data(SHA256.hash(data: bytes))
        bytes.append(checksum)
        try bytes.write(to: url, options: [.atomic, .completeFileProtection])
    }

    private func restore(_ url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let bytes = try handle.read(upToCount: GuestCPU.size + 1048577),
              (GuestCPU.size + 73...GuestCPU.size + 1048576).contains(bytes.count),
              bytes.starts(with: Data("TACTRV01".utf8) + digest),
              Data(SHA256.hash(data: bytes.dropLast(32))) == bytes.suffix(32)
        else { throw CocoaError(.fileReadCorruptFile) }
        let boundary = bytes.count - GuestCPU.size - 32
        let restored = try JSONDecoder().decode(GuestCPU.self, from: bytes[40..<boundary])
        guard restored.x.count == 32, restored.x[0] == 0, restored.input.count <= 4096, restored.output.count <= 65536
        else { throw CocoaError(.fileReadCorruptFile) }
        cpu = restored
        ram = Data(bytes[boundary..<(bytes.count - 32)])
    }
}
