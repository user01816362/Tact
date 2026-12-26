import SwiftUI

@main
struct TactApp: App {
    @State private var profiles = Profiles()

    var body: some Scene {
        WindowGroup {
            @Bindable var workspace = profiles.active

            TabView(selection: $workspace.tab) {
                Tab("Chat", systemImage: "bubble.left", value: WorkspaceTab.chat) {
                    ChatView()
                }
                Tab("Agents", systemImage: "person.2", value: WorkspaceTab.agents) {
                    AgentsView()
                }
                Tab("Bots", systemImage: "antenna.radiowaves.left.and.right", value: WorkspaceTab.bots) {
                    BotsView()
                }
                Tab("Activity", systemImage: "clock", value: WorkspaceTab.activity) {
                    ActivityView()
                }
                Tab("Library", systemImage: "folder", value: WorkspaceTab.library) {
                    LibraryView()
                }
            }
            .tabViewStyle(.sidebarAdaptable)
            .sheet(item: $workspace.presentation) { presentation in
                switch presentation {
                case .providerSettings:
                    NavigationStack {
                        ProviderSettings(provider: workspace.data.provider, showsCancel: true)
                    }
                case .profileSettings:
                    NavigationStack {
                        ProfileSettings()
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { workspace.presentation = nil }
                                }
                            }
                    }
                case .toolReview(let review):
                    ToolApprovalView(review: review) { allowed in
                        if workspace.review?.id == review.id { workspace.decide(allowed) }
                    }
                    .interactiveDismissDisabled()
                }
            }
            .alert("Tact", isPresented: Binding(
                get: { workspace.issue != nil },
                set: { if !$0 { workspace.issue = nil } }
            )) {
                Button("OK") { workspace.issue = nil }
            } message: {
                Text(workspace.issue ?? "")
            }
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
