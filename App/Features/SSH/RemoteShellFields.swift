import SwiftUI

struct RemoteShellDraft {
    var container = false
    var id = ""
    var offline = true

    var shell: RemoteShell? {
        container ? .docker(id: id.trimmingCharacters(in: .whitespacesAndNewlines), offline: offline) : .host
    }
}

struct RemoteShellFields: View {
    @Binding var draft: RemoteShellDraft

    var body: some View {
        Section {
            Toggle("Run inside Docker", isOn: $draft.container)
            if draft.container {
                TextField("Full container ID", text: $draft.id, axis: .vertical)
                    .font(.callout.monospaced())
                Toggle("Require network mode none", isOn: $draft.offline)
            }
        } footer: {
            if draft.container {
                Text("Use a running container with /bin/sh and its full 64-character ID. Tact checks the network mode before each command when required. The server controls mounts and isolation.")
            }
        }
    }
}
