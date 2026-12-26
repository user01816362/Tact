import SwiftUI

@main struct TactApp: App {
    @State private var profiles = Profiles()

    var body: some Scene {
        WindowGroup {
            @Bindable var workspace = profiles.active
            TabView(selection: $workspace.tab) {
                Tab("Chat", systemImage: "bubble.left", value: 0) { ChatView() }
                Tab("Agents", systemImage: "person.2", value: 1) { AgentsView() }
                Tab("Bots", systemImage: "bubble.left.and.bubble.right", value: 4) { BotsView() }
                Tab("Activity", systemImage: "clock", value: 2) { ActivityView() }
                Tab("Library", systemImage: "folder", value: 3) { LibraryView() }
            }
            .sheet(isPresented: $workspace.settings) { ProviderSettings(provider: workspace.data.provider) }
            .sheet(item: $workspace.review, onDismiss: { if workspace.review == nil { workspace.decide(false) } }) { review in
                NavigationStack {
                    ScrollView { Text(verbatim: review.arguments).font(.body.monospaced()).padding() }
                        .navigationTitle(review.operation)
                        .toolbar {
                            Button("Deny") { workspace.decide(false) }
                            Button("Allow once") { workspace.decide(true) }
                        }
                }
            }
            .alert("Tact", isPresented: Binding(get: { workspace.issue != nil }, set: { if !$0 { workspace.issue = nil } })) {
                Button("OK") { workspace.issue = nil }
            } message: { Text(workspace.issue ?? "") }
            .onChange(of: [workspace.running, workspace.review?.id, workspace.profile], initial: true) {
                workspace.publishSnapshot()
            }
            .onChange(of: workspace.data.chats.count + (workspace.data.rooms?.count ?? 0)) {
                workspace.publishSnapshot()
            }
            .environment(workspace)
            .environment(profiles)
            .id(workspace.profile)
        }
    }
}
