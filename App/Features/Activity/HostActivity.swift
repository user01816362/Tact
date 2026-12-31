import SwiftUI

struct HostActivity: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if workspace.hasJobHosts {
            Section("Host jobs") {
                ForEach(workspace.data.participants) { agent in
                    if let owner = workspace.data.identity(for: agent.id),
                       let login = workspace.ssh[agent.id], case .host = login.shell {
                        NavigationLink {
                            HostJobs(owner: owner, login: login).environment(workspace).id(login.id)
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(verbatim: agent.name)
                                    if let snapshot = workspace.hostSnapshots[agent.id], snapshot.login == login.id {
                                        HostStatus(snapshot: snapshot)
                                    }
                                    Text(verbatim: login.label).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: { Image(systemName: "desktopcomputer") }
                        }
                    }
                }
            }
        }
    }
}

extension Workspace {
    var hasJobHosts: Bool {
        data.participants.contains { agent in
            guard let login = ssh[agent.id], case .host = login.shell else { return false }
            return true
        }
    }
}

private struct HostStatus: View {
    let snapshot: HostSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if snapshot.unavailable {
                Label("Refresh failed", systemImage: "exclamationmark.triangle")
            }
            LabeledContent("Last refresh") { Text(snapshot.fetched, style: .relative) }
            if let checked = snapshot.checked {
                LabeledContent("Last worker check") { Text(checked, style: .relative) }
            } else {
                Text("Worker has not checked in.")
            }
            LabeledContent("Running", value: snapshot.running.formatted())
            LabeledContent("Queued", value: snapshot.queued.formatted())
            if snapshot.failed > 0 {
                LabeledContent("Failed or interrupted", value: snapshot.failed.formatted())
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
