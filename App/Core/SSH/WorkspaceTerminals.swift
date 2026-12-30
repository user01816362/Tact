import Foundation

extension Workspace {
    func openTerminal(owner: UUID, login: SSHLogin, name: String, persistent: Bool,
                      create: Bool) -> TerminalSession? {
        guard case .host = login.shell, ssh[owner]?.id == login.id,
              DetachedShell.valid(name), data.identity(for: owner) != nil else { return nil }
        if let current = terminals.first(where: {
            $0.owner == owner && $0.name == name && $0.persistent == persistent && !$0.ended
        }) { return current }
        let remote = DetachedShell(profile: profile, owner: owner)
        let command = persistent ? remote.command(name, create: create) : nil
        guard !persistent || command != nil else { return nil }
        let session = TerminalSession(owner: owner, login: login, name: name, command: command)
        terminals.append(session)
        return session
    }

    func closeTerminal(_ session: TerminalSession) {
        session.disconnect()
        terminals.removeAll { $0.id == session.id }
    }
}
