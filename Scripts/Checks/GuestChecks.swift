import Foundation

@main
enum GuestChecks {
    static func main() async throws {
        var cpu = GuestCPU()
        cpu.vector = GuestCPU.base + 8
        cpu.status = 8
        cpu.enable = 128
        cpu.compare = 1000
        cpu.waiting = true
        // ADDI at the original PC must not retire before the interrupt handler.
        var timerCode: [UInt32] = [0x00100093, 0, 0x00200113]
        timerCode.withUnsafeMutableBytes { cpu.run(1, ram: $0) }
        precondition(cpu.savedPC == GuestCPU.base && cpu.x[1] == 0 && cpu.x[2] == 2)
        timerCode.withUnsafeMutableBytes { ram in
            let port: UInt32 = 0x10000000
            precondition(cpu.store(port + 1, 3, width: 1, ram: ram))
            precondition(cpu.load(port + 2, width: 1, ram: ram) == 2)
            precondition(cpu.load(port + 2, width: 1, ram: ram) == 1)
            precondition(cpu.store(port, 65, width: 1, ram: ram))
            cpu.input = [66]
            precondition(cpu.load(port + 2, width: 1, ram: ram) == 4)
            precondition(cpu.load(port, width: 1, ram: ram) == 66)
            precondition(cpu.load(port + 2, width: 1, ram: ram) == 2)
        }
        let guest = GuestMachine()
        let program: [UInt32] = [0x100000b7, 0x04100113, 0x00208023, 0x111000b7, 0x00005137, 0x55510113, 0x0020a023]
        let data = program.withUnsafeBytes { Data($0) }
        try await guest.boot(data)
        let test = await guest.step()
        precondition(test.halted && !test.reboot && test.output == [65])
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let snapshot = folder.appending(path: "test")
        let file = folder.appending(path: "program")
        try data.write(to: file)
        try await guest.snapshot(snapshot)
        try await guest.start(file, resume: snapshot)
        let restored = await guest.step()
        precondition(restored.halted && restored.output.isEmpty && restored.counter == test.counter)
        let kernel = folder.appending(path: "kernel")
        try await GuestInstall.copy(URL(filePath: CommandLine.arguments[1]), to: kernel, scoped: false)
        try await guest.start(kernel)
        var testingShell = false
        var sent = false
        var log = ""
        for index in 0..<18000 {
            let frame = await guest.step()
            if !frame.output.isEmpty {
                let text = String(decoding: frame.output, as: UTF8.self)
                log = String((log + text).suffix(65536))
                if !testingShell && log.contains("buildroot login:") {
                    print("Default Linux boot reached the Buildroot login prompt")
                    try await guest.bootShellFixture(kernel)
                    testingShell = true
                    log = ""
                    continue
                }
                if sent && log.contains("TACT-GUEST-42") {
                    print("Linux accepted serial input at instruction", frame.counter)
                    return
                }
            }
            if frame.halted { break }
            if testingShell && !sent && log.contains("# ") {
                sent = true
                // Only a shell strips the quoting. A serial echo cannot satisfy the check.
                await guest.send("echo TACT-GUEST-'42'")
            }
            if index % 2000 == 1999 {
                let state = await guest.diagnostic()
                FileHandle.standardError.write(Data((state + "\n").utf8))
            }
        }
        let state = await guest.diagnostic()
        let report = "No guest shell response. " + state + "\n" + String(reflecting: String(log.suffix(4096))) + "\n"
        FileHandle.standardError.write(Data(report.utf8))
        throw CocoaError(.fileReadUnknown)
    }
}
