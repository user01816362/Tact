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
                            HostJobs(owner: owner, login: login).id(login.id)
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(verbatim: agent.name)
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
