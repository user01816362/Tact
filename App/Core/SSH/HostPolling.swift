import Foundation
import UIKit

// Only mounted host screens hold job titles. A background refresh keeps counts alone.
@MainActor final class HostFeed {
    let login: UUID
    let update: (WorkerReport) -> Void

    init(login: UUID, update: @escaping (WorkerReport) -> Void) {
        self.login = login
        self.update = update
    }
}

extension Workspace {
    var hasHostActivity: Bool {
        hostSnapshots.contains { owner, snapshot in
            snapshot.needsAttention && ssh[owner]?.id == snapshot.login && data.identity(for: owner) != nil
        }
    }

    func workerReport(_ command: WorkerCommand, scope: WorkerScope, login: SSHLogin,
                      watch: HostWatch? = nil) async throws -> WorkerReport {
        let owner = scope.owner
        guard scope.profile == profile, ssh[owner]?.id == login.id else { throw SSHFailure.disconnected }
        let request = UUID()
        hostRequests[owner] = request
        defer { if hostRequests[owner] == request { hostRequests[owner] = nil } }
        do {
            let response = try await SSHCommand.run(command.shell(), login: login)
            guard ssh[owner]?.id == login.id, response.status == 0 else { throw SSHFailure.disconnected }
            let value = try JSONDecoder().decode(WorkerReport.self, from: Data(response.output.utf8))
            guard value.matches(scope) else { throw SSHFailure.invalid }
            if case .submit(let job) = command, !value.jobs.contains(where: { $0.id == job.id }) {
                throw SSHFailure.invalid
            }
            if case .stop(_, let id) = command, !value.jobs.contains(where: { $0.id == id && $0.stopped }) {
                throw SSHFailure.invalid
            }
            if case .pause(_, let id, let flag) = command,
               !value.jobs.contains(where: { $0.id == id && $0.paused == flag }) { throw SSHFailure.invalid }
            guard hostRequests[owner] == request else { throw CancellationError() }
            try Task.checkCancellation()
            if let watch, watchedHosts[owner] != watch { throw CancellationError() }
            let snapshot = HostSnapshot(value, login: login.id)
            let change = snapshot.change(from: hostSnapshots[owner])
            hostSnapshots[owner] = snapshot
            if watch != nil, let change {
                let route = ActivityRoute(profile: profile, conversation: owner, task: login.id)
                notify(change == .completed ? "Host task completed" : "Host task failed or stopped", route: route)
            }
            for feed in hostFeeds.values where feed.login == login.id { feed.update(value) }
            return value
        } catch {
            if !(error is CancellationError) && hostRequests[owner] == request && !Task.isCancelled && ssh[owner]?.id == login.id {
                hostSnapshots[owner]?.unavailable = true
            }
            throw error
        }
    }

    func refreshWatchedHosts(background: Bool = false) async {
        let ordered = watchedHosts.sorted {
            (hostSnapshots[$0.key]?.fetched ?? .distantPast) < (hostSnapshots[$1.key]?.fetched ?? .distantPast)
        }
        for (owner, watch) in ordered {
            guard !Task.isCancelled, !background || UIApplication.shared.isProtectedDataAvailable else { return }
            guard watchedHosts[owner] == watch, let login = ssh[owner],
                  watch.permits(login: login.id, background: background), hostRequests[owner] == nil,
                  data.identity(for: owner) != nil, case .host = login.shell else { continue }
            let scope = WorkerScope(profile: profile, owner: owner)
            _ = try? await workerReport(.list(scope), scope: scope, login: login, watch: watch)
        }
    }
}
