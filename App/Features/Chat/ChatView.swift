import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(Profiles.self) private var profiles
    @Environment(\.horizontalSizeClass) private var width
    @State private var showingHistory = false

    var body: some View {
        @Bindable var workspace = workspace
        let focused = workspace.data.usesFocus(width)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if workspace.chat?.turns.isEmpty ?? true {
                        NewChatOptions()
                            .padding(.top, 16)
                    }

                    ForEach(workspace.chat?.turns ?? []) { turn in
                        ConversationTurnView(
                            agent: workspace.chatAgent,
                            turn: turn,
                            onEdit: { workspace.branch(turn, retry: false) },
                            onRetry: { workspace.branch(turn, retry: true) },
                            canRetry: workspace.running == nil
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 18)
                .tactContentWidth(880)
            }
            .transcriptScroll()
            .id(workspace.selected)
            .scrollDismissesKeyboard(.interactively)
            .chatComposer {
                let key = workspace.selected ?? workspace.chatAgent.id
                ChatComposer(text: Binding(
                    get: { workspace.drafts[key] ?? "" },
                    set: { workspace.drafts[key] = $0.isEmpty ? nil : $0 }
                ), conversationID: workspace.selected,
                             agent: workspace.chatAgent, draftID: key, send: workspace.send)
                    .id(key)
            }
            .navigationTitle(workspace.chat?.agent.name ?? String(localized: "New chat"))
            .navigationBarTitleDisplayMode(.inline)
            .chatTabVisibility()
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .topBarLeading) {
                    if focused {
                        Menu("Workspace", systemImage: "line.3.horizontal") {
                            history
                            Section {
                                Button("Agents", systemImage: "person.2") { workspace.tab = .agents }
                                Button("Bots", systemImage: "text.bubble") { workspace.tab = .bots }
                                Button("Activity", systemImage: "clock") { workspace.tab = .activity }
                                Button("Library", systemImage: "folder") { workspace.tab = .library }
                            }
                            Section(profiles.name) { settings }
                        }
                    } else {
                        history
                    }
                }
                ToolbarItem(placement: .principal) {
                    ChatTitle()
                }
                ToolbarItem(placement: workspace.primaryActionPlacement) {
                    Button("New chat", systemImage: "square.and.pencil") {
                        let id = workspace.chatAgent.id
                        if let agent = workspace.data.agents.first(where: { $0.id == id }) {
                            workspace.start(agent)
                        }
                    }
                    .disabled(workspace.chat == nil)
                }
                if !focused {
                    ToolbarOverflowMenu { settings }
                }
            }
            .sheet(isPresented: $showingHistory) { HistoryView() }
        }
    }

    private var history: some View {
        Button("History", systemImage: "clock.arrow.circlepath") { showingHistory = true }
    }

    @ViewBuilder private var settings: some View {
        Button("Settings", systemImage: "gearshape") { workspace.presentation = .profileSettings }
        Button("Provider and model", systemImage: "cpu") { workspace.presentation = .providerSettings }
    }
}
