import SwiftUI
import NIOSSH

struct SSHAccountDraft {
    var host = ""
    var port = "22"
    var username = ""
    var password = ""
    var publicKey = ""

    var account: SSHAccount? {
        guard let number = Int(port), (1...65535).contains(number), !host.isEmpty,
              !username.isEmpty, !password.isEmpty, host.utf8.count <= 253,
              host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil, !host.contains("/"), !host.contains("@"),
              username.rangeOfCharacter(from: .whitespacesAndNewlines) == nil, !username.contains("@"),
              (host + username).rangeOfCharacter(from: .controlCharacters) == nil,
              let key = try? NIOSSHPublicKey(openSSHPublicKey: publicKey.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return nil }
        return SSHAccount(host: host, port: number, user: username, password: password, key: key)
    }
}

struct SSHAccountFields: View {
    @Binding var draft: SSHAccountDraft

    var body: some View {
        TextField("Host", text: $draft.host).keyboardType(.URL)
        TextField("Port", text: $draft.port).keyboardType(.numberPad)
        TextField("Username", text: $draft.username).textContentType(.username)
        SecureField("Password", text: $draft.password).textContentType(.password)
        TextField("OpenSSH host public key", text: $draft.publicKey, axis: .vertical).lineLimit(1...4)
    }
}
