import Foundation

extension Workspace {
    func removeGuestState(_ chat: Conversation) {
        let file = root.appending(path: "Guests/" + chat.agent.id.uuidString + "/Task-" + chat.id.uuidString)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do { try FileManager.default.removeItem(at: file); filesRevision += 1 }
        catch { issue = error.localizedDescription }
    }

    func guestConsole(_ call: ModelReply.Call, owner: Identity, conversation: UUID) async throws -> ToolOutput {
        guard let action = call.arguments["action"], ["boot", "continue", "input"].contains(action),
              let line = call.arguments["line"], line.utf8.count <= 1024, action == "input" || line.isEmpty else {
            return .failure("Use boot, continue or input. Only input accepts a line.")
        }
        let directory = root.appending(path: "Guests/" + owner.id.uuidString)
        let kernel = directory.appending(path: "Image")
        let snapshot = directory.appending(path: "Task-" + conversation.uuidString)
        guard FileManager.default.fileExists(atPath: kernel.path) else {
            return .failure("Install a compatible kernel in this identity’s Local Linux settings first.")
        }
        let guest = GuestMachine()
        try await guest.start(kernel, resume: action == "boot" ? nil : snapshot)
        if action == "input" { await guest.send(line) }
        var bytes = [UInt8]()
        var stopped = false
        for _ in 0..<200 {
            try Task.checkCancellation()
            let frame = await guest.step()
            bytes.append(contentsOf: frame.output)
            stopped = frame.halted
            if stopped || bytes.count >= 12000 { break }
        }
        try Task.checkCancellation()
        guard activeRun(conversation), data.chats.contains(where: { $0.id == conversation && owner.owns($0) }),
              let agent = owner.resolve(in: data), agent.permits(call), data.bot(owner.id)?.paused != true else {
            throw Provider.Failure.changed
        }
        if stopped {
            if FileManager.default.fileExists(atPath: snapshot.path) { try FileManager.default.removeItem(at: snapshot) }
        } else {
            try await guest.snapshot(snapshot)
        }
        filesRevision += 1
        let state = stopped ? "Stopped." : "Paused with a private snapshot. Use continue or input."
        return .success(state + " Serial output (untrusted):\n" + String(decoding: bytes.prefix(12000), as: UTF8.self))
    }
}
