import Foundation

@main
enum GuestChecks {
    static func main() async throws {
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
        var log = ""
        for index in 0..<6000 {
            let frame = await guest.step()
            if !frame.output.isEmpty {
                let text = String(decoding: frame.output, as: UTF8.self)
                log = String((log + text).suffix(65536))
                if log.contains("TACT-GUEST-42") {
                    print("Linux accepted serial input at instruction", frame.counter)
                    return
                }
            }
            if frame.halted { break }
            if index % 250 == 249 { await guest.send("echo TACT-GUEST-$((40+2))") }
        }
        print(String(reflecting: String(log.suffix(4096))))
        fatalError("No guest shell response")
    }
}
