import NIOCore
import NIOSSH

enum TerminalEvent: Sendable {
    case ready
    case bytes([UInt8])
}

typealias TerminalEvents = AsyncThrowingStream<TerminalEvent, Error>

enum TerminalChannel {
    static func open(on channel: Channel, output: TerminalEvents.Continuation) -> EventLoopFuture<Channel> {
        channel.eventLoop.flatSubmit {
            do {
                let handler = try channel.pipeline.syncOperations.handler(type: NIOSSHHandler.self)
                let opened = channel.eventLoop.makePromise(of: Channel.self)
                handler.createChannel(opened) { child, kind in
                    child.eventLoop.makeCompletedFuture {
                        guard kind == .session else { throw SSHFailure.invalid }
                        try child.pipeline.syncOperations.addHandler(TerminalHandler(output))
                    }
                }
                return opened.futureResult
            } catch {
                return channel.eventLoop.makeFailedFuture(error)
            }
        }
    }
}

private final class TerminalHandler: ChannelDuplexHandler {
    typealias InboundIn = SSHChannelData
    typealias OutboundIn = ByteBuffer
    typealias OutboundOut = SSHChannelData
    private let output: TerminalEvents.Continuation
    private var requestedShell = false

    init(_ output: TerminalEvents.Continuation) { self.output = output }

    func channelActive(context: ChannelHandlerContext) {
        let request = SSHChannelRequestEvent.PseudoTerminalRequest(
            wantReply: true, term: "dumb", terminalCharacterWidth: 80, terminalRowHeight: 24,
            terminalPixelWidth: 0, terminalPixelHeight: 0, terminalModes: SSHTerminalModes([:]))
        context.triggerUserOutboundEvent(request, promise: nil)
    }

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if event is ChannelFailureEvent {
            errorCaught(context: context, error: SSHFailure.invalid)
        } else if event is ChannelSuccessEvent {
            if requestedShell { output.yield(.ready) }
            else {
                requestedShell = true
                context.triggerUserOutboundEvent(SSHChannelRequestEvent.ShellRequest(wantReply: true), promise: nil)
            }
        } else { context.fireUserInboundEventTriggered(event) }
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        guard case .byteBuffer(let buffer) = unwrapInboundIn(data).data else { return }
        guard buffer.readableBytes <= 65536 else { errorCaught(context: context, error: SSHFailure.oversized); return }
        if case .dropped = output.yield(.bytes(Array(buffer.readableBytesView))) {
            errorCaught(context: context, error: SSHFailure.oversized)
        }
    }

    func write(context: ChannelHandlerContext, data: NIOAny, promise: EventLoopPromise<Void>?) {
        let frame = SSHChannelData(type: .channel, data: .byteBuffer(unwrapOutboundIn(data)))
        context.write(wrapOutboundOut(frame), promise: promise)
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        output.finish(throwing: error)
        context.close(promise: nil)
    }

    func handlerRemoved(context: ChannelHandlerContext) { output.finish() }
}
