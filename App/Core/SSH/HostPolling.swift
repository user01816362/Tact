import Foundation

extension Workspace {
    func workerReport(_ command: WorkerCommand, scope: WorkerScope, login: SSHLogin) async throws -> WorkerReport {
        let owner = scope.owner
        guard scope.profile == profile, ssh[owner]?.id == login.id else { throw SSHFailure.disconnected }
        let request = UUID()
        hostRequests[owner] = request
        defer { if hostRequests[owner] == request { hostRequests[owner] = nil } }
        do {
            let response = try await SSHCommand.run(command.shell(), login: login)
            guard ssh[owner]?.id == login.id, response.status == 0 else { throw SSHFailure.disconnected }
            let value = try JSONDecoder().decode(WorkerReport.self, from: Data(response.output.utf8))
            guard value.version == 1, value.scope == scope else { throw SSHFailure.invalid }
            if hostRequests[owner] == request {
                hostSnapshots[owner] = HostSnapshot(value, login: login.id)
            }
            return value
        } catch {
            if hostRequests[owner] == request { hostSnapshots[owner]?.unavailable = true }
            throw error
        }
    }

    func refreshWatchedHosts() async {
        for (owner, id) in watchedHosts {
            guard !Task.isCancelled else { return }
            guard let login = ssh[owner], login.id == id, hostRequests[owner] == nil,
                  data.identity(for: owner) != nil, case .host = login.shell else { continue }
            let scope = WorkerScope(profile: profile, owner: owner)
            _ = try? await workerReport(.list(scope), scope: scope, login: login)
        }
    }
}
