import Foundation
import Observation
import NIOCore
import NIOSSH

@MainActor @Observable final class TerminalSession: Identifiable {
    let id = UUID()
    let owner: UUID
    let loginID: UUID
    let destination: String
    let name: String
    let persistent: Bool
    var input = ""
    var columns = 80
    private var task: Task<Void, Never>?

    init(owner: UUID, login: SSHLogin, name: String, command: String?) {
        self.owner = owner
        loginID = login.id
        destination = login.label
        self.name = name
        persistent = command != nil
        task = Task { [weak self] in await self?.start(login, command: command) }
    }

    private(set) var transcript = ""
    private(set) var ready = false
    private(set) var ended = false
    private(set) var failed = false
    private var child: Channel?
    private var connection: Channel?
    private var bytes: [UInt8] = []

    private func start(_ login: SSHLogin, command: String?) async {
        guard case .host = login.shell, connection == nil, !ended else { return }
        defer { task = nil; disconnect() }
        guard !Task.isCancelled else { return }
        do {
            let transport = try await SSHCommand.connect(login)
            connection = transport
            try Task.checkCancellation()
            guard !ended else { return }
            let deadline = transport.eventLoop.scheduleTask(in: .seconds(45)) { transport.close(promise: nil) }
            defer { deadline.cancel() }
            try await withTaskCancellationHandler {
                let (stream, output) = TerminalEvents.makeStream(bufferingPolicy: .bufferingOldest(64))
                let target: Channel
                if login.jump != nil { target = try await SSHJump.open(login.target, through: transport).get() }
                else { target = transport }
                child = try await TerminalChannel.open(on: target, command: command, output: output).get()
                for try await event in stream {
                    try Task.checkCancellation()
                    guard !ended else { return }
                    switch event {
                    case .ready:
                        deadline.cancel()
                        ready = true
                    case .bytes(let chunk):
                        bytes += chunk
                        if bytes.count > 65536 { bytes.removeFirst(bytes.count - 65536) }
                        transcript = String(decoding: bytes, as: UTF8.self)
                    }
                }
                if !ready && !ended { failed = true }
            } onCancel: {
                transport.close(promise: nil)
            }
        } catch { failed = !ended && !Task.isCancelled }
    }

    @discardableResult
    func write(_ line: String) -> Bool {
        guard let child, ready, child.isWritable else { return false }
        child.writeAndFlush(ByteBuffer(string: line), promise: nil)
        return true
    }

    func resize(columns: Int) {
        let size = SSHChannelRequestEvent.WindowChangeRequest(terminalCharacterWidth: columns,
            terminalRowHeight: 24, terminalPixelWidth: 0, terminalPixelHeight: 0)
        child?.triggerUserOutboundEvent(size, promise: nil)
    }

    func disconnect() {
        task?.cancel()
        ready = false
        input = ""
        ended = true
        connection?.close(promise: nil)
        child = nil
        connection = nil
    }
}
