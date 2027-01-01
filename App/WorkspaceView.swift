import SwiftUI

struct WorkspaceView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage(ActivityCounts.scopeKey) private var allProfiles = false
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
            .badge(profiles.approvalCount)
            Tab("Library", systemImage: "folder", value: WorkspaceTab.library) {
                LibraryView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .overlay { SignInDock() }
        .sheet(item: $workspace.presentation) { presentation in
            switch presentation {
            case .proxySignIn:
                ProxySignIn()
            case .work:
                WorkSummary()
                    .presentationDetents([.medium, .large])
            case .chooseAgent:
                NavigationStack { AgentChooser() }
            case .access(let owner):
                settingsSheet { ToolAccessView(owner: owner) }
            case .files(let owner):
                settingsSheet { IdentityWorkspace(owner: owner) }
            case .identity(let owner):
                settingsSheet { IdentityProfile(owner: owner) }
            case .providerSettings:
                NavigationStack {
                    ProviderSettings(showsCancel: true)
                }
            case .modelPicker(let id):
                NavigationStack { ModelPicker(agentID: id) }
            case .plugins(let id):
                settingsSheet { PluginsView(id: id) }
            case .profileSettings:
                settingsSheet {
                    ProfileSettings()
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) { ProfileSwitcherButton() }
                        }
                }
            case .toolReview(let review):
                ToolApprovalView(review: review) { decision in
                    workspace.resolve(review.id, with: decision)
                }
                .interactiveDismissDisabled()
            }
        }
        .alert("Tact", item: $workspace.issue) { _ in
            Button("OK") {}
        } message: { message in
            Text(DisplayText.label(message))
        }
        .onChange(of: profiles.widgetCounts(allProfiles: allProfiles), initial: true) { _, counts in
            if profiles.active === workspace { profiles.publishSnapshot(counts) }
        }
        .onChange(of: phase) {
            if phase != .active { workspace.speech.stop() }
            if phase == .background { BackgroundPrompts.refresh() }
        }
        .onChange(of: workspace.tab) { workspace.speech.stop() }
        .task(id: phase == .active ? profiles.scheduleWake : nil) {
            while !Task.isCancelled && profiles.current == workspace.profile && phase == .active {
                guard let wake = profiles.scheduleWake else { return }
                let delay = wake.date.timeIntervalSinceNow
                if delay <= 0 {
                    for session in profiles.workspaces where session.data.schedules?.isEmpty == false {
                        session.runDuePrompt(background: session.profile != workspace.profile, allowParallel: true)
                    }
                }
                // Retry only due work that is waiting for an available slot.
                do { try await Task.sleep(for: .seconds(delay > 0 ? min(delay, 86400) : 15)) }
                catch { return }
            }
        }
        .task(id: phase == .active ? workspace.pageWatchIDs : []) {
            guard phase == .active, !workspace.pageWatchIDs.isEmpty else { return }
            while !Task.isCancelled && profiles.current == workspace.profile && phase == .active {
                await workspace.checkSavedPages()
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            }
        }
        .task(id: phase == .active && workspace.data.watches?.contains(where: { !$0.completed }) == true ? workspace.profile : nil) {
            guard phase == .active else { return }
            while !Task.isCancelled && profiles.current == workspace.profile &&
                  workspace.data.watches?.contains(where: { !$0.completed }) == true {
                await workspace.checkWorkflows()
                do { try await Task.sleep(for: .seconds(45)) } catch { return }
            }
        }
        .task(id: phase == .active && profiles.workspaces.contains(where: { !$0.watchedHosts.isEmpty })) {
            guard phase == .active, profiles.workspaces.contains(where: { !$0.watchedHosts.isEmpty }) else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                for session in profiles.workspaces { await session.refreshWatchedHosts() }
            }
        }
        .onDisappear { workspace.speech.stop() }
        .environment(workspace)
        .environment(profiles)
        .id(workspace.profile)
    }

    private func settingsSheet<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { profiles.active.presentation = nil }
                    }
                }
        }
    }
}
