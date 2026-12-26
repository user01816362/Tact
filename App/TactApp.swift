import SwiftUI

@main struct TactApp: App {
    @State private var workspace = Workspace()

    var body: some Scene {
        WindowGroup {
            TabView(selection: $workspace.tab) {
                Tab("Chat", systemImage: "bubble.left", value: 0) { ChatView() }
                Tab("Agents", systemImage: "person.2", value: 1) { AgentsView() }
                Tab("Activity", systemImage: "clock", value: 2) { ActivityView() }
                Tab("Library", systemImage: "folder", value: 3) { LibraryView() }
            }
            .sheet(isPresented: $workspace.settings) { ProviderSettings(provider: workspace.data.provider) }
            .alert("Tact", isPresented: Binding(get: { workspace.issue != nil }, set: { if !$0 { workspace.issue = nil } })) {
                Button("OK") { workspace.issue = nil }
            } message: { Text(workspace.issue ?? "") }
            .environment(workspace)
        }
    }
}
