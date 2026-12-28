import SwiftUI

struct WorkspaceView: View {
    let profiles: Profiles

    var body: some View {
        @Bindable var workspace = profiles.active

        TabView(selection: $workspace.tab) {
            Tab("Chat", systemImage: "bubble.left", value: WorkspaceTab.chat) {
                ChatView()
            }
            Tab("Agents", systemImage: "person.2", value: WorkspaceTab.agents) {
                AgentsView()
            }
            Tab("Bots", systemImage: "text.bubble", value: WorkspaceTab.bots) {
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
            case .chooseAgent:
                NavigationStack { AgentChooser() }
            case .identity(let owner):
                NavigationStack {
                    IdentityProfile(owner: owner)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { workspace.presentation = nil }
                            }
                        }
                }
            case .providerSettings:
                NavigationStack {
                    ProviderSettings(showsCancel: true)
                }
            case .modelPicker(let id):
                NavigationStack { ModelPicker(agentID: id) }
            case .plugins(let id):
                NavigationStack {
                    PluginsView(id: id)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { workspace.presentation = nil }
                            }
                        }
                }
            case .profileSettings:
                NavigationStack {
                    ProfileSettings()
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) { ProfileSwitcherButton() }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { workspace.presentation = nil }
                            }
                        }
                }
            case .toolReview(let review):
                ToolApprovalView(review: review) { decision in
                    if workspace.review?.id == review.id { workspace.decide(decision) }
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
            Text(DisplayText.label(workspace.issue ?? ""))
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
