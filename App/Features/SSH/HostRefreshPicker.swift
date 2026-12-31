import SwiftUI

struct HostRefreshPicker: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    let login: UUID

    private var mode: Binding<HostWatch.Mode> {
        Binding {
            guard let watch = workspace.watchedHosts[owner], watch.login == login else { return .manual }
            return watch.mode
        } set: { value in
            guard workspace.ssh[owner]?.id == login else { return }
            workspace.watchedHosts[owner] = value == .manual ? nil : HostWatch(login: login, mode: value)
            BackgroundPrompts.refresh()
        }
    }

    var body: some View {
        Picker("Refresh Activity", selection: mode) {
            Text("Manual").tag(HostWatch.Mode.manual)
            Text("While open").tag(HostWatch.Mode.foreground)
            Text("Include background").tag(HostWatch.Mode.background)
        }
        if mode.wrappedValue == .background {
            Text("Checks every minute while open. iOS decides when background checks run. They require an unlocked device and end when Tact quits or the login is forgotten.")
                .font(.footnote).foregroundStyle(.secondary)
        } else if mode.wrappedValue == .foreground {
            Text("Refresh Activity every minute while Tact is open")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}
