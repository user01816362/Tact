import Foundation
import NIOCore
import NIOPosix
import NIOSSH

enum SSHCommand {
    static func install(_ account: SSHAccount, on channel: Channel) throws {
        let auth = SSHAuthentication(account)
        let handler = NIOSSHHandler(role: .client(.init(userAuthDelegate: auth, serverAuthDelegate: auth)),
                                    allocator: channel.allocator, inboundChildChannelInitializer: nil)
        try channel.pipeline.syncOperations.addHandler(handler)
    }

    static func run(_ command: String, login: SSHLogin) async throws -> SSHResponse {
        guard (1...4096).contains(command.utf8.count), !command.utf8.contains(0) else { throw SSHFailure.invalid }
        try Task.checkCancellation()
        let connection = try await connect(login)
        let deadline = connection.eventLoop.scheduleTask(in: .seconds(60)) { connection.close(promise: nil) }
        defer {
            deadline.cancel()
            connection.close(promise: nil)
        }
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            let target: Channel
            if login.jump != nil { target = try await SSHJump.open(login.target, through: connection).get() }
            else { target = connection }
            try Task.checkCancellation()
            return try await execute(login.shell.prepare(command), on: target).get()
        } onCancel: {
            connection.close(promise: nil)
        }
    }

    private static func execute(_ command: String, on channel: Channel) -> EventLoopFuture<SSHResponse> {
        channel.eventLoop.flatSubmit {
            do {
                let handler = try channel.pipeline.syncOperations.handler(type: NIOSSHHandler.self)
                let opened = channel.eventLoop.makePromise(of: Channel.self)
                let response = channel.eventLoop.makePromise(of: SSHResponse.self)
                handler.createChannel(opened) { child, kind in
                    child.eventLoop.makeCompletedFuture {
                        guard kind == .session else { throw SSHFailure.invalid }
                        try child.pipeline.syncOperations.addHandler(SSHResponseHandler(command, result: response))
                    }
                }
                opened.futureResult.whenFailure { response.fail($0) }
                return response.futureResult
            } catch {
                return channel.eventLoop.makeFailedFuture(error)
            }
        }
    }

    static func connect(_ login: SSHLogin) async throws -> Channel {
        let bootstrap = ClientBootstrap(group: MultiThreadedEventLoopGroup.singleton)
            .connectTimeout(.seconds(12))
            .channelInitializer { channel in
                channel.eventLoop.makeCompletedFuture {
                    try install(login.jump ?? login.target, on: channel)
                }
            }
        let first = login.jump ?? login.target
        return try await bootstrap.connect(host: first.host, port: first.port).get()
    }
}
