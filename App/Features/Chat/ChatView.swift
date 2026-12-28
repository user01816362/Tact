import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @State private var showingHistory = false

    var body: some View {
        @Bindable var workspace = workspace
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
            .safeAreaBar(edge: .bottom, spacing: 0) {
                ChatComposer(text: $workspace.draft, conversationID: workspace.selected,
                             agent: workspace.chatAgent, draftID: workspace.selected ?? workspace.chatAgent.id, send: workspace.send)
                    .id(workspace.selected ?? workspace.chatAgent.id)
            }
            .navigationTitle(workspace.chat?.agent.name ?? String(localized: "New chat"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("History", systemImage: "clock.arrow.circlepath") { showingHistory = true }
                }
                ToolbarItem(placement: .principal) {
                    ChatTitle()
                }
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button("New chat", systemImage: "square.and.pencil") {
                        let id = workspace.chatAgent.id
                        if let agent = workspace.data.agents.first(where: { $0.id == id }) {
                            workspace.start(agent)
                        }
                    }
                    .disabled(workspace.chat == nil)
                }
                ToolbarOverflowMenu {
                    Button("Settings", systemImage: "gearshape") { workspace.presentation = .profileSettings }
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .sheet(isPresented: $showingHistory) { HistoryView() }
        }
    }
}
