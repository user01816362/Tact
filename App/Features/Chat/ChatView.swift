import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @State private var showingHistory = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if workspace.chat?.turns.isEmpty ?? true {
                        NewChatOptions()
                            .padding(.top, 16)
                    }

                    ForEach(workspace.chat?.turns ?? []) { turn in
                        ConversationTurnView(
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
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .id(workspace.selected)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposer()
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .background(.background)
            }
            .navigationTitle(workspace.chat?.agent.name ?? "New chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherButton()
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
                    Button("Conversation history", systemImage: "clock.arrow.circlepath") {
                        showingHistory = true
                    }
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .sheet(isPresented: $showingHistory) { HistoryView() }
        }
    }
}


private struct NewChatOptions: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Menu {
                ForEach(workspace.data.agents) { agent in
                    Button {
                        workspace.start(agent)
                    } label: {
                        if agent.id == workspace.chatAgent.id {
                            Label(agent.name, systemImage: "checkmark")
                        } else {
                            Text(agent.name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    AgentMark(agent: workspace.chatAgent, size: 44)
                    Text(workspace.chatAgent.name).font(.title2.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
            }
            .accessibilityLabel("Choose agent, \(workspace.chatAgent.name)")

            Button {
                workspace.presentation = .providerSettings
            } label: {
                Label(workspace.data.provider.model, systemImage: "cpu")
                    .font(.subheadline)
                    .frame(minHeight: 44)
            }
            .accessibilityHint("Change provider or model")
        }
    }
}
