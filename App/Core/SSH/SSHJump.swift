import NIOCore
import NIOSSH

// Only the configured destination is forwarded. There is no listening socket on the device.
enum SSHJump {
    static func open(_ target: SSHAccount, through gateway: Channel) -> EventLoopFuture<Channel> {
        gateway.eventLoop.flatSubmit {
            do {
                guard let origin = gateway.localAddress else { throw SSHFailure.disconnected }
                let transport = try gateway.pipeline.syncOperations.handler(type: NIOSSHHandler.self)
                let promise = gateway.eventLoop.makePromise(of: Channel.self)
                let route = SSHChannelType.DirectTCPIP(targetHost: target.host, targetPort: target.port,
                                                      originatorAddress: origin)
                transport.createChannel(promise, channelType: .directTCPIP(route)) { channel, kind in
                    channel.eventLoop.makeCompletedFuture {
                        guard case .directTCPIP = kind else { throw SSHFailure.invalid }
                        try channel.pipeline.syncOperations.addHandler(TunnelFrames())
                        try SSHCommand.install(target, on: channel)
                    }
                }
                return promise.futureResult
            } catch {
                return gateway.eventLoop.makeFailedFuture(error)
            }
        }
    }
}

private final class TunnelFrames: ChannelDuplexHandler {
    typealias InboundIn = SSHChannelData
    typealias InboundOut = ByteBuffer
    typealias OutboundIn = ByteBuffer
    typealias OutboundOut = SSHChannelData

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let frame = unwrapInboundIn(data)
        guard case .channel = frame.type, case .byteBuffer(let bytes) = frame.data else {
            context.close(promise: nil)
            return
        }
        context.fireChannelRead(wrapInboundOut(bytes))
    }

    func write(context: ChannelHandlerContext, data: NIOAny, promise: EventLoopPromise<Void>?) {
        let frame = SSHChannelData(type: .channel, data: .byteBuffer(unwrapOutboundIn(data)))
        context.write(wrapOutboundOut(frame), promise: promise)
    }
}
