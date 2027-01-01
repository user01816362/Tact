import Foundation
import Network

// One pending authorization, bound to IPv4 loopback only. No HTTP body or arbitrary routes.
@MainActor final class LoopbackReceiver {
    private var listener: NWListener?
    private var sockets: [UUID: NWConnection] = [:]

    func start(target: URL, ready: @escaping @MainActor (Bool) -> Void,
               accept: @escaping @MainActor (String) -> Bool) {
        stop()
        guard let host = target.host, ["localhost", "127.0.0.1"].contains(host),
              target.scheme == "http", let port = target.port, (1024...65535).contains(port),
              let number = NWEndpoint.Port(rawValue: UInt16(port)) else { ready(false); return }
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: number)
        parameters.requiredInterfaceType = .loopback
        do {
            let server = try NWListener(using: parameters)
            listener = server
            server.stateUpdateHandler = { [weak self, weak server] state in
                Task { @MainActor [weak self, weak server] in
                    guard let self, let server, self.listener === server else { return }
                    switch state {
                    case .ready: ready(true)
                    case .failed, .waiting: self.stop(); ready(false)
                    default: break
                    }
                }
            }
            server.newConnectionHandler = { [weak self, weak server] connection in
                Task { @MainActor [weak self, weak server] in
                    guard let self, let server, self.listener === server, self.sockets.count < 4 else {
                        connection.cancel()
                        return
                    }
                    let id = UUID()
                    self.sockets[id] = connection
                    connection.start(queue: .main)
                    self.receive(id, data: Data(), target: target, accept: accept)
                    try? await Task.sleep(for: .seconds(5))
                    self.sockets.removeValue(forKey: id)?.cancel()
                }
            }
            server.start(queue: .main)
            Task { [weak self, weak server] in
                try? await Task.sleep(for: .seconds(300))
                guard let self, let server, self.listener === server else { return }
                self.stop()
                ready(false)
            }
        } catch { ready(false) }
    }

    private func receive(_ id: UUID, data: Data, target: URL, accept: @escaping @MainActor (String) -> Bool) {
        guard let socket = sockets[id] else { return }
        socket.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] chunk, _, done, error in
            Task { @MainActor [weak self] in
                guard let self, let socket = self.sockets[id] else { return }
                guard error == nil, let chunk, data.count + chunk.count <= 16384 else {
                    self.sockets.removeValue(forKey: id)?.cancel()
                    return
                }
                let next = data + chunk
                guard let request = CallbackRequest.parse(next, target: target) else {
                    if !done && !next.containsHeaderEnd {
                        self.receive(id, data: next, target: target, accept: accept)
                    } else { self.sockets.removeValue(forKey: id)?.cancel() }
                    return
                }
                self.sockets[id] = nil
                let status = accept(request) ? "204 No Content" : "400 Bad Request"
                let reply = "HTTP/1.1 " + status + "\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                socket.send(content: Data(reply.utf8), completion: .contentProcessed { _ in socket.cancel() })
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        for socket in sockets.values { socket.cancel() }
        sockets.removeAll()
    }
}
