import NIOCore
import NIOSSH

struct SSHResponse: Sendable {
    let status: Int
    let output: String
}

final class SSHResponseHandler: ChannelInboundHandler {
    typealias InboundIn = SSHChannelData
    let command: String
    private var promise: EventLoopPromise<SSHResponse>?
    private var bytes = [UInt8]()
    private var status: Int?

    init(_ command: String, result: EventLoopPromise<SSHResponse>) {
        self.command = command
        promise = result
    }

    func channelActive(context: ChannelHandlerContext) {
        let request = SSHChannelRequestEvent.ExecRequest(command: command, wantReply: false)
        context.triggerUserOutboundEvent(request, promise: nil)
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        guard case .byteBuffer(let buffer) = unwrapInboundIn(data).data else { return }
        guard buffer.readableBytes <= 65_536 - bytes.count else {
            errorCaught(context: context, error: SSHFailure.oversized)
            return
        }
        bytes.append(contentsOf: buffer.readableBytesView)
    }

    func userInboundEventTriggered(context: ChannelHandlerContext, event: Any) {
        if let exit = event as? SSHChannelRequestEvent.ExitStatus { status = exit.exitStatus }
        else { context.fireUserInboundEventTriggered(event) }
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        promise?.fail(error)
        promise = nil
        context.close(promise: nil)
    }

    func handlerRemoved(context: ChannelHandlerContext) {
        guard let promise else { return }
        self.promise = nil
        guard let status else { promise.fail(SSHFailure.disconnected); return }
        promise.succeed(SSHResponse(status: status, output: String(decoding: bytes, as: UTF8.self)))
    }
}
