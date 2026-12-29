import Foundation
import NIOCore
import NIOSSH

struct SSHLogin: Sendable {
    let id = UUID()
    let shell: RemoteShell
    let target: SSHAccount
    let jump: SSHAccount?
    var label: String { target.label + shell.label + (jump.map { " ← " + $0.label } ?? "") }
}

struct SSHAccount: Sendable {
    let host: String
    let port: Int
    let user: String
    let password: String
    let key: NIOSSHPublicKey

    var label: String { "\(user)@\(host):\(port)" }
}

enum SSHFailure: Error { case keyMismatch, disconnected, oversized, invalid }

final class SSHAuthentication: NIOSSHClientServerAuthenticationDelegate, NIOSSHClientUserAuthenticationDelegate {
    private let login: SSHAccount
    private var offered = false

    init(_ login: SSHAccount) { self.login = login }

    func validateHostKey(hostKey: NIOSSHPublicKey, validationCompletePromise: EventLoopPromise<Void>) {
        guard hostKey == login.key else {
            validationCompletePromise.fail(SSHFailure.keyMismatch)
            return
        }
        validationCompletePromise.succeed(())
    }

    func nextAuthenticationType(availableMethods: NIOSSHAvailableUserAuthenticationMethods,
                                nextChallengePromise: EventLoopPromise<NIOSSHUserAuthenticationOffer?>) {
        guard !offered, availableMethods.contains(.password) else {
            nextChallengePromise.succeed(nil)
            return
        }
        offered = true
        nextChallengePromise.succeed(.init(username: login.user, serviceName: "",
                                           offer: .password(.init(password: login.password))))
    }
}
